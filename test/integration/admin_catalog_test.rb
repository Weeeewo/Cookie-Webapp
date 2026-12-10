require "test_helper"

class AdminCatalogTest < ActionDispatch::IntegrationTest
  setup { sign_in_as(admin_users(:owner)) }

  test "creating a product creates its Standard variant" do
    post admin_products_path, params: { product: { name: "Red Velvet", price: 130000, status: "active", allergens: [ "susu", "telur" ] } }
    product = Product.find_by!(name: "Red Velvet")
    assert_equal "red-velvet", product.slug
    assert_equal %w[susu telur], product.allergens
    assert_equal [ [ "Standard", 130000 ] ], product.product_variants.map { [ _1.name, _1.price ] }
  end

  test "saving the product price updates its Standard variant" do
    product = products(:choc_chip)
    patch admin_product_path(product), params: { product: { price: 125000 } }
    assert_redirected_to admin_products_path
    assert_equal 125000, product_variants(:choc_chip_box).reload.price
  end

  test "deleting a product with orders archives it instead" do
    paid_order
    delete admin_product_path(products(:choc_chip))
    assert products(:choc_chip).reload.archived?
  end

  test "deleting an unused product removes it" do
    product = Product.create!(name: "Coba", price: 1000)
    delete admin_product_path(product)
    assert_not Product.exists?(product.id)
  end

  test "staff can't edit the menu" do
    delete admin_logout_path
    sign_in_as(admin_users(:staff))
    get admin_products_path
    assert_response :forbidden
  end

  test "lowering capacity below sold shows a message" do
    paid_order(boxes: 10)
    date = fulfillment_dates(:saturday)
    patch admin_batch_fulfillment_date_path(date.batch, date), params: { fulfillment_date: { capacity_units: 100 } }
    assert_match "kapasitas tidak boleh kurang", flash[:alert]
    assert_equal 144, date.reload.capacity_units
  end

  test "a capacity edit racing a new order gets a message, not an error" do
    stale = FulfillmentDate.find(fulfillment_dates(:saturday).id)
    paid_order(boxes: 10)
    stale.capacity_units = 100
    assert_equal false, Admin::FulfillmentDatesController.new.send(:save_checked, stale)
    assert_match "kurang dari", stale.errors[:capacity_units].join
  end

  test "batch lifecycle buttons and pages" do
    get admin_batches_path
    assert_response :success
    get admin_batch_path(preorder_batches(:open_batch))
    assert_response :success
    post lifecycle_admin_batch_path(preorder_batches(:open_batch)), params: { event: "close" }
    assert preorder_batches(:open_batch).reload.closed?
  end

  test "adding a past seasonal flavour to a batch" do
    get admin_seasonal_path
    assert_response :success
    assert_match "Pumpkin Spice", response.body
    post admin_seasonal_path, params: { product_id: products(:pumpkin).id, batch_id: preorder_batches(:xmas_batch).id }
    assert preorder_batches(:xmas_batch).batch_products.joins(:product_variant).exists?(product_variants: { product_id: products(:pumpkin).id })
  end

  test "settings save bank accounts and the payment window" do
    patch admin_settings_path, params: { settings: {
      store_name: "J's Sweets", payment_window_hours: "12", auto_confirm_paid_orders: "0", store_whatsapp: "0812-1111-2222",
      bank_accounts: [ { bank: "BCA", account_number: "123", account_name: "Julie" }, { bank: "", account_number: "", account_name: "" } ]
    } }
    assert_redirected_to admin_settings_path
    assert_equal 12, Setting.get("payment_window_hours")
    assert_equal false, Setting.get("auto_confirm_paid_orders")
    assert_equal "+6281211112222", Setting.get("store_whatsapp")
    assert_equal [ { "bank" => "BCA", "account_number" => "123", "account_name" => "Julie" } ], Setting.get("bank_accounts")
  end
end
