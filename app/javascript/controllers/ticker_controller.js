import { Controller } from "@hotwired/stimulus"

// Pauses and resumes the moving band above the header.
export default class extends Controller {
  toggle(event) {
    const paused = this.element.classList.toggle("is-paused")
    event.currentTarget.setAttribute("aria-pressed", paused)
  }
}
