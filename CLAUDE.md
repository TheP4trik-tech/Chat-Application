# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

### Backend (Rails, repo root)
- `bin/rails db:create db:migrate` — set up the database (Postgres, via `compose.yml`/`docker-compose up`)
- `bin/rails s` — run the API server alone (port 3000)
- `bin/dev` — run backend + frontend + Postgres together via `foreman start -f Procfile.dev` (see Procfile.dev for the four process lines, incl. `css: bin/rails tailwindcss:watch`; the backend one explicitly pins `-p 3000` since foreman otherwise auto-offsets ports per process line)
- `bin/rails tailwindcss:build` — compile the ERB pages' CSS into `app/assets/builds/tailwind.css` (gitignored). Needed before `rspec` on a fresh checkout (CI does it), otherwise every page spec fails with `Propshaft::MissingAssetError`
- `bin/rails rabbitmq:declare_inboxes` — create the RabbitMQ inbox queue of every existing user (new users get theirs at signup). There is **no separate worker process** any more: the web server consumes the queues (see Real-time delivery)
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

- **Two frontends, one backend.** Rails runs `config.api_only = true` and serves JSON under `/api/v1`, plus the **ERB desktop frontend** (`app/controllers/web`, see its section below). The React app in `frontend/` is a fully separate Vite dev server. They only communicate over HTTP (`fetch`/`axios` from the browser to `http://localhost:3000/api/v1/...`). There is no asset pipeline integration between them.
- **Devise + devise-jwt gotcha in API-only mode.** `config.api_only = true` strips session middleware, but Devise/Warden still writes to the session internally on every `sign_in`/`sign_up` call (used internally for `JTIMatcher` bookkeeping), even though actual authentication is JWT-based. Without a session store this raises `ActionDispatch::Request::Session::DisabledSessionError`. Fix is in `config/application.rb`: manually re-adding `ActionDispatch::Cookies` + `ActionDispatch::Session::CookieStore` (key `_chattero_session`; was `CacheStore` before the ERB frontend) to the middleware stack, plus `Flash` and `Rack::MethodOverride` for the ERB pages. Don't remove these.
- **The API must never accept a session cookie** (it has no CSRF protection). Devise would put the user in the session on API login/signup, so `skip_session_storage` includes `:params_auth` (`devise.rb`) and `Users::RegistrationsController#sign_up` passes `store: false`. The ERB login uses its own `session[:user_id]`, never Warden's key. `spec/requests/api/v1/session_cookie_spec.rb` (API login, API signup, ERB login → cookie-only API request = 401) must stay green.
- **Auth flow.** `User` includes `Devise::JWT::RevocationStrategies::JTIMatcher` (revocation via the `jti` column) and a custom `jwt_payload` that merges `first_name` into the token claims. The JWT itself comes back in the **`Authorization` response header**, not the JSON body, on the signup/login routes (custom path names in `config/routes.rb`: `/api/v1/signup`, `/api/v1/login`, `/api/v1/logout`). Devise's default parameter sanitizer only whitelists `email`/`password`, so `first_name`/`last_name` are explicitly permitted in `app/controllers/users/registrations_controller.rb` — any new required sign-up field needs the same treatment.
- **Only `POST /api/v1/signup` exists for registrations.** `devise_for` uses `skip: [:registrations]` and signup is re-added in a `devise_scope` block, because Devise's default `DELETE /api/v1/signup` deleted the account with just a token (bypassing the password check in `UsersController#destroy`), and `PATCH /signup` answered 201 without changing anything. Account changes go through `/api/v1/users/:id`. `registrations_spec.rb` asserts those routes 404 — don't re-enable them.
- **Revocation = rotating `jti`.** The server never stores tokens; it can only make them useless by writing a new `jti` to the user row (`User.revoke_jwt(nil, user)`, from `JTIMatcher`). One `jti` per user, so revoking kills that user's tokens on *every* device. It happens on `DELETE /api/v1/logout` (devise-jwt middleware, via `jwt.revocation_requests` in `config/initializers/devise.rb`) and after a successful password change in `UsersController#update`. Frontend `clearSession()` only deletes the token from the browser; it revokes nothing.
- **CORS exposes `Authorization` explicitly.** `config/initializers/cors.rb` sets `expose: ["Authorization"]` — browsers hide custom response headers from JS by default, so without this the frontend cannot read the JWT off the login/signup response at all, even though curl/Postman (non-browser clients) can see it fine.
- **API controllers are participant-scoped, not role-scoped.** Everything under `app/controllers/api/v1/` inherits from `BaseController`, which enforces `before_action :authenticate_user!`. There's no admin/owner distinction — `ChatsController`/`MessagesController` both repeat a `chat.users.include?(current_user)` check to scope access to the two participants of a chat (404 for anyone else, including other authenticated users).
- **Domain model and invariants enforced at both DB and model layer:**
  - `Chat` belongs to `sender`/`recipient` (both `User`); a unique *unordered* pair is enforced by a unique expression index on `LEAST(sender_id, recipient_id), GREATEST(sender_id, recipient_id)` plus a matching model validation. Self-chats (`recipient_id != sender_id`) are blocked by the model only — there is no DB check constraint.
  - Required columns are `NOT NULL` in the DB too (chat/message foreign keys, `messages.content`, `users.first_name`/`last_name`); model specs check each with `save(validate: false)` → `ActiveRecord::NotNullViolation`.
  - `Message` validates that its `sender` is one of the chat's two participants.
  - **Rooms** (`Room`, `rooms.name` unique): public to every logged-in user, unlike chats. A message belongs to **exactly one** of `chat_id` / `room_id` — model validation (`errors[:base]`) plus DB check constraint `messages_chat_xor_room` (`num_nonnulls(chat_id, room_id) = 1` → `ActiveRecord::CheckViolation`). The participant check only runs for chat messages.
  - `Room.main` finds-or-creates the "Main" room (also in `db/seeds.rb`), so no seed step is needed; `GET /api/v1/rooms/main` resolves it. Room messages are at `/api/v1/rooms/:room_id/messages` (`RoomMessagesController`); each carries `sender: { id, first_name, last_name }`.
  - `User has_many :sent_messages, dependent: :destroy` — without it the `messages.sender_id` FK blocks deleting an account that posted in a room.
- **Real-time delivery** (RabbitMQ + ActionCable) is additive — see the section below. The API itself stays plain synchronous REST; RabbitMQ only affects *when* the other participant's browser finds out about a new message, never whether it got saved.
- **Dev process orchestration** (`Procfile.dev`, run via `bin/dev`) starts Rails, Vite, the Tailwind watcher and Postgres (`docker-compose up`, no `-d`, since foreman expects a foreground process per line) together.

## Real-time delivery: per-user RabbitMQ inbox queues (as of 2026-12-09)

`Message` rows are always saved to Postgres synchronously first. RabbitMQ decides *when* a user's browser hears about a message: immediately if they're online, or **when they next log in** if they're offline (the teacher's mandatory "messages wait in a queue for offline users" requirement). If RabbitMQ is down, nothing is lost: history loads over REST.

**Topology** (`app/services/user_inbox.rb`): topic exchange `chat_exchange`; one durable queue per user, `user.<id>.inbox`, bound to `room.*` (every room message) and `user.<id>` (their private messages), capped at `x-max-length: 1000` (queue arguments can't change later without deleting the queue). Created at signup (`User after_create_commit`), deleted with the account (`after_destroy_commit`); both rescue + log so a broker outage never blocks signup/deletion. `bin/rails rabbitmq:declare_inboxes` creates queues for users that existed before this (idempotent).

**One message's journey:** `POST …/messages` → row committed → `Message#forward_message_to_rabbitmq` (`after_create_commit`, so a rolled-back row is never published) → `RabbitmqPublisher` publishes one persistent copy per routing key (`Message#inbox_routing_keys`: `room.<id>` for a room, `user.<a>` + `user.<b>` for a private chat) with `queued_at` (ms) added → each recipient's inbox queue → `InboxChannel` consumer (in the web process) → `ActionCable.server.broadcast("inbox_<user_id>", payload)` → solid_cable → every WebSocket of that user → `ack`.

- **Consumer = `InboxChannel`** (`{ channel: 'InboxChannel' }`, no params): `subscribed` streams `inbox_<id>` and starts `UserInbox#start` (own Bunny channel, `prefetch(50)`, `manual_ack: true`); `unsubscribed` calls `stop` (cancel + close), so unacked messages return to the queue. One consumer per open tab; several consumers share the queue round-robin but all broadcast to the same stream, so every tab sees everything. If starting fails (broker down) it logs and still confirms.
- **Backlog:** the consumer sets `backlog: true` on messages whose `queued_at` is before it started (they waited while the user was offline). Ack happens only after the broadcast ("picked up"). A message that can't be delivered (bad JSON, broadcast error) is logged and `reject`ed **without requeue** (it would loop forever; it's still in Postgres).
- **Bunny consumer thread:** `deliver` runs on Bunny's thread, not a request thread, so the broadcast is wrapped in `Rails.application.executor.wrap` (DB connection for solid_cable).
- **No separate worker process anymore.** The old `chat_queue` + `RabbitmqSubscriber` + `ChatChannel`/`RoomChannel` were removed. The empty `chat_queue` may still exist in CloudAMQP (nothing publishes to `chat_message` now).
- **Connection:** `config/initializers/rabbitmq.rb` creates one shared `RABBITMQ_CONNECTION` (`Bunny.new(ENV["BROKER_URL"])`, full `amqps://` CloudAMQP URI) per process and starts it everywhere **except the test env** (CI has no broker). The TLS "no client certificate" warning is expected.
- **Publish failures never fail the request.** `forward_message_to_rabbitmq` rescues `StandardError` and logs it, so `POST` still returns 201 (the row is committed).
- **Channels:** publisher and `UserInbox.declare/delete` open a channel per call and close it in `ensure`; each consumer owns its channel. Don't share a channel across threads without a `Mutex`, never leave channels open (Bunny's ~2047 per-connection limit).
- **Payload:** `id`, `chat_id`, `room_id` (one is null), `sender_id`, `sender` (`User#public_attributes`), `content`, `created_at`, `queued_at`, plus `backlog` added by the consumer.
- **solid_cable in development too:** broadcasts from the Bunny thread must reach every Puma worker/process; solid_cable is the shared "mailbox" (`polling_interval: 0.1.seconds`). `cable` and `primary` both point at `myapp_development`.
- **WebSocket auth** (`app/channels/application_cable/connection.rb`): the JWT travels as an extra `Sec-WebSocket-Protocol` value (not a URL query param — those end up in access logs), decoded with `Warden::JWTAuth::UserDecoder#call(token, :user, nil)` — same decode + revocation check as REST. Spec: `spec/channels/application_cable/connection_spec.rb`.
- `config.action_cable.allowed_request_origins` includes `http://localhost:5173` (the Vite origin) in `config/application.rb`.
- **Frontend:** `action_cable/cable.js` (`getCable()`, one consumer per session with the JWT subprotocol; `disconnectCable()`), `action_cable/inbox.js` (`startInbox()`/`stopInbox()`, one InboxChannel subscription per tab; `useInboxMessages(handler)` for pages). `components/InboxNotifier.jsx`, mounted in `ProtectedRoute`, starts/stops the inbox and shows one Mantine notification summarising `backlog` messages ("N new messages while you were away"). `Chat.jsx`/`Room.jsx` keep messages for their chat/room; `Chats.jsx` updates previews and reloads the list for a chat it doesn't know yet.
- **Duplicate handling:** the sender gets their own message twice (POST response + their inbox copy); `addMessage` skips ids it already has. The notifier ignores your own messages.

## ERB desktop frontend (as of 2026-12-09)

Server-rendered pages on `localhost:3000`, same DB and models as the API. Routes in a `scope module: :web` block in `config/routes.rb`.

- `GET /` (`Web::HomeController`): a mobile User-Agent (`Mobi|Android|iPhone|iPad|iPod`) is redirected to the React app (`config.x.react_app_url`, env `REACT_APP_URL`, default `http://localhost:5173`); a desktop goes to `/room` (logged in) or `/login`.
- Pages: `/login`, `/signup`, `DELETE /logout`, `/room` (main room) and `/rooms/:id`, `/chats`, `/chats/:id`, `/people` (Say hi / Open chat).
- **Look = the React app, copied 1:1** (redesigned 2026-12-10). Stack: **Tailwind** (`tailwindcss-rails`, no Node; source `app/assets/tailwind/application.css`), **ViewComponent** (`app/components`), **Stimulus** (`app/javascript/controllers`), **Turbo**, **rails_icons** (Tabler, the React icon set). When the React design changes, change the ERB version too, and compare both with Playwright screenshots at the same size.
  - The Tailwind `@theme` holds **Mantine's own palettes** (`teal-6` = `#12b886`; Tailwind's default colours are removed) plus Mantine semantic colours (`body`, `text`, `dimmed`, `default-border`, `teal-light`, `glass`…) written with `light-dark()`, Mantine radii/shadows/breakpoints and per-size line heights. Utilities `bg-brand-{45,60,90,120,135}`, `text-brand`, `bg-hero`, `glass`, `wallpaper`, `input-base` mirror `theme.js`/the React styles.
  - **Write class names out in full**: Tailwind only generates classes it finds in the source (`"bg-brand-#{deg}"` silently produces nothing; see `ThemeIconComponent::GRADIENTS`).
  - Dark mode: `<html data-theme>` (inline script in the layout sets it before paint from `localStorage["chattero-theme"]`, else the OS), toggled by `theme_controller.js`; `dark:` variant = `[data-theme=dark]`.
  - Icons: only the used SVGs are in `app/assets/svg/icons/tabler/{outline,filled}`, copied from `frontend/node_modules/@tabler/icons` (same version as React). Don't run `rails_icons:sync` (~10k files); the gem's `/rails_icons` preview route was removed from `routes.rb`.
  - Components: `NavbarComponent` (pill nav; the active pill has `view-transition-name: nav-pill`, so with `<meta name="view-transition">` it slides between pages like framer-motion's `layoutId`), `BrandComponent`, `AvatarComponent` (`GRADIENTS` = React `utils/avatar.js`), `BadgeComponent`, `ButtonComponent`, `ThemeIconComponent`, `PageHeaderComponent`, `ConversationComponent` + `ComposerComponent` + `MessageComponent`, `NoticeComponent` (toasts, below the navbar), `AlertComponent`, `AuthCardComponent` (login/signup with Log in / Sign up tabs). Specs in `spec/components` (`render_inline`).
- **Sending a message** (`Web::PostsMessages` concern): with Turbo the answer is a Turbo Stream that appends `MessageComponent` to `#messages` and clears `#composer-errors` (422 + error text on failure); without JS it's the old 303 redirect + flash. `composer_controller.js` clears the box after success, Enter sends / Shift+Enter newline, character meter (limit read from the `Message` length validation).
- **One message markup:** `MessageComponent` (id `message_<id>`, `data-sender-id`, `data-created-at`, `data-mine`) is used for the page, the Turbo Stream and, as a blank copy in `<template id="message-template">`, by `inbox.js` for live messages (fills `data-slot`s with `textContent`). Turbo's append replaces an element with the same id, so your own message never shows twice even if the inbox copy arrives first. `conversation_controller.js` adds day separators (also from a `<template>`), grouping (`data-grouped`, same sender < 2 min), slide-in and scrolling. Styling of mine/grouped/room uses Tailwind `group-data-*` / `in-data-show-senders` variants.
- **`Web::BaseController < ActionController::Base`** (the JSON controllers are `::API`): `protect_from_forgery`, `require_login` (redirect to `/login`, not Devise's `authenticate_user!`), `current_user` from `session[:user_id]` **+ `session[:user_jti]`**: rotating the jti (API logout, password change) also ends ERB sessions. `log_in` calls `reset_session` first (fixation). Password check is Devise's `valid_password?`.
- `find_chat` raises `RecordNotFound` for non-participants → `public/404.html`, same rule as the API. Message posts reuse the model, so the RabbitMQ publish happens exactly as for the API.
- **Live updates:** `ApplicationCable::Connection` uses the JWT subprotocol when offered; with no token it falls back to the session user (same jti check). An invalid token never falls back. `app/javascript/inbox.js` (importmap; `@rails/actioncable` pinned to the gem's `actioncable.esm.js`) holds one `InboxChannel` subscription per tab across Turbo navigations, appends messages for the open room/chat (`#messages` `data-room-id`/`data-chat-id`, skips ids already on the page) and shows the same "N new messages while you were away" toast as React for `backlog` ones. Logout is a full page load (`data-turbo=false`) so the socket closes.
- Times: `<time datetime>` + `local_time_controller.js` (formats `message`, `chat`, `day`, `date`, same rules as React `utils/time.js`).
- Rack-attack throttles `/login` and `/signup` together with the API paths (`THROTTLED_LOGIN_PATHS`, `THROTTLED_SIGNUP_PATHS`).
- Not in ERB (React only): profile/avatar upload, password change, settings, account deletion.
- Specs: `spec/requests/web/*` (use `web_login(user)` from `spec/support/auth_helpers.rb`), session fallback in `spec/channels/application_cable/connection_spec.rb`. CSRF spec turns `ActionController::Base.allow_forgery_protection` on in an `around` block (it's off in test).

## Avatars (Active Storage)

- `User has_one_attached :avatar`. Files live on disk (`storage/` in dev, `tmp/storage` in test, both gitignored); Postgres only holds `active_storage_*` rows. No vips/ImageMagick on this machine or CI, so **no variants**: the original is stored and the browser crops it round.
- Allowed: PNG/JPEG/WebP/GIF (`User::AVATAR_CONTENT_TYPES`, no SVG — it can carry scripts), max 2 MB (`AVATAR_MAX_SIZE`). The model validates the blob's `content_type`, but **Active Storage takes the browser's declared type when the bytes look like plain text**, so `AvatarsController#update` also sniffs the real bytes with `Marcel::MimeType.for(Pathname)` — don't remove that (spec: "rejects a file that only claims to be an image").
- `PUT /api/v1/users/:user_id/avatar` (multipart, field `avatar`; assign + `save`, so an invalid upload keeps the old one) and `DELETE` (purge → initials). Own account only (403).
- **`User#public_attributes`** (`id, first_name, last_name, avatar_url`) is the one shape for a user going to other people: login/signup responses, users list/show, `other_user` in chats, room message `sender`, live payload `sender`. Use it for any new place, so `avatar_url` is never missing. Exact-JSON specs include `"avatar_url" => nil`.
- `avatar_url` is a relative `/rails/active_storage/...` path; Vite proxies `/rails` to Rails like `/api`. Queries that list users preload with `with_attached_avatar` / `includes(avatar_attachment: :blob)`.
- Frontend: `UserAvatar` passes `src={user.avatar_url}`; Mantine shows the initials when it's null or fails to load. `saveCurrentUser()` (`utils/currentUser.js`) writes `localStorage.user` and fires an event; `useCurrentUser()` (Navbar) re-renders on it — use these instead of writing `localStorage.user` by hand.

## Other backend behavior worth knowing

- **Restart the Rails server after a migration.** A server started before `db:migrate` keeps the old column list cached and raises `unknown attribute 'room_id'`-style 500s, while specs (fresh process) pass. `touch tmp/restart.txt` restarts Puma without stopping `bin/dev`.

- `POST /api/v1/chats` with a `recipient_id` you already have a chat with returns that existing chat (200) instead of a 422, so "open chat" buttons can always POST. API and ERB both go through `Chat.open_between(user, other_id)`, which also handles both users opening the chat at the same moment: the unique index stops the second insert (`RecordNotUnique`) and that request returns the first one's chat instead of a 500. Spec in `chat_spec.rb` replays it step by step.
- `GET /api/v1/chats` returns each chat with `other_user` and `last_message`, newest activity first. Last messages are loaded in **one** query (`last_messages_by_chat_id`, Postgres `DISTINCT ON (chat_id)`), not per chat; `chats_spec.rb` has a query-count spec that fails if an N+1 comes back.
- `DELETE /api/v1/users/:id` requires the account's current `password` (checked with `valid_password?`); destroys the user and, via `dependent: :destroy`, their chats and those chats' messages.
- `PATCH /api/v1/users/:id` with `password` requires `current_password` and then revokes all the user's JWTs (see Auth flow); the frontend should treat a successful password change as a logout.
- **Rate limiting** (`config/initializers/rack_attack.rb`, rack-attack gem, counters in `Rails.cache`): localhost is safelisted (so nothing is throttled in development — comment it out to test), login and signup are throttled per IP, plus a general per-IP limit. Each `throttle`/`blocklist` **name must be unique** — a repeated name silently replaces the earlier rule. Paths must be the real routes (`/api/v1/login`, not `/login`). Throttled requests get a plain-text 429, not JSON.
- Use `:unprocessable_content` for 422 (controllers and specs); `:unprocessable_entity` is deprecated in Rack.
- Message content limit is **1000 characters** (`Message` validation); the frontend mirrors it in `components/Conversation.jsx` (`MAX_LENGTH`) — change both together.
- Devise returns failed-login errors as JSON (`{ "error": "..." }`) only when the request sends `Accept: application/json`; `AuthPage.jsx` does. Signup errors come as `{ "errors": [...] }`.

## Testing conventions

- **A spec must fail when the behavior breaks.** Check new specs by temporarily breaking the code they cover (e.g. remove a line in the model) and confirming the spec goes red, then restore. A spec that passes either way tests nothing.
- **Mocks: set up before acting.** `expect(x).to receive(:m)` only sees calls made *after* it; or use `allow(...)` before the action and `have_received` after. `expect(obj).to receive(:m)` also *replaces* the method, so code inside it (e.g. a `rescue`) never runs.
- **RabbitMQ in specs:** `after_create_commit` runs in transactional specs, so `spec/rails_helper.rb` stubs `RabbitmqPublisher.new` (returning `instance_double(RabbitmqPublisher, publish: nil)`) and `UserInbox.declare`/`.delete` globally — no spec touches CloudAMQP. `spec/services/*` test the real classes with `and_call_original` and Bunny `instance_double`s (`user_inbox_spec.rb` captures the `queue.subscribe` block to play a delivery). Specs about publishing set their own `allow(RabbitmqPublisher).to receive(:new)...`, which overrides it. `spec/models/message_spec.rb` shows the payload and the publish-failure (`and_raise`) patterns.
- **Validations:** setup records with `create` (FactoryBot's `save!` raises if invalid); the record under test with `build` + `valid?`, then check the specific error (`errors[:base]` for `Chat#unique_user_pair`, `errors[:recipient_id]` for the self-chat rule) rather than only `not_to be_valid`. `valid?` on an already-saved record runs in update mode, so `on: :create` rules are skipped. The DB unique index is tested with `save(validate: false)` → `ActiveRecord::RecordNotUnique`.
- **Request specs:** parse JSON (`response.parsed_body`) and compare exact ids; `response.body.include?(id.to_s)` matches digits anywhere (timestamps, other ids).
- **Helpers:** `auth_headers_for(user)` (`spec/support/auth_helpers.rb`) logs in and raises if that fails; `travel`/`freeze_time` are available (TimeHelpers in `rails_helper`). Channel specs live in `spec/channels/` (`stub_connection`, `connect headers: { "Sec-WebSocket-Protocol" => ... }`).
- **Breaking code to check a spec — traps:** `raise_on_missing_callback_actions` is on, so `before_action ..., except: :x` in `BaseController` raises in controllers without `x` (break one controller instead). devise-jwt already adds the Devise login/logout routes to `dispatch_requests`/`revocation_requests` by itself (only the signup entry in `devise.rb` matters), and `JTIMatcher` overwrites `jti` on create — breaking those config lines changes nothing.

## Frontend status (as of 2026-12-09)

- **Routing** (`App.jsx`): `/` → `/room` when a token is stored, else `/about` (public landing). Login also lands on `/room` (the main room, `pages/Room.jsx`; `/room/:id` for other rooms). `/auth` login/signup. Logged-in pages (`/chats`, `/chat/:id`, `/users`, `/profile`, `/settings`) are children of a **layout route** `<Route element={<ProtectedRoute />}>` — `ProtectedRoute` renders the backdrop + `Navbar` + `<Outlet />`. All app routes share one `AnimatePresence` key (`'app'`) so the navbar stays mounted between pages (its active-tab pill animates via framer-motion `layoutId`); public pages are keyed by path.
- **Shared app design** (keep all logged-in pages consistent with these):
  - `components/AppPage.jsx`: `PageShell` (container + fade-in, bottom padding for the mobile tab bar), `PageHeader` (eyebrow badge + title with gradient `highlight` word + description + `right` slot), `SectionCard` (glass card with gradient icon; `tone="danger"` for destructive sections), `AppBackdrop` (static teal/blue blobs).
  - `theme.js`: `heroGradient` (page background) and `glassSurface` (frosted card/bar style).
  - `components/UserAvatar.jsx` + `utils/avatar.js`: initials avatar whose gradient is picked from the user id (teal/blue/violet family); `gradientBackground()` for matching banners.
  - `utils/time.js`: all date formatting (bubble time `11:23` today / `28.10` older, day separators, chat-list times).
  - `utils/currentUser.js`: `getCurrentUser()` (safe read of `localStorage.user`) and `clearSession()` (disconnect cable + remove token/user).
  - **Ending a session:** `apiFetch` (`api.js`) calls `clearSession()` on any 401 and redirects to `/auth?reason=expired`; a successful password change in `Profile.jsx` does the same with `?reason=password_changed` (the server revoked every token). `AuthPage` shows a blue notice for those `reason` values (`SESSION_NOTICES`). Navbar logout calls `DELETE /api/v1/logout` first, so it also revokes server-side.
- **Navbar**: glass top bar (`--app-top-h`) with desktop pill nav, theme toggle, avatar menu; below Mantine's `sm` breakpoint a fixed bottom tab bar (`--app-bottom-h`). Those CSS variables live in `index.css`; full-height pages (the chat window) size themselves with `calc(100dvh - var(--app-top-h) - var(--app-bottom-h))`.
- **Shared conversation UI** (`components/Conversation.jsx`): `MessageList` (day separators, grouped bubbles, scroll-to-bottom; `showSenders` adds avatar + name for rooms) and `MessageComposer` (character meter, Enter to send). Both `Chat.jsx` and `Room.jsx` use them — change bubble/composer look there, once. `MAX_LENGTH` lives there now.
- **Pages**: `Room` (main room, first navbar tab), `Chats` (live-updating list), `Chat` (route component renders `<ChatRoom key={id}>` so switching chats resets state; header, day separators, character meter, Enter to send / Shift+Enter newline), `Users` (People — cards say "Open chat" if a chat exists), `Profile` (photo upload/remove + name + password), `Settings` (Light/Dark/System + delete account with password confirmation modal).
- `localStorage` holds `token` (`"Bearer …"`) and `user` (`{ id, first_name, last_name, avatar_url }`), written only via `saveCurrentUser()`. `Profile` updates it after a name or photo change.
- Uses `@mantine/core` for UI (not Tailwind/shadcn) and `framer-motion` for animation. Dark mode is wired via Mantine's `useMantineColorScheme()`; custom backgrounds use the CSS `light-dark()` function to adapt, since Mantine's own color-shade variables (`gray-0`..`gray-9`) do *not* shift between light/dark — use the semantic tokens (`--mantine-color-default`, `--mantine-color-default-border`) for anything that should adapt.
- Design of the public pages (About/Auth) has gone through several iterations; the logged-in app now follows the same palette and should stay visually consistent with it.

## Semester project: requirements status and next steps (as of 2026-12-09)

The teacher's grading: max 20 points. **All four mandatory requirements are needed to pass** (10 pts); each optional one is worth up to 2 pts.

**Mandatory**
- [x] GUI: React app (mobile, port 5173) + ERB desktop app (port 3000, `/` sends phones to React). Done 2026-12-09. Confirmed by the user 2026-12-09: the teacher's "web + mobile/desktop" means exactly mobile = React, desktop = Rails ERB, so this requirement is met.
- [x] Login on every frontend against one shared DB: React (JWT) and ERB (session cookie), same `users` table.
- [x] Opening the app lands in the **main room**; everyone can post, only logged-in users can read.
- [x] Offline users' messages **wait in their RabbitMQ queue** until they log in and pick them up (per-user inbox queues + "while you were away" toast). Verified on CloudAMQP.

**Optional**
- [x] Direct (private) messages
- [x] Messages stored and reloaded after re-login
- [x] Avatars (upload/change/remove, initials fallback)
- [ ] Notification about a message in a room/chat you aren't viewing (block 4; only the backlog toast and live chat-list previews exist)
- [ ] "Queued" and "delivered" timestamps in the user's timezone (block 3; `queued_at` already travels in the payload)
- [ ] Sending files/images (block 7; reuse Active Storage)

**Workflow for these blocks** (user's choice): Claude writes the code (backend, React **and ERB**: both frontends must get every new feature), finishes one block completely (specs, mutation check, Playwright check against the real app, CLAUDE.md), then stops and shows the changes for review before starting the next one. Keep explanations short; tell the user about important changes (security, config, behaviour of existing features).

**State (2026-12-10):** block 5 is committed (`0683f24`). **Not committed yet:** the ERB redesign (Tailwind + ViewComponent + Stimulus + Turbo + rails_icons, see the ERB section; 243 specs green, rubocop + brakeman clean, checked in Playwright against React in light and dark mode), waiting for the user's review. The user's own uncommitted comment removals in `message.rb`, `user.rb`, `routes.rb` are theirs: leave them.

**Next session, in order:**
1. **Block 3: "queued" and "delivered" timestamps** in the user's timezone. `queued_at` (ms) is already in the live payload. Store delivery per recipient (e.g. a `message_receipts` table: `message_id`, `user_id`, `delivered_at`, unique pair), written by `UserInbox#deliver` right after the broadcast/ack (it runs on Bunny's thread: inside `Rails.application.executor.wrap`). Show both times on a message (React `Conversation.jsx` bubble + ERB `MessageComponent`), formatted in the browser (`utils/time.js`, `local_time_controller.js`). **Decided 2026-12-10 (option A):** for room messages each reader sees only their own receipt ("queued 14:02 · delivered 14:05"); no "delivered to N". In ERB the times go into `MessageComponent` (and its live template).
2. **Block 4: notifications** for messages in a room/chat you aren't viewing: unread badges in the React navbar/Chats list and the ERB sidebar, plus a toast/notice. Both frontends already receive every message through `InboxChannel` (React `useInboxMessages`, ERB `inbox.js` `received`). Also move the React toast below the navbar (it covers the avatar menu).
3. **Block 7: files/images** in messages: Active Storage like avatars (sniff real bytes with Marcel, size limit, no SVG), message `content` may then be optional when a file is attached (keep the `messages_chat_xor_room` rule), add to the live payload and both frontends.
4. Optional cleanups: message pagination (all messages load at once), delete the unused `chat_queue` in the CloudAMQP dashboard.

**Practical notes from earlier sessions:**
- After changing middleware/initializers/`config/*`, restart Puma (`touch tmp/restart.txt`); controllers/models/views reload by themselves.
- Playwright MCP may only write screenshots under `frontend/` (use `.playwright-mcp/…`, gitignored). Test users made for a Playwright check go in the dev DB: delete them afterwards (`DELETE /api/v1/users/:id` with the password).
- Mutation checks: back up the file to the scratchpad first and always restore it, then re-run the full suite.
- RSpec `let` is lazy: a record only referenced by attribute values (e.g. an email typed into a form) needs `let!`.

**Loose ends:** the unused `chat_queue` may still exist in CloudAMQP (can be deleted in its dashboard).
