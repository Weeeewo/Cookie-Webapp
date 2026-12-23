require "test_helper"

class OrderQuotaTest < ActiveSupport::TestCase
  setup { @date = fulfillment_dates(:saturday) } # capacity 144, Box of 12 = 12 units

  test "reserves units and lowers remaining" do
    create_order(boxes: 10).reserve_quota!
    assert_equal 24, @date.reload.remaining_units
  end

  test "raises SoldOut and leaves nothing behind when the day is full" do
    create_order(boxes: 10).reserve_quota!
    error = assert_raises(Order::SoldOut) do
      Order.transaction { create_order(boxes: 3).reserve_quota! }
    end
    assert_equal "DATE_SOLD_OUT", error.message
    assert_equal 24, @date.reload.remaining_units
  end

  test "a sold-out item also gives the day's units back" do
    item = batch_products(:choc_chip_box)
    item.update!(quota_qty: 2)
    order = create_order(boxes: 3)
    Order.transaction do
      error = assert_raises(Order::SoldOut) { order.reserve_quota! }
      assert_equal "ITEM_SOLD_OUT:#{item.id}", error.message
    end
    assert_equal [ 144, 0 ], [ @date.reload.remaining_units, item.reload.reserved_qty ]
    assert order.reload.quota_none?
  end

  test "mark_quota_sold! is idempotent" do
    order = create_order(boxes: 2)
    order.reserve_quota!
    2.times { order.mark_quota_sold! }
    @date.reload
    assert_equal [ 0, 24 ], [ @date.reserved_units, @date.sold_units ]
    assert order.reload.quota_sold?
  end

  test "release_quota! returns sold units once" do
    order = create_order(boxes: 2)
    order.reserve_quota!
    order.mark_quota_sold!
    2.times { order.release_quota! }
    assert_equal 144, @date.reload.remaining_units
  end

  test "units and amount_owed" do
    order = create_order(boxes: 2)
    assert_equal 24, order.units
    assert_equal 240_000, order.amount_owed
  end

  test "orderable_for skips full and past-cutoff dates" do
    batch = preorder_batches(:open_batch)
    assert_equal [ @date ], FulfillmentDate.orderable_for(batch, units: 144).to_a
    assert_empty FulfillmentDate.orderable_for(batch, units: 145)
    @date.update!(order_cutoff_at: 1.minute.ago)
    assert_empty FulfillmentDate.orderable_for(batch, units: 12)
  end

  test "current_open and upcoming batches" do
    later = PreorderBatch.create!(name: "Paskah", slug: "paskah", status: "scheduled", opens_at: 20.days.from_now, closes_at: 22.days.from_now)
    assert_equal preorder_batches(:open_batch), PreorderBatch.current_open
    assert_equal [ preorder_batches(:xmas_batch), later ], PreorderBatch.upcoming.to_a
  end
end
