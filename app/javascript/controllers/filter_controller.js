import { Controller } from "@hotwired/stimulus"

// Search box on Chats / People: hides items whose data-filter-text doesn't contain the query
export default class extends Controller {
  static targets = ["input", "item", "empty"]

  apply() {
    const query = this.inputTarget.value.trim().toLowerCase()
    let visible = 0
    this.itemTargets.forEach((item) => {
      const match = item.dataset.filterText.includes(query)
      item.hidden = !match
      if (match) visible += 1
    })
    if (this.hasEmptyTarget) this.emptyTarget.classList.toggle("hidden", visible > 0)
  }
}
