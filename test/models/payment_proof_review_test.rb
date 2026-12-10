require "test_helper"

class PaymentProofReviewTest < ActiveSupport::TestCase
  setup do
    @owner = admin_users(:owner)
    @date = fulfillment_dates(:saturday)
    @order = placed_order
    @payment = @order.current_payment
    @proof = @payment.submit_proof!(file: upload("receipt.jpg"))
  end

  # The race: the order expired while its receipt was being uploaded.
  def expire_order!
    @payment.update_columns(status: "pending")
    Housekeeping.run(now: @order.payment_due_at + 1.minute)
    assert @order.reload.cancelled?
  end

  test "approve marks paid then confirmed and sells units" do
    @proof.approve!(@owner)
    @order.reload
    assert @order.confirmed?
    assert_equal 240_000, @order.amount_paid
    assert @payment.reload.succeeded?
    assert_equal @owner, @payment.verifier
    assert @proof.reload.approved?
    assert_equal [ 0, 24 ], [ @date.reload.reserved_units, @date.sold_units ]
    assert_equal %w[pending_payment paid confirmed], @order.status_history.map(&:to_status)
  end

  test "approve stays paid when auto-confirm is off" do
    Setting.set("auto_confirm_paid_orders", false, admin: nil)
    @proof.approve!(@owner)
    assert @order.reload.paid?
  end

  test "approve after timeout reinstates when room" do
    expire_order!
    @proof.approve!(@owner)
    @order.reload
    assert @order.confirmed?
    assert_nil @order.cancel_reason
    assert_equal 24, @date.reload.sold_units
    assert_includes @order.status_history.map(&:note), "Pembayaran terlambat diterima"
  end

  test "approve after timeout and day full raises LateAndFull and keeps payment" do
    expire_order!
    @date.update!(reserved_units: 144)
    error = assert_raises(PaymentProof::LateAndFull) { @proof.approve!(@owner) }
    assert_equal "Hari penuh, perlu refund", error.message
    @order.reload
    assert @order.cancelled?
    assert_equal 240_000, @order.amount_paid
    assert @payment.reload.succeeded?
    assert @proof.reload.approved?
  end

  test "reject puts payment back to pending" do
    @proof.reject!(@owner, reason: "Nominal tidak sesuai")
    assert @proof.reload.rejected?
    assert_equal "Nominal tidak sesuai", @proof.rejection_reason
    assert @payment.reload.pending?
    assert @order.reload.pending_payment?
  end
end
