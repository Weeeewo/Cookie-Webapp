class PaymentProof < ApplicationRecord
  TYPES = %w[image/jpeg image/png image/webp application/pdf].freeze
  MAX_SIZE = 5.megabytes

  enum :status, %w[pending_review approved rejected].index_with(&:itself)
  belongs_to :payment
  belongs_to :reviewer, class_name: "AdminUser", foreign_key: :reviewed_by, optional: true
  has_one_attached :file

  validates :sender_bank, length: { maximum: 60 }
  validates :sender_account_name, length: { maximum: 120 }
  validates :transfer_amount, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :file_is_a_receipt

  private
    # Active Storage sets content_type from the file's bytes (Marcel), so a renamed .exe is caught.
    def file_is_a_receipt
      return errors.add(:file, "belum dipilih.") unless file.attached?
      errors.add(:file, "harus berupa JPG, PNG, WebP atau PDF.") unless TYPES.include?(file.blob.content_type)
      errors.add(:file, "maksimal 5 MB.") if file.blob.byte_size > MAX_SIZE
    end
end
