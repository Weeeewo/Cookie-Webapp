class Cart < ApplicationRecord
  enum :status, %w[active converted abandoned].index_with(&:itself)
  belongs_to :customer, optional: true
  belongs_to :batch, class_name: "PreorderBatch", optional: true
  belongs_to :converted_order, class_name: "Order", optional: true
  has_many :cart_items, dependent: :destroy
end
