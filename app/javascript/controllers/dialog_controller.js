import { Controller } from "@hotwired/stimulus"

// Opens and closes a native <dialog> (Seasonal: "Semua rasa musiman").
export default class extends Controller {
  static targets = ["dialog"]

  open() { this.dialogTarget.showModal() }
  close() { this.dialogTarget.close() }
}
