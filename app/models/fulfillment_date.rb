class FulfillmentDate < ApplicationRecord
  belongs_to :batch, class_name: "PreorderBatch", inverse_of: :fulfillment_dates
  has_many :orders, dependent: :restrict_with_error

  validates :fulfill_date, presence: true, uniqueness: { scope: :batch_id, message: "sudah ada di batch ini." }
  validates :capacity_units, numericality: { only_integer: true, greater_than: 0 }
  validate do
    taken = reserved_units.to_i + sold_units.to_i
    if capacity_units && capacity_units < taken
      errors.add(:capacity_units, "Sudah terjual/ditahan #{taken}, kapasitas tidak boleh kurang.")
    end
  end

  def self.orderable_for(batch, units:, now: Time.current)
    where(batch: batch, is_active: true)
      .where("COALESCE(order_cutoff_at, ?) > ?", batch.closes_at, now)
      .where("capacity_units - reserved_units - sold_units >= ?", units)
      .order(:fulfill_date)
  end

  def remaining_units = capacity_units - reserved_units - sold_units
end
