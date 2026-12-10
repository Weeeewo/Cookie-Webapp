require "test_helper"

class CheckoutTest < ActiveSupport::TestCase
  setup do
    @date = fulfillment_dates(:saturday)
    @item = batch_products(:choc_chip_box)
    @cart = Cart.for_token(nil)
    @cart.add(@item, 2)
  end

  def checkout(**overrides)
    params = { name: "Sarah Baru", phone: "0812-3456-7890", email: "", fulfillment_date_id: @date.id, customer_note: "Tanpa kacang" }
    Checkout.new(cart: @cart, params: params.merge(overrides))
  end

  test "creates a pending order with server prices and a payment row" do
    order = checkout.place
    assert order, "expected an order"
    assert order.pending_payment?
    assert order.quota_reserved?
    assert_equal 240_000, order.total_amount
    assert_match(/\APO-\d{6}\z/, order.order_number)
    assert_in_delta 24.hours.from_now, order.payment_due_at, 5.seconds
    payment = order.payments.sole
    assert_equal [ "pending", "manual", "bank_transfer", 240_000 ], [ payment.status, payment.provider, payment.method, payment.amount ]
    assert_equal [ nil, "pending_payment" ], order.status_history.map { [ _1.from_status, _1.to_status ] }.first
    assert @cart.reload.converted?
    assert_equal 24, @date.reload.reserved_units
  end

  test "second place on the same cart returns the same order" do
    first = checkout.place
    assert_difference("Order.count", 0) do
      assert_equal first.id, checkout.place.id
    end
  end

  test "uses price changed after adding to cart" do
    @item.update!(price_override: 100_000)
    assert_equal 200_000, checkout.place.total_amount
  end

  test "paused item blocks checkout" do
    @item.update!(is_available: false)
    c = checkout
    assert_equal false, c.place
    assert_match "Chocolate Chip", c.errors.full_messages.join
  end

  test "full day gives friendly error and keeps cart" do
    @date.update!(reserved_units: 140)
    c = checkout
    assert_no_difference("Order.count") { assert_equal false, c.place }
    assert_includes c.errors[:base], "Hari itu baru saja penuh. Pilih hari lain."
    assert @cart.reload.active?
  end

  test "day filled by another order between validation and reservation" do
    c = checkout
    def c.valid?(*) = super.tap { FulfillmentDate.where(id: fulfillment_date_id).update_all(reserved_units: 140) }
    assert_no_difference([ "Order.count", "Customer.count" ]) { assert_equal false, c.place }
    assert_includes c.errors[:base], "Hari itu baru saja penuh. Pilih hari lain."
    assert @cart.reload.active?
  end

  test "batch closed during checkout" do
    preorder_batches(:open_batch).update!(closes_at: 1.minute.ago, opens_at: 2.days.ago)
    c = checkout
    assert_equal false, c.place
    assert_includes c.errors[:base], "Pemesanan untuk batch ini sudah ditutup."
  end

  test "matches an existing customer by phone" do
    assert_no_difference("Customer.count") do
      order = checkout.place
      assert_equal customers(:sarah), order.customer
      assert_equal "Sarah Baru", order.customer_name
    end
  end

  test "creates a customer for a new email" do
    assert_difference("Customer.count", 1) { checkout(phone: "", email: "Baru@Example.com").place }
    assert Customer.exists?(email: "baru@example.com", phone: nil)
  end

  test "requires phone or email" do
    c = checkout(phone: "", email: "")
    assert_equal false, c.place
    assert_includes c.errors[:base], "Isi nomor WhatsApp atau email."
  end

  test "rejects an invalid phone number" do
    c = checkout(phone: "021-555-1234")
    assert_equal false, c.place
    assert c.errors[:phone].any?
  end
end
