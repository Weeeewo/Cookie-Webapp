class Refund < ApplicationRecord
  include MethodColumn
  enum :status, %w[pending completed failed].index_with(&:itself)
  belongs_to :order
  belongs_to :payment, optional: true
  belongs_to :processor, class_name: "AdminUser", foreign_key: :processed_by, optional: true
end
