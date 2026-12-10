require "test_helper"

class ShopTest < ActiveSupport::TestCase
  setup { @shop = Shop.new(now: Time.current) }

  test "menu hides other batches and draft products" do
    assert_equal [ batch_products(:choc_chip_box) ], @shop.menu_items.to_a
    assert_equal [ batch_products(:matcha_box) ], @shop.menu_items(seasonal: true).to_a
    assert_equal 120_000, @shop.menu_items.first.price
  end

  test "item is sold out when its day is full" do
    item = batch_products(:choc_chip_box)
    assert_not item.sold_out?
    fulfillment_dates(:saturday).update!(reserved_units: 140)
    assert item.sold_out?
  end

  test "item is sold out when paused or its quota is used" do
    item = batch_products(:choc_chip_box)
    item.update!(quota_qty: 2, sold_qty: 2)
    assert item.sold_out?
    item.update!(quota_qty: nil, sold_qty: 0, is_available: false)
    assert item.sold_out?
  end

  test "upcoming seasonal lists items of scheduled batches with opens_at" do
    upcoming = @shop.upcoming_seasonal.to_a
    assert_equal [ batch_products(:gingerbread_box) ], upcoming
    assert_equal preorder_batches(:xmas_batch).opens_at, upcoming.first.batch.opens_at
  end

  test "all seasonal includes archived flavours but not drafts" do
    assert_equal %w[Gingerbread Matcha\ White\ Choc Pumpkin\ Spice], @shop.all_seasonal.map(&:name).sort
  end
end
