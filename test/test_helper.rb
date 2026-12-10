ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Not parallel: tests share fixture rows that the quota functions lock FOR UPDATE.
    fixtures :all

    # A pending web order for `boxes` of the fixture "Box of 12" on `date`.
    def create_order(boxes:, date: fulfillment_dates(:saturday), batch_product: batch_products(:choc_chip_box), **attrs)
      variant = batch_product.product_variant
      price = batch_product.price_override || variant.price
      Order.create!({
        customer: customers(:sarah), batch: date.batch, fulfillment_date: date,
        customer_name: "Sarah", customer_phone: "+6281234567890",
        subtotal_amount: price * boxes, total_amount: price * boxes,
        payment_due_at: 24.hours.from_now,
        order_items_attributes: [ {
          batch_product: batch_product, product: variant.product, product_variant: variant,
          product_name: variant.product.name, variant_name: variant.name,
          unit_price: price, quantity: boxes, units_per_item: variant.units_per_item, line_total: price * boxes
        } ]
      }.merge(attrs))
    end
  end
end
