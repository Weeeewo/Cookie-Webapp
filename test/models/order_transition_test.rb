require "test_helper"

class OrderTransitionTest < ActiveSupport::TestCase
  setup do
    @order = placed_order
    @date = fulfillment_dates(:saturday)
  end

  test "completed to paid is refused" do
    @order.update_columns(status: "completed")
    error = assert_raises(Order::InvalidTransition) { @order.transition_to!(:paid, actor: "admin") }
    assert_equal "tidak bisa dari completed ke paid", error.message
  end

  test "cancel releases units" do
    @order.cancel!(reason: nil, actor: "customer")
    assert @order.reload.cancelled?
    assert @order.quota_released?
    assert_not_nil @order.cancelled_at
    assert_equal 144, @date.reload.remaining_units
  end

  test "history row per change with timestamps" do
    @order.transition_to!(:paid, actor: "admin", admin: admin_users(:owner))
    @order.transition_to!(:confirmed, actor: "system")
    assert_equal [ [ nil, "pending_payment" ], [ "pending_payment", "paid" ], [ "paid", "confirmed" ] ],
                 @order.status_history.reload.map { [ _1.from_status, _1.to_status ] }
    assert_not_nil @order.paid_at
    assert_not_nil @order.confirmed_at
  end

  test "an admin change is audited" do
    assert_difference("AuditLog.count", 1) { @order.transition_to!(:paid, actor: "admin", admin: admin_users(:owner)) }
    assert_equal({ "status" => "paid" }, AuditLog.last.after)
  end

  test "cancelling during production needs a reason" do
    @order.update_columns(status: "in_production")
    assert_raises(Order::InvalidTransition) { @order.cancel!(reason: "", actor: "admin", admin: admin_users(:owner)) }
    @order.cancel!(reason: "Oven rusak", actor: "admin", admin: admin_users(:owner))
    assert_equal "Oven rusak", @order.reload.cancel_reason
  end
end
