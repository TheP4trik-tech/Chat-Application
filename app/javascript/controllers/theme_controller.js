import { Controller } from "@hotwired/stimulus"

// Light/dark toggle (React: Mantine's color scheme). The choice is saved; until then the
// OS setting wins (see the inline script in the layout, which runs before the first paint).
export default class extends Controller {
  toggle() {
    const theme = document.documentElement.dataset.theme === "dark" ? "light" : "dark"
    document.documentElement.dataset.theme = theme
    localStorage.setItem("chattero-theme", theme)
  }
}
