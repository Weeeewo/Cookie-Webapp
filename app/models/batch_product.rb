class BatchProduct < ApplicationRecord
  belongs_to :batch, class_name: "PreorderBatch", inverse_of: :batch_products
  belongs_to :product_variant
  has_one :product, through: :product_variant

  delegate :units_per_item, to: :product_variant

  def price = price_override || product_variant.price
  def name = product_variant.product.name
  def quota_left = quota_qty && quota_qty - reserved_qty - sold_qty

  def sold_out?(now: Time.current)
    !is_available || (quota_left && quota_left <= 0) ||
      !FulfillmentDate.orderable_for(batch, units: units_per_item, now: now).exists?
  end
end
