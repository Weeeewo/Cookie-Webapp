require "test_helper"

class OrderTrackingTest < ActionDispatch::IntegrationTest
  setup do
    Setting.set("bank_accounts", [ { "bank" => "BCA", "account_number" => "8830123456", "account_name" => "J's Sweets" } ], admin: nil)
    Setting.set("store_whatsapp", "+6281111111111", admin: nil)
    @order = placed_order
  end

  test "shows order, amount, bank account and deadline but no customer contact" do
    get order_path(@order.public_token)
    assert_response :success
    assert_match @order.order_number, response.body
    assert_match "Rp 240.000", response.body
    assert_match "8830123456", response.body
    assert_match I18n.l(@order.payment_due_at, format: :short), response.body
    assert_match "Menunggu pembayaran", response.body
    assert_no_match "81234567890", response.body
    assert_no_match "sarah@example.com", response.body
  end

  test "unknown token gives a 404 with the shop's WhatsApp link" do
    get order_path("nope")
    assert_response :not_found
    assert_match "wa.me/6281111111111", response.body
  end

  test "uploading a receipt shows it is awaiting verification" do
    post order_payment_proof_path(@order.public_token), params: { payment_proof: { file: upload("receipt.jpg"), sender_bank: "BCA", sender_account_name: "Sarah", transfer_amount: "240000" } }
    assert_redirected_to order_path(@order.public_token)
    follow_redirect!
    assert_match "Menunggu verifikasi", response.body
  end

  test "a rejected file re-renders the page with the error" do
    post order_payment_proof_path(@order.public_token), params: { payment_proof: { file: upload("fake.jpg") } }
    assert_response :unprocessable_entity
    assert_match "JPG, PNG, WebP atau PDF", response.body
  end
end
