# Lazy "cron": runs at the start of each request. Expires unpaid orders and moves batches
# through scheduled -> open -> closed by their opens_at / closes_at.
module Housekeeping
  def self.run(now: Time.current)
    expired = ActiveRecord::Base.connection.select_value(
      ActiveRecord::Base.sanitize_sql([ "SELECT expire_unpaid_orders(?)", now ])
    ).to_i
    if expired.positive?
      # The SQL function stamps cancelled_at with `now`; the dedupe key stops repeat emails.
      Order.cancelled.where(cancel_reason: "payment_timeout", cancelled_at: (now - 1.second)..(now + 1.second))
           .find_each { Notification.enqueue(_1, :order_cancelled) }
    end
    # Close before open so at most one batch is open at a time.
    closed = PreorderBatch.live.open.where(closes_at: ..now).update_all(status: "closed", updated_at: now)
    opened = 0
    unless PreorderBatch.live.open.exists?
      due = PreorderBatch.live.scheduled.where(opens_at: ..now).where("closes_at > ?", now).order(:opens_at).first
      opened = due ? PreorderBatch.where(id: due.id).update_all(status: "open", updated_at: now) : 0
    end
    { expired: expired, opened: opened, closed: closed }
  end
end
