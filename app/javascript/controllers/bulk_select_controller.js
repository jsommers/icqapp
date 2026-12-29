import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="bulk-select": checkboxes with a "select all" box
// and a submit button that shows how many are checked.
export default class extends Controller {
  static targets = ["all", "item", "submit"]

  connect() {
    this.update()
  }

  toggleAll() {
    this.itemTargets.forEach((item) => { item.checked = this.allTarget.checked })
    this.update()
  }

  update() {
    const count = this.itemTargets.filter((item) => item.checked).length
    this.allTarget.checked = count > 0 && count === this.itemTargets.length
    this.allTarget.indeterminate = count > 0 && count < this.itemTargets.length
    this.submitTarget.disabled = count === 0
    this.submitTarget.textContent = `Delete selected (${count})`
  }
}
