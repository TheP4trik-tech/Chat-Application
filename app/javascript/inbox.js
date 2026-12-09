// Live messages for the ERB pages: the same InboxChannel (RabbitMQ per-user inbox queue)
// the React app uses. The WebSocket logs in with the session cookie (no JWT here; see
// ApplicationCable::Connection). One subscription per tab: this module survives Turbo
// navigations, so the RabbitMQ consumer isn't restarted on every page.
import { createConsumer } from "@rails/actioncable"
import { formatLocal } from "local_time"
import { scrollToBottom } from "composer"

let consumer = null
let subscription = null
let backlogCount = 0
let backlogTimer = null

function currentUserId() {
  return Number(document.querySelector('meta[name="current-user-id"]')?.content) || null
}

function start() {
  if (subscription) return
  consumer = createConsumer()
  subscription = consumer.subscriptions.create({ channel: "InboxChannel" }, { received })
}

function stop() {
  consumer?.disconnect()
  consumer = null
  subscription = null
}

// Logged-in pages carry the meta tag; the login page (after logout) doesn't
document.addEventListener("turbo:load", () => (currentUserId() ? start() : stop()))

function received(message) {
  const me = currentUserId()
  if (message.backlog && message.sender_id !== me) noteBacklog()

  const list = document.getElementById("messages")
  if (!list) return
  const here = (message.room_id && String(message.room_id) === list.dataset.roomId) ||
               (message.chat_id && String(message.chat_id) === list.dataset.chatId)
  // Already on the page: rendered from the database, or your own message after sending
  if (!here || list.querySelector(`[data-message-id="${message.id}"]`)) return

  list.querySelector(".empty")?.remove()
  const nearBottom = list.scrollHeight - list.scrollTop - list.clientHeight < 120
  list.append(buildMessage(message, me, list.dataset.showSender === "true"))
  if (nearBottom || message.sender_id === me) scrollToBottom()
}

// Same markup as app/views/web/shared/_message.html.erb. textContent only, never innerHTML:
// message text and names come from other users.
function buildMessage(message, me, showSender) {
  const mine = message.sender_id === me
  const row = el("div", `message ${mine ? "mine" : "theirs"}`)
  row.dataset.messageId = message.id

  const bubble = el("div", "bubble")
  const sender = message.sender || {}
  const name = `${sender.first_name ?? ""} ${sender.last_name ?? ""}`.trim()
  if (showSender && !mine) {
    row.append(avatar(sender, name))
    bubble.append(el("div", "sender", name))
  }
  bubble.append(el("div", "text", message.content))
  const meta = el("div", "meta")
  const time = el("time", null, formatLocal(new Date(message.created_at)))
  time.setAttribute("datetime", message.created_at)
  meta.append(time)
  bubble.append(meta)
  row.append(bubble)
  return row
}

const GRADIENTS = [["#14b8a6", "#0ea5e9"], ["#0ea5e9", "#6366f1"], ["#8b5cf6", "#d946ef"], ["#10b981", "#14b8a6"], ["#3b82f6", "#8b5cf6"]]

function avatar(user, name) {
  const size = "width:30px;height:30px;font-size:12px"
  if (user.avatar_url) {
    const img = el("img", "avatar")
    img.src = user.avatar_url
    img.alt = name
    img.style.cssText = size
    return img
  }
  const [from, to] = GRADIENTS[(user.id || 0) % GRADIENTS.length]
  const span = el("span", "avatar", `${user.first_name?.[0] ?? ""}${user.last_name?.[0] ?? ""}`.toUpperCase())
  span.style.cssText = `${size};background:linear-gradient(135deg,${from},${to})`
  return span
}

function el(tag, className, text) {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (text != null) node.textContent = text
  return node
}

// Messages that waited in the RabbitMQ queue while you were offline arrive in a burst:
// one notice for the whole burst
function noteBacklog() {
  backlogCount += 1
  clearTimeout(backlogTimer)
  backlogTimer = setTimeout(() => {
    const notices = document.getElementById("notices")
    if (notices) {
      const notice = el("div", "notice notice-info",
        `${backlogCount} new message${backlogCount === 1 ? "" : "s"} while you were away`)
      notices.append(notice)
      setTimeout(() => notice.remove(), 6000)
    }
    backlogCount = 0
  }, 400)
}
