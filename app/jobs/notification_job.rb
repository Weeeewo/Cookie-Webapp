class NotificationJob < ApplicationJob
  # shortcut: one attempt, failures are marked failed and shown nowhere yet; add retries with backoff
  # (flowchart 09) when the owner starts relying on email.
  def perform(notification)
    return unless notification.queued?

    notification.mailer.with(notification: notification).public_send(notification.template_key).deliver_now
    notification.update!(status: "sent", sent_at: Time.current, attempts: notification.attempts + 1)
  rescue StandardError => e
    notification.update!(status: "failed", error_message: e.message.truncate(500), attempts: notification.attempts + 1)
  end
end
