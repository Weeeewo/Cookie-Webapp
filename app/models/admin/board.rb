# Read queries for the admin dashboard and the production and packing lists.
module Admin::Board
  def self.current_batch
    PreorderBatch.current_open ||
      PreorderBatch.live.where(status: %w[closed in_production fulfilling]).order(opens_at: :desc).first
  end

  def self.next_pickup_date
    FulfillmentDate.joins(:batch).merge(PreorderBatch.live).where(fulfill_date: Date.current..)
                   .minimum(:fulfill_date) || Date.current
  end

  # What to bake: quantities per day and item, with unpaid orders counted separately.
  def self.production_rows(batch, date = nil)
    items = OrderItem.joins(order: :fulfillment_date)
                     .where(orders: { batch_id: batch.id, status: %w[pending_payment paid confirmed in_production ready] })
    items = items.where(fulfillment_dates: { fulfill_date: date }) if date
    items.group("fulfillment_dates.fulfill_date", :product_variant_id, :product_name, :variant_name)
         .order("fulfillment_dates.fulfill_date", :product_name)
         .select("fulfillment_dates.fulfill_date", :product_name, :variant_name,
                 "SUM(quantity) FILTER (WHERE orders.status <> 'pending_payment') AS qty_to_bake",
                 "SUM(quantity * units_per_item) FILTER (WHERE orders.status <> 'pending_payment') AS units_to_bake",
                 "SUM(quantity) FILTER (WHERE orders.status = 'pending_payment') AS qty_awaiting_payment").to_a
  end

  def self.packing_orders(date)
    Order.joins(:fulfillment_date).preload(:order_items).order(:order_number)
         .where(status: %w[paid confirmed in_production ready out_for_delivery], fulfillment_dates: { fulfill_date: date }).to_a
  end
end
