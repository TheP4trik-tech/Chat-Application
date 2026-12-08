# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

### Backend (Rails, repo root)
- `bin/rails db:create db:migrate` — set up the database (Postgres, via `compose.yml`/`docker-compose up`)
- `bin/rails s` — run the API server alone (port 3000)
- `bin/dev` — run backend + frontend + Postgres together via `foreman start -f Procfile.dev` (see Procfile.dev for the three process lines; the backend one explicitly pins `-p 3000` since foreman otherwise auto-offsets ports per process line)
- `bin/rails runner "RabbitmqSubscriber.new.subscribe"` — start the RabbitMQ → ActionCable worker. **Not part of `bin/dev`**; run it in its own terminal, or live delivery won't happen
- `bin/rails db:schema:load:cable` — create the `solid_cable_messages` table. `db:migrate` does *not* do this (solid_cable ships only `db/cable_schema.rb`, no migrations)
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
- **Real-time delivery** (RabbitMQ + ActionCable) is additive — see the section below. The API itself stays plain synchronous REST; RabbitMQ only affects *when* the other participant's browser finds out about a new message, never whether it got saved.
- **Dev process orchestration** (`Procfile.dev`, run via `bin/dev`) starts Rails, Vite, and Postgres (`docker-compose up`, no `-d`, since foreman expects a foreground process per line) together.

## Real-time delivery (RabbitMQ → ActionCable), working end-to-end as of 2026-12-08

`Message` rows are always saved to Postgres synchronously first. The live path only tells the other participant's browser about it; if the pipeline is down, nothing is lost — the message shows on next load.

**One message's journey:** `POST /messages` → row committed → `Message#forward_message_to_rabbitmq` (`after_create_commit`, not `after_save`, so a rolled-back row is never published) → `RabbitmqPublisher#publish` → CloudAMQP (`chat_exchange`, topic, routing key `chat_message`) → `chat_queue` → `RabbitmqSubscriber` worker → `ActionCable.server.broadcast("chat_#{chat_id}", payload)` → solid_cable table → Rails server polls it → pushed to every WebSocket streaming `chat_#{chat_id}` (both participants, including the sender).

- **Connection:** `config/initializers/rabbitmq.rb` creates one shared `RABBITMQ_CONNECTION` (`Bunny.new(ENV["BROKER_URL"])`, full `amqps://` CloudAMQP URI) per process, never per message. Every Rails boot (including `bin/rails` commands and specs) connects to it — the TLS "no client certificate" warning in the output is expected.
- **Payload:** `id`, `chat_id`, `sender_id`, `content`, `created_at`. Routing key is hardcoded (one queue/consumer); `chat_id` travels in the JSON.
- **Worker** (`app/services/rabbitmq_subscriber.rb`) is a separate Rails-booted process, so it gets its own connection from the same initializer. It must be running for live delivery.
- **Why solid_cable in development too:** the worker and the web server are different processes; the `async` adapter only works inside one process. solid_cable is the cross-process "mailbox": the worker inserts a row, the server polls (`polling_interval: 0.1.seconds`) and pushes it out. In `config/database.yml` the `cable` entry points at the same `myapp_development` database as `primary`.
- **WebSocket auth** (`app/channels/application_cable/connection.rb`): the frontend passes the JWT as an extra `Sec-WebSocket-Protocol` value (not a URL query param — those end up in access logs). The server picks the offered protocol that doesn't start with `actioncable-` and decodes it with `Warden::JWTAuth::UserDecoder#call(token, :user, nil)` — the same decode + revocation check as REST requests.
- **`ChatChannel`** (`app/channels/chat_channel.rb`): subscribe with `{ channel: 'ChatChannel', room_id }`; rejects non-participants (same participant rule as the controllers), then `stream_from "chat_#{room_id}"`.
- `config.action_cable.allowed_request_origins` includes `http://localhost:5173` (the Vite origin) in `config/application.rb`.
- **Frontend side:** `frontend/src/action_cable/cable.js` (`getCable()` creates one consumer for the session and adds the JWT subprotocol; `disconnectCable()` on logout) and `chat_channel.js` (`subscribeToChat(roomId, callbacks)`). `Chat.jsx` subscribes per open chat; `Chats.jsx` subscribes to every listed chat to update previews live.
- **Duplicate handling:** the sender gets their own message twice (POST response + WebSocket echo). `Chat.jsx`'s `addMessage` skips ids it already has.

## Other backend behavior worth knowing

- `POST /api/v1/chats` with a `recipient_id` you already have a chat with returns that existing chat (200) instead of a 422, so "open chat" buttons can always POST.
- `GET /api/v1/chats` returns each chat with `other_user` and `last_message`, newest activity first.
- `DELETE /api/v1/users/:id` requires the account's current `password` (checked with `valid_password?`); destroys the user and, via `dependent: :destroy`, their chats and those chats' messages.
- Message content limit is **1000 characters** (`Message` validation); the frontend mirrors it in `Chat.jsx` (`MAX_LENGTH`) — change both together.
- Devise returns failed-login errors as JSON (`{ "error": "..." }`) only when the request sends `Accept: application/json`; `AuthPage.jsx` does. Signup errors come as `{ "errors": [...] }`.

## Frontend status (as of 2026-12-08)

- **Routing** (`App.jsx`): `/` → `/about` (public landing). `/auth` login/signup. Logged-in pages (`/chats`, `/chat/:id`, `/users`, `/profile`, `/settings`) are children of a **layout route** `<Route element={<ProtectedRoute />}>` — `ProtectedRoute` renders the backdrop + `Navbar` + `<Outlet />`. All app routes share one `AnimatePresence` key (`'app'`) so the navbar stays mounted between pages (its active-tab pill animates via framer-motion `layoutId`); public pages are keyed by path.
- **Shared app design** (keep all logged-in pages consistent with these):
  - `components/AppPage.jsx`: `PageShell` (container + fade-in, bottom padding for the mobile tab bar), `PageHeader` (eyebrow badge + title with gradient `highlight` word + description + `right` slot), `SectionCard` (glass card with gradient icon; `tone="danger"` for destructive sections), `AppBackdrop` (static teal/blue blobs).
  - `theme.js`: `heroGradient` (page background) and `glassSurface` (frosted card/bar style).
  - `components/UserAvatar.jsx` + `utils/avatar.js`: initials avatar whose gradient is picked from the user id (teal/blue/violet family); `gradientBackground()` for matching banners.
  - `utils/time.js`: all date formatting (bubble time `11:23` today / `28.10` older, day separators, chat-list times).
  - `utils/currentUser.js`: `getCurrentUser()` (safe read of `localStorage.user`) and `clearSession()` (disconnect cable + remove token/user).
- **Navbar**: glass top bar (`--app-top-h`) with desktop pill nav, theme toggle, avatar menu; below Mantine's `sm` breakpoint a fixed bottom tab bar (`--app-bottom-h`). Those CSS variables live in `index.css`; full-height pages (the chat window) size themselves with `calc(100dvh - var(--app-top-h) - var(--app-bottom-h))`.
- **Pages**: `Chats` (live-updating list), `Chat` (route component renders `<ChatRoom key={id}>` so switching chats resets state; header, day separators, character meter, Enter to send / Shift+Enter newline), `Users` (People — cards say "Open chat" if a chat exists), `Profile` (name + password), `Settings` (Light/Dark/System + delete account with password confirmation modal).
- `localStorage` holds `token` (`"Bearer …"`) and `user` (`{ id, first_name, last_name }`); `Profile` rewrites `user` after a name change.
- Uses `@mantine/core` for UI (not Tailwind/shadcn) and `framer-motion` for animation. Dark mode is wired via Mantine's `useMantineColorScheme()`; custom backgrounds use the CSS `light-dark()` function to adapt, since Mantine's own color-shade variables (`gray-0`..`gray-9`) do *not* shift between light/dark — use the semantic tokens (`--mantine-color-default`, `--mantine-color-default-border`) for anything that should adapt.
- Design of the public pages (About/Auth) has gone through several iterations; the logged-in app now follows the same palette and should stay visually consistent with it.
