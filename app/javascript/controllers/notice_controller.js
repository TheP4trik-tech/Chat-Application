import { Controller } from "@hotwired/stimulus"

// A toast closes itself after a few seconds, or with its × button
export default class extends Controller {
  connect() {
    this.timer = setTimeout(() => this.close(), 6000)
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  close() {
    this.element.remove()
  }
}
