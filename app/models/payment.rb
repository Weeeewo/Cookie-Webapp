class Payment < ApplicationRecord
  include MethodColumn
  enum :status, %w[pending awaiting_verification succeeded failed expired cancelled].index_with(&:itself)
  belongs_to :order
  belongs_to :verifier, class_name: "AdminUser", foreign_key: :verified_by, optional: true
  has_many :payment_proofs, -> { order(:created_at) }

  # Returns the proof; it is unsaved (with errors) when the file is bad or uploads are closed.
  def submit_proof!(file:, sender_bank: nil, sender_account_name: nil, transfer_amount: nil, now: Time.current)
    proof = PaymentProof.new(payment: self, file: file.presence, sender_bank: sender_bank.presence,
                             sender_account_name: sender_account_name.presence, transfer_amount: transfer_amount.presence)
    transaction do
      lock!
      if (problem = proof_upload_problem(now))
        proof.errors.add(:base, problem)
      elsif proof.save
        update!(status: "awaiting_verification")
        Notification.enqueue(order, :proof_uploaded_owner, ref: proof.id)
      end
    end
    proof
  end

  def latest_proof = payment_proofs.last

  private
    def proof_upload_problem(now)
      return "Bukti transfer sudah dikirim dan sedang dicek." if awaiting_verification?
      return "Pembayaran untuk pesanan ini sudah ditutup." unless pending? && order.pending_payment?
      "Batas waktu pembayaran sudah lewat. Hubungi kami via WhatsApp." if order.payment_due_at && now >= order.payment_due_at
    end
end
