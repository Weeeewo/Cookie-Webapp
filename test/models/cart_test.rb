require "test_helper"

class CartTest < ActiveSupport::TestCase
  setup do
    @cart = Cart.for_token(nil)
    @item = batch_products(:choc_chip_box)
  end

  test "for_token creates a cart for the open batch and finds it again" do
    assert @cart.persisted?
    assert_equal preorder_batches(:open_batch), @cart.batch
    assert_equal @cart, Cart.for_token(@cart.session_token)
  end

  test "adding twice increases quantity" do
    2.times { @cart.add(@item) }
    assert_equal [ 2 ], @cart.lines.map { _1[:quantity] }
    assert_equal 24, @cart.units
  end

  test "quantity 0 removes the line" do
    @cart.add(@item)
    @cart.set_quantity(@cart.cart_items.first, 0)
    assert_empty @cart.reload.lines
  end

  test "lines use the current price" do
    @cart.add(@item, 2)
    @item.update!(price_override: 100_000)
    assert_equal [ 100_000 ], @cart.reload.lines.map { _1[:unit_price] }
    assert_equal 200_000, @cart.total
  end

  test "problems lists a paused item and a closed batch" do
    @cart.add(@item)
    assert_empty @cart.problems
    @item.update!(is_available: false)
    assert_includes @cart.reload.problems, "Chocolate Chip sedang tidak tersedia."
    preorder_batches(:open_batch).update!(status: "closed")
    assert_includes @cart.reload.problems, "Pemesanan untuk batch ini sudah ditutup."
  end

  test "a cart from an earlier batch moves to the new batch when an item is added" do
    @cart.add(@item)
    preorder_batches(:open_batch).update!(status: "closed")
    xmas = preorder_batches(:xmas_batch)
    xmas.update!(status: "open", opens_at: 1.minute.ago)
    xmas.fulfillment_dates.create!(fulfill_date: 20.days.from_now, capacity_units: 144)
    @cart.add(batch_products(:gingerbread_box))
    @cart.reload
    assert_equal xmas, @cart.batch
    assert_equal [ "Gingerbread" ], @cart.lines.map { _1[:item].batch_product.name }
    assert_empty @cart.problems
  end
end
