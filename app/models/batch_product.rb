class BatchProduct < ApplicationRecord
  belongs_to :batch, class_name: "PreorderBatch", inverse_of: :batch_products
  belongs_to :product_variant
  has_one :product, through: :product_variant
end
