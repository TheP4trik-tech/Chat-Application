# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

### Backend (Rails, repo root)
- `bin/rails db:create db:migrate` — set up the database (Postgres, via `compose.yml`/`docker-compose up`)
- `bin/rails s` — run the API server alone (port 3000)
- `bin/dev` — run backend + frontend + Postgres together via `foreman start -f Procfile.dev` (see Procfile.dev for the three process lines; the backend one explicitly pins `-p 3000` since foreman otherwise auto-offsets ports per process line)
- `bundle exec rspec` — run the full test suite (this project uses RSpec exclusively; the Minitest `test/` directory is unused Rails scaffold)
  - single file: `bundle exec rspec spec/models/chat_spec.rb`
  - single example: `bundle exec rspec spec/models/chat_spec.rb:12`
- `bin/rubocop` — lint (Omakase Rails style); CI runs `bin/rubocop -f github`
- `bin/brakeman` / `bin/bundler-audit` — security static analysis / gem vulnerability scan (both run in CI)

### Frontend (`frontend/`, separate Vite + React app)
- `npm install`
- `npm run dev` — dev server (port 5173)
- `npm run build` / `npm run lint` (oxlint)
- Vite is pinned to v5/6 (classic esbuild/rollup) rather than the newer Rolldown-based default — the scaffolder's default version had a broken native-binding install on this machine.

## Architecture

- **Two independent processes.** Rails runs `config.api_only = true` and serves JSON only; the React app in `frontend/` is a fully separate Vite dev server. They only communicate over HTTP (`fetch`/`axios` from the browser to `http://localhost:3000/api/v1/...`). There is no asset pipeline integration between them.
- **Devise + devise-jwt gotcha in API-only mode.** `config.api_only = true` strips session middleware, but Devise/Warden still writes to the session internally on every `sign_in`/`sign_up` call (used internally for `JTIMatcher` bookkeeping), even though actual authentication is JWT-based. Without a session store this raises `ActionDispatch::Request::Session::DisabledSessionError`. Fix is in `config/application.rb`: manually re-adding `ActionDispatch::Cookies` + `ActionDispatch::Session::CacheStore` to the middleware stack. Don't remove this.
- **Auth flow.** `User` includes `Devise::JWT::RevocationStrategies::JTIMatcher` (revocation via the `jti` column) and a custom `jwt_payload` that merges `first_name` into the token claims. The JWT itself comes back in the **`Authorization` response header**, not the JSON body, on the signup/login routes (custom path names in `config/routes.rb`: `/api/v1/signup`, `/api/v1/login`, `/api/v1/logout`). Devise's default parameter sanitizer only whitelists `email`/`password`, so `first_name`/`last_name` are explicitly permitted in `app/controllers/users/registrations_controller.rb` — any new required sign-up field needs the same treatment.
- **CORS exposes `Authorization` explicitly.** `config/initializers/cors.rb` sets `expose: ["Authorization"]` — browsers hide custom response headers from JS by default, so without this the frontend cannot read the JWT off the login/signup response at all, even though curl/Postman (non-browser clients) can see it fine.
- **API controllers are participant-scoped, not role-scoped.** Everything under `app/controllers/api/v1/` inherits from `BaseController`, which enforces `before_action :authenticate_user!`. There's no admin/owner distinction — `ChatsController`/`MessagesController` both repeat a `chat.users.include?(current_user)` check to scope access to the two participants of a chat (404 for anyone else, including other authenticated users).
- **Domain model and invariants enforced at both DB and model layer:**
  - `Chat` belongs to `sender`/`recipient` (both `User`); a unique *unordered* pair is enforced by a DB partial index on `LEAST(sender_id, recipient_id), GREATEST(sender_id, recipient_id)` plus a matching model validation, and self-chats are blocked (`recipient_id != sender_id`).
  - `Message` validates that its `sender` is one of the chat's two participants.
- **RabbitMQ integration is in progress** — see "RabbitMQ / real-time delivery status" below for current state. The API itself remains plain synchronous REST regardless; RabbitMQ only affects *when* the recipient's browser finds out about a new message, never whether it got saved.
- **Dev process orchestration** (`Procfile.dev`, run via `bin/dev`) starts Rails, Vite, and Postgres (`docker-compose up`, no `-d`, since foreman expects a foreground process per line) together.

## RabbitMQ / real-time delivery status (as of 2026-12-03)

Goal: `Message` rows are still always saved to Postgres synchronously as today; RabbitMQ + ActionCable are an additive path so the *other* chat participant sees a new message live, without polling/reloading. If this pipeline is ever down, nothing is lost — the message is already persisted — the recipient just falls back to seeing it on next page load.

**Built so far:**
- `config/initializers/rabbitmq.rb` creates one shared `Bunny::Session`, `RABBITMQ_CONNECTION = Bunny.new(ENV['BROKER_URL']); RABBITMQ_CONNECTION.start`, reused for the whole process lifetime (never recreated per message — CloudAMQP is a remote broker, reconnecting per-publish would be real added latency).
- `app/services/rbmq_publisher.rb` (`RbmqPublisher`): `initialize(message:)` stores the payload; `publish` opens a fresh (cheap) channel on the shared connection, declares a topic exchange (`chat_exchange`), and publishes with a hardcoded routing key (`chat_message` — only one queue/consumer exists right now, so AMQP-level routing-key filtering isn't needed yet; `chat_id` just travels inside the JSON payload instead).
- `Message#forward_message_to_rabbitmq`, wired via `after_create_commit` (not `after_save` — must wait until the transaction actually commits, or you can publish an event for a row that then rolls back). Payload: `id`, `chat_id`, `sender_id`, `content`, `created_at`.
- Worker side (consumer) built: declares `chat_queue`, declares/references the same `chat_exchange`, binds with routing key `chat_message`, `queue.subscribe(block: true) { |delivery_info, properties, body| message = JSON.parse(body) }`. Runs as its own separate, Rails-booted process (rake task / `bin/rails runner`, not plain `ruby`) — booting Rails means it gets its own independent `RABBITMQ_CONNECTION` for free from the same initializer.
- Env var is `BROKER_URL` (full CloudAMQP `amqps://user:pass@host/vhost` URI, passed directly to `Bunny.new` — not decomposed into host/port/user/vhost fields).

**Not yet built / open design points:**
- The worker's `subscribe` block doesn't call `ActionCable.server.broadcast` yet — channel class not created.
- `app/channels/chat_channel.rb` doesn't exist yet. Plan: `stream_from "chat_#{chat_id}"`, matching whatever the worker broadcasts to.
- **`ApplicationCable::Connection` JWT auth — not solved yet.** Default Devise/ActionCable examples assume cookie-based session auth (`cookies.encrypted[:user_id]`), which doesn't apply here (JWT lives in the frontend's `localStorage`, not a cookie, and isn't auto-attached to the WebSocket handshake). Plan: pass the JWT via the WebSocket's `Sec-WebSocket-Protocol` field (the only other client-controllable field besides the URL path — deliberately not a URL query param, since query strings commonly end up in plaintext server/proxy access logs even over `wss://`), then decode it server-side via `Warden::JWTAuth::UserDecoder#call(token, scope, aud)` (from the `warden-jwt_auth` gem devise-jwt depends on — this is the same decode+revocation-check logic already used for every existing JWT-authenticated controller request, just invoked directly instead of through the normal Warden middleware pipeline).
- **`config/cable.yml`** currently has `development: adapter: async` — this only works *within a single process*, which breaks once the worker (a separate process from the web server) tries to broadcast. `solid_cable` is already in the `Gemfile`/used for `production` — switch `development` to use it too (or `postgresql`/`redis`; `solid_cable` needs no new infra since it's DB-backed and Postgres is already running).
- **`Rails.application.config.action_cable.allowed_request_origins`** not yet configured — defaults to same-origin only (`http://localhost:3000` in dev), which excludes the Vite dev server's origin (`http://localhost:5173`). Same category of problem CORS already solves for the REST API, needed again here for WebSocket.
- Frontend: `@rails/actioncable` not yet installed in `frontend/`. Plan: one `createConsumer(...)` call made once at login (persisted for the session, not per-page), separate from per-chat `.subscriptions.create(...)` calls made/torn down as the user navigates between chats.
- Nothing in this pipeline has been run end-to-end yet — publisher and worker have each been written and reviewed individually, not tested together against the real CloudAMQP instance.

## Frontend status (as of 2026-11-26)

- **Routing**: `/` redirects to `/about` (public landing page — hero, feature cards, scroll progress bar, all in `pages/About.jsx`). `/auth` is the login/signup form (`pages/AuthPage.jsx`). The authenticated app (`/chats`, `/users`, `/settings`, `/chat/:id`) sits behind `components/ProtectedRoute.jsx`, which redirects unauthenticated users to `/auth`. Two separate navbars exist: `PublicNavbar` (About/Auth) and `Navbar` (authenticated pages).
- **Design is not finalized.** The visual design of the public pages (palette, card styling, layout) has gone through several full iterations and is still actively being changed — don't treat the current styling as settled.
- **Known bug**: `App.jsx`'s `/chat/:id` route renders `<Chats/>` (the list page) instead of `<Chat/>` (the singular chat view) — still unfixed.
- Uses `@mantine/core` for UI (not Tailwind/shadcn) and `framer-motion` for animation. Dark mode is wired via Mantine's `useMantineColorScheme()`; custom backgrounds use the CSS `light-dark()` function to adapt, since Mantine's own color-shade variables (`gray-0`..`gray-9`) do *not* shift between light/dark — use the semantic tokens (`--mantine-color-default`, `--mantine-color-default-border`) for anything that should adapt.
