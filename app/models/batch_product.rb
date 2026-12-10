class BatchProduct < ApplicationRecord
  belongs_to :batch, class_name: "PreorderBatch", inverse_of: :batch_products
  belongs_to :product_variant
  has_one :product, through: :product_variant
  has_many :order_items, dependent: :restrict_with_error

  validates :product_variant_id, uniqueness: { scope: :batch_id, message: "sudah ada di batch ini." }
  validates :price_override, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :quota_qty, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate do
    if quota_qty && quota_qty < reserved_qty.to_i + sold_qty.to_i
      errors.add(:quota_qty, "tidak boleh kurang dari yang sudah dipesan (#{reserved_qty.to_i + sold_qty.to_i}).")
    end
  end

  delegate :units_per_item, to: :product_variant

  def price = price_override || product_variant.price
  def name = product_variant.product.name
  def quota_left = quota_qty && quota_qty - reserved_qty - sold_qty

  def sold_out?(now: Time.current)
    !is_available || (quota_left && quota_left <= 0) ||
      !FulfillmentDate.orderable_for(batch, units: units_per_item, now: now).exists?
  end
end
