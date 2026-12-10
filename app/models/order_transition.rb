# Allowed order status changes, from docs/flowcharts/05-order-status-state-machine.mmd
# (out_for_delivery is P2 delivery, left out).
module OrderTransition
  ALLOWED = {
    "pending_payment" => %w[paid cancelled],
    "paid" => %w[confirmed cancelled],
    "confirmed" => %w[in_production cancelled],
    "in_production" => %w[ready cancelled],
    "ready" => %w[completed cancelled],
    "cancelled" => %w[paid refunded],
    "completed" => %w[refunded]
  }.freeze

  TIMESTAMPS = { "paid" => :paid_at, "confirmed" => :confirmed_at, "ready" => :ready_at,
                 "completed" => :completed_at, "cancelled" => :cancelled_at }.freeze

  NOTIFICATIONS = { "paid" => :payment_received, "cancelled" => :order_cancelled,
                    "ready" => :order_ready, "refunded" => :order_refunded }.freeze

  REASON_REQUIRED_FROM = %w[in_production ready].freeze

  def self.allowed?(from, to) = ALLOWED.fetch(from.to_s, []).include?(to.to_s)
end
