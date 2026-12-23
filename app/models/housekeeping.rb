# Lazy "cron": runs at the start of each request. Expires unpaid orders and moves batches
# through scheduled -> open -> closed by their opens_at / closes_at.
module Housekeeping
  def self.run(now: Time.current)
    expired = expire_unpaid_orders(now)
    # Close before open so at most one batch is open at a time.
    closed = PreorderBatch.live.open.where(closes_at: ..now).update_all(status: "closed", updated_at: now)
    opened = 0
    unless PreorderBatch.live.open.exists?
      due = PreorderBatch.live.scheduled.where(opens_at: ..now).where("closes_at > ?", now).order(:opens_at).first
      opened = due ? PreorderBatch.where(id: due.id).update_all(status: "open", updated_at: now) : 0
    end
    { expired: expired, opened: opened, closed: closed }
  end

  # Orders with a receipt waiting for review are left for the owner.
  def self.expire_unpaid_orders(now)
    overdue = Order.pending_payment.where(payment_due_at: ...now)
                   .where.not(id: Payment.where(status: %w[awaiting_verification succeeded]).select(:order_id))
    return 0 unless overdue.exists? # a plain read, so most requests skip the write lock

    Order.transaction do
      # Looks again under the write lock, so two requests can't expire the same order.
      overdue.order(:payment_due_at).to_a.each do |order|
        order.update!(cancel_reason: "payment_timeout")
        order.transition_to!(:cancelled, actor: "system", note: "Payment window expired")
        order.payments.pending.update_all(status: "expired", updated_at: now)
      end.size
    end
  end
  private_class_method :expire_unpaid_orders
end
