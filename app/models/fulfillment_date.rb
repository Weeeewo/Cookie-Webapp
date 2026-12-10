class FulfillmentDate < ApplicationRecord
  belongs_to :batch, class_name: "PreorderBatch", inverse_of: :fulfillment_dates
  has_many :orders

  def self.orderable_for(batch, units:, now: Time.current)
    where(batch: batch, is_active: true)
      .where("COALESCE(order_cutoff_at, ?) > ?", batch.closes_at, now)
      .where("capacity_units - reserved_units - sold_units >= ?", units)
      .order(:fulfill_date)
  end

  def remaining_units = capacity_units - reserved_units - sold_units
end
