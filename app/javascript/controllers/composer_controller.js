import { Controller } from "@hotwired/stimulus"

// Message box (React MessageComposer): Enter sends, Shift+Enter is a new line, the meter shows
// how close you are to the limit, the send button is off while the box is empty, and the
// box clears after a successful send (the Turbo Stream answer adds the message to the list).
export default class extends Controller {
  static targets = ["form", "input", "submit", "meter", "bar", "count"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  keydown(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing) return
    event.preventDefault()
    if (this.inputTarget.value.trim() !== "") this.formTarget.requestSubmit()
  }

  update() {
    const length = this.inputTarget.value.length
    const ratio = Math.min(length / this.maxValue, 1)
    const level = ratio >= 1 ? "full" : ratio >= 0.8 ? "warn" : "ok"

    this.barTarget.style.width = `${ratio * 100}%`
    this.barTarget.dataset.level = level
    this.countTarget.dataset.level = level
    this.countTarget.textContent = `${length} / ${this.maxValue}`
    this.meterTarget.setAttribute("aria-valuenow", length)
    this.submitTarget.disabled = this.inputTarget.value.trim() === ""
    this.autosize()
  }

  sent(event) {
    if (!event.detail.success) return
    this.inputTarget.value = ""
    this.update()
    this.inputTarget.focus()
  }

  // Up to 5 lines like the React Textarea; browsers with CSS field-sizing do it themselves
  autosize() {
    if (CSS.supports("field-sizing", "content")) return
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${Math.min(this.inputTarget.scrollHeight + 2, 120)}px`
  }
}
