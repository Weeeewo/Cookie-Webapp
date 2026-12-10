import { Controller } from "@hotwired/stimulus"

// Counts down to a deadline in days, hours and minutes. The server renders the first values.
export default class extends Controller {
  static values = { deadline: String }
  static targets = ["days", "hours", "mins"]

  connect() {
    this.timer = setInterval(() => this.tick(), 20000)
  }

  disconnect() { clearInterval(this.timer) }

  tick() {
    const minutes = Math.max(0, Math.floor((new Date(this.deadlineValue) - new Date()) / 60000))
    this.daysTarget.textContent = Math.floor(minutes / 1440)
    this.hoursTarget.textContent = String(Math.floor((minutes % 1440) / 60)).padStart(2, "0")
    this.minsTarget.textContent = String(minutes % 60).padStart(2, "0")
  }
}
