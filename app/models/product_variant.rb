class ProductVariant < ApplicationRecord
  belongs_to :product
  has_many :batch_products
end
