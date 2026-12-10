class PaymentProof < ApplicationRecord
  class LateAndFull < StandardError; end

  TYPES = %w[image/jpeg image/png image/webp application/pdf].freeze
  MAX_SIZE = 5.megabytes

  enum :status, %w[pending_review approved rejected].index_with(&:itself)
  belongs_to :payment
  belongs_to :reviewer, class_name: "AdminUser", foreign_key: :reviewed_by, optional: true
  has_one_attached :file

  validates :sender_bank, length: { maximum: 60 }
  validates :sender_account_name, length: { maximum: 120 }
  validates :transfer_amount, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :rejection_reason, presence: true, if: :rejected?
  validate :file_is_a_receipt, on: :create

  # Records the payment, then moves the order to paid (and confirmed, if auto-confirm is on).
  # An order that expired meanwhile is reinstated if its day still has room; otherwise the
  # payment stays recorded so the owner can refund it, and LateAndFull is raised.
  def approve!(admin, now: Time.current)
    order = payment.order
    refund_needed = nil
    transaction do
      order.lock! # orders before payments: the same lock order as expire_unpaid_orders
      payment.lock!
      lock!
      return self if approved?

      update!(status: "approved", reviewer: admin, reviewed_at: now)
      payment.update!(status: "succeeded", paid_at: now, verifier: admin, verified_at: now)
      order.update!(amount_paid: order.total_amount)

      if order.pending_payment?
        order.mark_quota_sold!
        order.transition_to!(:paid, actor: "admin", admin: admin)
      elsif order.cancelled? && order.cancel_reason == "payment_timeout"
        begin
          order.reserve_quota!
          order.mark_quota_sold!
          order.update!(cancel_reason: nil)
          order.transition_to!(:paid, actor: "admin", admin: admin, note: "Pembayaran terlambat diterima")
        rescue Order::SoldOut
          refund_needed = "Hari penuh, perlu refund"
        end
      elsif order.cancelled?
        refund_needed = "Pesanan sudah dibatalkan, perlu refund"
      end

      order.transition_to!(:confirmed, actor: "system") if order.paid? && Setting.get("auto_confirm_paid_orders")
    end
    raise LateAndFull, refund_needed if refund_needed
    self
  end

  def reject!(admin, reason:, now: Time.current)
    transaction do
      payment.lock!
      update!(status: "rejected", reviewer: admin, reviewed_at: now, rejection_reason: reason.to_s.strip)
      payment.update!(status: "pending")
      Notification.enqueue(payment.order, :proof_rejected, ref: id)
    end
    self
  end

  private
    # Active Storage sets content_type from the file's bytes (Marcel), so a renamed .exe is caught.
    def file_is_a_receipt
      return errors.add(:file, "belum dipilih.") unless file.attached?
      errors.add(:file, "harus berupa JPG, PNG, WebP atau PDF.") unless TYPES.include?(file.blob.content_type)
      errors.add(:file, "maksimal 5 MB.") if file.blob.byte_size > MAX_SIZE
    end
end
