require "test_helper"

class AdminOrdersTest < ActionDispatch::IntegrationTest
  setup { @owner = admin_users(:owner) }

  test "staff sees the dashboard with the total owed and receipts to check" do
    order = placed_order
    order.current_payment.submit_proof!(file: upload("receipt.jpg"))
    sign_in_as(admin_users(:staff))
    get admin_root_path
    assert_response :success
    assert_match "Rp 240.000", response.body
    assert_match "Bukti transfer perlu dicek: 1", response.body
  end

  test "orders list filters receipts to verify and searches by name" do
    waiting = placed_order
    waiting.current_payment.submit_proof!(file: upload("receipt.jpg"))
    other = placed_order(customer_name: "Budi")
    sign_in_as(admin_users(:staff))
    get admin_orders_path(filter: "to_verify")
    assert_match waiting.order_number, response.body
    assert_no_match other.order_number, response.body
    get admin_orders_path(q: "budi")
    assert_match other.order_number, response.body
    assert_no_match waiting.order_number, response.body
    get admin_orders_path(q: "bud_")
    assert_no_match other.order_number, response.body
  end

  test "approving a receipt from the order page confirms the order" do
    order = placed_order
    proof = order.current_payment.submit_proof!(file: upload("receipt.jpg"))
    sign_in_as(admin_users(:staff))
    get admin_order_path(order)
    assert_match file_admin_payment_proof_path(proof), response.body
    post approve_admin_payment_proof_path(proof)
    assert_redirected_to admin_order_path(order)
    follow_redirect!
    assert_match "Dikonfirmasi", response.body
  end

  test "rejecting a receipt needs a reason" do
    order = placed_order
    proof = order.current_payment.submit_proof!(file: upload("receipt.jpg"))
    sign_in_as(admin_users(:staff))
    post reject_admin_payment_proof_path(proof), params: { reason: "Nominal kurang" }
    assert proof.reload.rejected?
  end

  test "the receipt file is only served to admins" do
    proof = placed_order.current_payment.submit_proof!(file: upload("receipt.jpg"))
    get file_admin_payment_proof_path(proof)
    assert_redirected_to admin_login_path
    sign_in_as(admin_users(:staff))
    get file_admin_payment_proof_path(proof)
    assert_response :success
    assert_equal "image/jpeg", response.media_type
  end

  test "status buttons move an order forward and cancel needs the reason later on" do
    order = paid_order
    sign_in_as(admin_users(:staff))
    post admin_order_transitions_path(order), params: { to: "in_production" }
    assert order.reload.in_production?
    post admin_order_transitions_path(order), params: { to: "cancelled", reason: "" }
    assert order.reload.in_production?
    assert_match "Alasan", flash[:alert]
  end

  test "packing bulk ready moves 2 orders and reports 1 skipped" do
    orders = Array.new(3) { paid_order }
    orders.first(2).each { _1.transition_to!(:in_production, actor: "admin", admin: @owner) }
    sign_in_as(admin_users(:staff))
    patch admin_packing_list_path, params: { date: fulfillment_dates(:saturday).fulfill_date, order_ids: orders.map(&:id), to: "ready" }
    assert_equal %w[ready ready confirmed], orders.map { _1.reload.status }
    assert_match "2 pesanan", flash[:notice]
    assert_match orders.last.order_number, flash[:notice]
  end

  test "packing list shows orders for the day with amount owed" do
    order = paid_order
    sign_in_as(admin_users(:staff))
    get admin_packing_list_path(date: fulfillment_dates(:saturday).fulfill_date)
    assert_response :success
    assert_match order.order_number, response.body
    assert_match "2 x Chocolate Chip", response.body
  end

  test "production list shows what to bake for the date" do
    paid_order(boxes: 12)
    sign_in_as(admin_users(:staff))
    get admin_production_list_path(batch_id: preorder_batches(:open_batch).id)
    assert_response :success
    assert_select "td[data-qty-to-bake]", text: "12"
  end

  test "recording a refund is owner only" do
    order = paid_order
    order.cancel!(reason: "Batch dibatalkan", actor: "admin", admin: @owner)
    params = { refund: { amount: 240_000, method: "bank_transfer", reason: "Batch dibatalkan", reference: "TRX1" } }
    sign_in_as(admin_users(:staff))
    post admin_order_refunds_path(order), params: params
    assert_response :forbidden
    delete admin_logout_path
    sign_in_as(@owner)
    post admin_order_refunds_path(order), params: params
    assert order.reload.refunded?
  end
end
