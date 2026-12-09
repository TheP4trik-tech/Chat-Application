import { Controller } from "@hotwired/stimulus"

// Eye button on a password field (React: Mantine <PasswordInput>)
export default class extends Controller {
  static targets = ["input", "button", "show", "hide"]

  toggle() {
    const reveal = this.inputTarget.type === "password"
    this.inputTarget.type = reveal ? "text" : "password"
    this.showTarget.classList.toggle("hidden", reveal)
    this.hideTarget.classList.toggle("hidden", !reveal)
    this.buttonTarget.setAttribute("aria-label", reveal ? "Hide password" : "Show password")
  }
}
