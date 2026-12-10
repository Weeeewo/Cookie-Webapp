class PaymentProof < ApplicationRecord
  enum :status, %w[pending_review approved rejected].index_with(&:itself)
  belongs_to :payment
  belongs_to :reviewer, class_name: "AdminUser", foreign_key: :reviewed_by, optional: true
end
