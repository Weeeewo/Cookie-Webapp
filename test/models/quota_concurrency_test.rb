require "test_helper"

# Real parallel connections, so no wrapping test transaction; teardown removes what it committed.
class QuotaConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    OrderItem.delete_all
    Order.delete_all
    FulfillmentDate.update_all(reserved_units: 0)
    BatchProduct.update_all(reserved_qty: 0)
  end

  test "parallel orders never oversell a day or share an order number" do
    date, product = fulfillment_dates(:saturday), batch_products(:choc_chip_box) # 144 units: room for 3 orders of 48
    customers(:sarah)
    results = Array.new(5) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          Order.transaction { create_order(boxes: 4, date: date, batch_product: product).tap(&:reserve_quota!).order_number }
        rescue Order::SoldOut
          :sold_out
        end
      end
    end.map(&:value)

    assert_equal 2, results.count(:sold_out)
    assert_equal 4, results.uniq.size
    assert_equal 144, date.reload.reserved_units
  end
end
