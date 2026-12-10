require "test_helper"

class PreorderBatchTest < ActiveSupport::TestCase
  setup do
    @owner = admin_users(:owner)
    @open = preorder_batches(:open_batch)
    Setting.set("pickup_location", "Jl. Kenanga 5", admin: nil)
  end

  def draft_batch
    PreorderBatch.create!(name: "Imlek", status: "draft", opens_at: 20.days.from_now, closes_at: 22.days.from_now)
  end

  test "slug is made from the name" do
    assert_equal "imlek", draft_batch.slug
    assert_equal "imlek-2", draft_batch.slug
  end

  test "publish without a date raises NotReady" do
    batch = draft_batch
    batch.batch_products.create!(product_variant: product_variants(:choc_chip_box))
    error = assert_raises(PreorderBatch::NotReady) { batch.publish! }
    assert_match "tanggal", error.message
  end

  test "publish needs a pickup location" do
    Setting.set("pickup_location", "", admin: nil)
    batch = draft_batch
    batch.fulfillment_dates.create!(fulfill_date: 25.days.from_now, capacity_units: 96)
    batch.batch_products.create!(product_variant: product_variants(:choc_chip_box))
    assert_raises(PreorderBatch::NotReady) { batch.publish! }
  end

  test "publish schedules a ready batch" do
    batch = draft_batch
    batch.fulfillment_dates.create!(fulfill_date: 25.days.from_now, capacity_units: 96)
    batch.batch_products.create!(product_variant: product_variants(:choc_chip_box))
    batch.publish!
    assert batch.reload.scheduled?
  end

  test "opening while another batch is open is refused" do
    assert_raises(PreorderBatch::NotReady) { preorder_batches(:xmas_batch).open_now! }
    @open.close!
    preorder_batches(:xmas_batch).open_now!
    assert preorder_batches(:xmas_batch).reload.open?
  end

  test "start production moves only confirmed orders" do
    confirmed = paid_order
    pending = placed_order
    @open.close!
    @open.start_production!(@owner)
    assert @open.reload.in_production?
    assert confirmed.reload.in_production?
    assert pending.reload.pending_payment?
  end

  test "archive is refused while an order is ready" do
    order = paid_order
    @open.close!
    @open.start_production!(@owner)
    order.reload.transition_to!(:ready, actor: "admin", admin: @owner)
    @open.start_fulfilling!
    assert_raises(PreorderBatch::NotReady) { @open.archive! }
    order.transition_to!(:completed, actor: "admin", admin: @owner)
    @open.archive!
    assert @open.reload.archived?
  end

  test "cancelling the batch cancels its orders" do
    order = paid_order
    @open.cancel_batch!(@owner)
    assert @open.reload.cancelled?
    assert order.reload.cancelled?
    assert_equal "Batch dibatalkan", order.cancel_reason
    assert_equal 240_000, order.amount_paid
  end

  test "capacity can't go below what is sold" do
    paid_order(boxes: 10)
    date = fulfillment_dates(:saturday).reload
    assert_not date.update(capacity_units: 100)
    assert_match "120", date.errors[:capacity_units].join
  end
end
