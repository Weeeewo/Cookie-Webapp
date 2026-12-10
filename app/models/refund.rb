class Refund < ApplicationRecord
  class TooLarge < StandardError; end

  include MethodColumn
  enum :status, %w[pending completed failed].index_with(&:itself)
  belongs_to :order
  belongs_to :payment, optional: true
  belongs_to :processor, class_name: "AdminUser", foreign_key: :processed_by, optional: true

  validates :amount, numericality: { only_integer: true, greater_than: 0 }
  validates :reason, presence: true
  validates :method, inclusion: { in: %w[bank_transfer cash other] }

  # Manual refunds: the owner sends the money, then records it here. A refund that brings
  # amount_refunded up to amount_paid moves a cancelled or completed order to refunded.
  def self.record!(order:, amount:, method:, reason:, admin:, reference: nil, now: Time.current)
    transaction do
      order.lock!
      amount = amount.to_i
      raise TooLarge, "Refund melebihi jumlah yang sudah dibayar" if order.amount_refunded + amount > order.amount_paid

      refund = order.refunds.create!(amount: amount, method: method, reason: reason, provider_refund_id: reference.presence,
                                     status: "completed", processor: admin, processed_at: now,
                                     payment: order.payments.succeeded.order(:paid_at).last)
      order.update!(amount_refunded: order.amount_refunded + amount)
      AuditLog.create!(admin_user: admin, actor_type: "admin", action: "order.refund_recorded", entity_type: "Order",
                       entity_id: order.id, after: { amount: amount, method: method, reference: reference })
      if order.amount_refunded == order.amount_paid && OrderTransition.allowed?(order.status, :refunded)
        order.transition_to!(:refunded, actor: "admin", admin: admin)
      end
      refund
    end
  end
end
