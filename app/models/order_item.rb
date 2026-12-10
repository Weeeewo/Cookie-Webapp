class OrderItem < ApplicationRecord
  belongs_to :order
  belongs_to :batch_product
  belongs_to :product
  belongs_to :product_variant
end
