// Live messages for the ERB pages: the same InboxChannel (RabbitMQ per-user inbox queue)
// the React app uses. The WebSocket logs in with the session cookie (no JWT here; see
// ApplicationCable::Connection). One subscription per tab: this module survives Turbo
// navigations, so the RabbitMQ consumer isn't restarted on every page.
//
// No markup is written here: messages and toasts are clones of the server-rendered
// <template>s (MessageComponent, NoticeComponent), filled with textContent only (message
// text and names come from other users, never innerHTML).
import { createConsumer } from "@rails/actioncable"

let consumer = null
let subscription = null
let backlog = []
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
  if (message.backlog && message.sender_id !== me) noteBacklog(message)

  const list = document.getElementById("messages")
  if (!list) return
  const here = (message.room_id && String(message.room_id) === list.dataset.roomId) ||
               (message.chat_id && String(message.chat_id) === list.dataset.chatId)
  // Already on the page: rendered from the database, or your own message after sending
  if (!here || document.getElementById(`message_${message.id}`)) return

  list.append(buildMessage(message, me, JSON.parse(list.dataset.avatarGradients)))
}

function buildMessage(message, me, gradients) {
  const node = document.getElementById("message-template").content.firstElementChild.cloneNode(true)
  node.id = `message_${message.id}`
  node.dataset.messageId = message.id
  node.dataset.senderId = message.sender_id
  node.dataset.createdAt = message.created_at
  if (message.sender_id === me) node.dataset.mine = ""

  const sender = message.sender || {}
  fill(node, "content", message.content)
  fill(node, "sender-name", `${sender.first_name ?? ""} ${sender.last_name ?? ""}`.trim())
  node.querySelector("[data-slot=time]").setAttribute("datetime", message.created_at) // local-time formats it
  fillAvatar(node.querySelector("[data-slot=avatar]"), sender, gradients)
  return node
}

function fill(node, slot, text) {
  node.querySelector(`[data-slot="${slot}"]`).textContent = text
}

// The template's avatar is a blank initials circle: give it this sender's initials and
// gradient (AvatarComponent::GRADIENTS), or swap in their photo
function fillAvatar(slot, user, gradients) {
  const blank = slot.firstElementChild
  if (user.avatar_url) {
    const img = document.createElement("img")
    img.className = blank.className
    img.style.cssText = blank.style.cssText
    img.style.backgroundImage = ""
    img.src = user.avatar_url
    img.alt = `${user.first_name} ${user.last_name}`
    blank.replaceWith(img)
  } else {
    const [from, to] = gradients[Math.abs(user.id || 0) % gradients.length]
    blank.textContent = `${user.first_name?.[0] ?? ""}${user.last_name?.[0] ?? ""}`.toUpperCase()
    blank.style.backgroundImage = `linear-gradient(135deg, ${from}, ${to})`
  }
}

// Messages that waited in the RabbitMQ queue while you were offline arrive in a burst:
// one toast for the whole burst (same text as the React InboxNotifier)
function noteBacklog(message) {
  backlog.push(message)
  clearTimeout(backlogTimer)
  backlogTimer = setTimeout(() => {
    const notices = document.getElementById("notices")
    const template = document.getElementById("notice-template")
    if (notices && template) {
      const notice = template.content.firstElementChild.cloneNode(true)
      notice.querySelector("[data-slot=title]").textContent =
        `${backlog.length} new message${backlog.length === 1 ? "" : "s"} while you were away`
      notice.querySelector("[data-slot=message]").textContent = describe(backlog)
      notices.append(notice)
    }
    backlog = []
  }, 800)
}

function describe(messages) {
  const roomCount = messages.filter((message) => message.room_id).length
  const senders = [...new Set(messages.filter((message) => message.chat_id).map((message) => message.sender?.first_name))]
  const parts = []
  if (roomCount) parts.push(`${roomCount} in the main room`)
  if (senders.length) parts.push(`private from ${senders.join(", ")}`)
  return parts.join(" · ")
}
