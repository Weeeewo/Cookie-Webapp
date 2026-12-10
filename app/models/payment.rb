class Payment < ApplicationRecord
  include MethodColumn
  enum :status, %w[pending awaiting_verification succeeded failed expired cancelled].index_with(&:itself)
  belongs_to :order
  belongs_to :verifier, class_name: "AdminUser", foreign_key: :verified_by, optional: true
  has_many :payment_proofs, -> { order(:created_at) }
end
