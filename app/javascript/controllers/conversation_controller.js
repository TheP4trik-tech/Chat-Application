import { Controller } from "@hotwired/stimulus"
import { formats } from "controllers/local_time_controller"

// The message list (React MessageList): day separators ("Today", "Yesterday", a date) in the
// browser's timezone, grouping (same sender within 2 minutes → tighter, no repeated name),
// scrolled to the bottom on open, and new messages (Turbo Stream after sending, or live from
// inbox.js) slide in and are scrolled into view when you were already near the bottom.
const GROUP_WINDOW_MS = 2 * 60 * 1000

export default class extends Controller {
  static values = { me: Number }

  connect() {
    this.nearBottom = true
    this.decorate()
    this.scrollToBottom()
    this.onScroll = () => {
      this.nearBottom = this.element.scrollHeight - this.element.scrollTop - this.element.clientHeight < 120
    }
    this.element.addEventListener("scroll", this.onScroll, { passive: true })

    this.observer = new MutationObserver((mutations) => {
      const added = mutations.flatMap((mutation) => [...mutation.addedNodes])
        .filter((node) => node.nodeType === Node.ELEMENT_NODE && node.matches("[data-message]"))
      if (added.length === 0) return // our own day separators, not messages

      const wasNearBottom = this.nearBottom
      added.forEach((node) => node.classList.add("animate-bubble-in"))
      this.decorate()
      if (wasNearBottom || added.some((node) => Number(node.dataset.senderId) === this.meValue)) {
        this.scrollToBottom("smooth")
      }
    })
    this.observer.observe(this.element, { childList: true })
  }

  disconnect() {
    this.observer?.disconnect()
    this.element.removeEventListener("scroll", this.onScroll)
  }

  decorate() {
    this.element.querySelectorAll("[data-day-separator]").forEach((separator) => separator.remove())

    let previous = null
    this.element.querySelectorAll("[data-message]").forEach((message) => {
      const date = new Date(message.dataset.createdAt)
      const newDay = !previous || previous.date.toDateString() !== date.toDateString()
      const grouped = !newDay && previous.senderId === message.dataset.senderId && date - previous.date < GROUP_WINDOW_MS

      if (newDay) message.before(this.daySeparator(date))
      if (grouped) message.dataset.grouped = ""
      else delete message.dataset.grouped

      previous = { date, senderId: message.dataset.senderId }
    })
  }

  daySeparator(date) {
    const separator = document.getElementById("day-separator-template").content.firstElementChild.cloneNode(true)
    separator.querySelector("[data-slot=label]").textContent = formats.day(date)
    return separator
  }

  scrollToBottom(behavior = "auto") {
    this.element.scrollTo({ top: this.element.scrollHeight, behavior })
    this.nearBottom = true
  }
}
