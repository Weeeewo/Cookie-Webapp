require "test_helper"

class CheckoutFlowTest < ActionDispatch::IntegrationTest
  setup { post cart_items_path, params: { batch_product_id: batch_products(:choc_chip_box).id } }

  test "checkout form lists orderable dates" do
    get new_checkout_path
    assert_response :success
    assert_match I18n.l(fulfillment_dates(:saturday).fulfill_date, format: :long), response.body
  end

  test "placing an order redirects to its tracking page" do
    post checkout_path, params: { checkout: { name: "Sarah", phone: "081234567890", fulfillment_date_id: fulfillment_dates(:saturday).id } }
    order = Order.last
    assert_redirected_to order_path(order.public_token)
    follow_redirect!
    assert_match order.order_number, response.body
  end

  test "an invalid form re-renders with the error" do
    post checkout_path, params: { checkout: { name: "Sarah", phone: "", email: "", fulfillment_date_id: fulfillment_dates(:saturday).id } }
    assert_response :unprocessable_entity
    assert_match "Isi nomor WhatsApp atau email.", response.body
  end
end
