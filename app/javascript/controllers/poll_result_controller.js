import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="poll-result"
export default class extends Controller {
  static targets = ["responses", "toggle"]

  toggle() {
    this.responsesTarget.hidden = !this.responsesTarget.hidden
    this.toggleTarget.setAttribute("aria-expanded", String(!this.responsesTarget.hidden))
  }
}
