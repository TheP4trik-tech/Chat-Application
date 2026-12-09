import { Controller } from "@hotwired/stimulus"

// <time datetime="…" data-controller="local-time" data-local-time-format-value="…">:
// the server only knows UTC, so the browser writes the time in its own timezone.
// Same rules as the React app (frontend/src/utils/time.js).
const pad = (number) => String(number).padStart(2, "0")

export function daysAgo(date) {
  const now = new Date()
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate())
  const day = new Date(date.getFullYear(), date.getMonth(), date.getDate())
  return Math.round((today - day) / 86400000)
}

const clock = (date) => `${pad(date.getHours())}:${pad(date.getMinutes())}`
const fullDate = (date) => `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()}`

export const formats = {
  // under a bubble: 11:23 today, 28.10 older
  message: (date) => (daysAgo(date) === 0 ? clock(date) : `${date.getDate()}.${date.getMonth() + 1}`),
  // chat list: 14:05 today, Yesterday, Mon this week, otherwise 3. 12. 2026
  chat: (date) => {
    const diff = daysAgo(date)
    if (diff === 0) return clock(date)
    if (diff === 1) return "Yesterday"
    if (diff < 7) return date.toLocaleDateString([], { weekday: "short" })
    return fullDate(date)
  },
  // day separator: Today, Yesterday, 28. 10. 2026
  day: (date) => {
    const diff = daysAgo(date)
    if (diff === 0) return "Today"
    if (diff === 1) return "Yesterday"
    return fullDate(date)
  },
  date: fullDate,
  full: (date) => `${fullDate(date)} ${clock(date)}`,
  // queued / delivered: 14:02:05 today, 28.10 14:02:05 older
  receipt: (date) => {
    const time = `${clock(date)}:${pad(date.getSeconds())}`
    return daysAgo(date) === 0 ? time : `${date.getDate()}.${date.getMonth() + 1} ${time}`
  },
}

export default class extends Controller {
  static values = { format: String }

  connect() {
    this.render()
    // inbox.js sets "datetime" later on messages already on the page (delivered time)
    this.observer = new MutationObserver(() => this.render())
    this.observer.observe(this.element, { attributes: true, attributeFilter: ["datetime"] })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  render() {
    const date = new Date(this.element.getAttribute("datetime"))
    if (Number.isNaN(date.getTime())) return
    this.element.textContent = (formats[this.formatValue] || formats.message)(date)
    this.element.title = formats.full(date)
  }
}
