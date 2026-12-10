require "test_helper"

class RefundTest < ActiveSupport::TestCase
  setup do
    @owner = admin_users(:owner)
    @order = paid_order
    @order.cancel!(reason: "Batch dibatalkan", actor: "admin", admin: @owner)
  end

  def refund(amount) = Refund.record!(order: @order, amount: amount, method: "bank_transfer", reason: "Batch dibatalkan", reference: "TRX-1", admin: @owner)

  test "full refund moves cancelled order to refunded" do
    refund(240_000)
    assert @order.reload.refunded?
    assert_equal 240_000, @order.amount_refunded
    assert_equal "completed", @order.refunds.sole.status
  end

  test "refund over amount paid is refused" do
    assert_raises(Refund::TooLarge) { refund(240_001) }
    assert_empty @order.refunds.reload
  end

  test "partial refund keeps status" do
    refund(100_000)
    assert @order.reload.cancelled?
    assert_equal 100_000, @order.amount_refunded
  end
end
