ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Not parallel: the suite takes seconds, and QuotaConcurrencyTest commits to the shared test database.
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

    # What checkout leaves behind: units reserved, a pending bank-transfer payment, the first history row.
    def placed_order(boxes: 2, **attrs)
      order = create_order(boxes: boxes, **attrs)
      order.reserve_quota!
      order.payments.create!(provider: "manual", method: "bank_transfer", amount: order.total_amount, status: "pending", expires_at: order.payment_due_at)
      order.status_history.create!(to_status: "pending_payment", actor_type: "customer")
      order
    end

    # A paid, confirmed order (receipt approved by the owner).
    def paid_order(**attrs)
      order = placed_order(**attrs)
      order.current_payment.submit_proof!(file: upload("receipt.jpg")).approve!(admin_users(:owner))
      order.reload
    end

    def upload(name, type = "image/jpeg") = Rack::Test::UploadedFile.new(file_fixture(name), type)

    def big_jpeg
      file = Tempfile.new([ "big", ".jpg" ])
      file.binmode
      file.write(file_fixture("receipt.jpg").binread + ("\0" * 6.megabytes))
      file.rewind
      Rack::Test::UploadedFile.new(file.path, "image/jpeg")
    end
  end
end

class ActionDispatch::IntegrationTest
  def sign_in_as(admin, password: "rahasia-123")
    post admin_login_path, params: { email: admin.email, password: password }
  end
end
