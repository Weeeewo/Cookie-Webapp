require "test_helper"

class ShopPagesTest < ActionDispatch::IntegrationTest
  test "menu shows products with prices" do
    get menu_path
    assert_response :success
    assert_match "Chocolate Chip", response.body
    assert_match "Rp 120.000", response.body
    assert_no_match "Resep Rahasia", response.body
  end

  test "home shows the next opening date when no batch is open" do
    preorder_batches(:open_batch).update!(status: "closed")
    get root_path
    assert_response :success
    assert_match I18n.l(preorder_batches(:xmas_batch).opens_at, format: :short), response.body
  end

  test "seasonal page shows current, upcoming and all flavours" do
    get seasonal_path
    assert_response :success
    assert_match "Matcha White Choc", response.body
    assert_match "Dibuka", response.body
    assert_match "Pumpkin Spice", response.body
  end

  test "adding to cart shows the item and total on the order page" do
    post cart_items_path, params: { batch_product_id: batch_products(:choc_chip_box).id }
    post cart_items_path, params: { batch_product_id: batch_products(:choc_chip_box).id }
    get cart_path
    assert_response :success
    assert_match "Chocolate Chip", response.body
    assert_match "Rp 240.000", response.body
  end

  test "changing and removing a cart line" do
    post cart_items_path, params: { batch_product_id: batch_products(:choc_chip_box).id }
    line = CartItem.last
    patch cart_item_path(line), params: { quantity: 3 }
    assert_equal 3, line.reload.quantity
    delete cart_item_path(line)
    assert_not CartItem.exists?(line.id)
  end

  test "cannot change another visitor's cart line" do
    other = Cart.for_token(nil)
    other.add(batch_products(:choc_chip_box))
    patch cart_item_path(other.cart_items.first), params: { quantity: 5 }
    assert_response :not_found
    assert_equal 1, other.cart_items.first.reload.quantity
  end
end
