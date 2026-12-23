require "test_helper"

class HousekeepingTest < ActiveSupport::TestCase
  setup { @date = fulfillment_dates(:saturday) }

  def unpaid_order(payment_status: "pending")
    order = create_order(boxes: 2, payment_due_at: 1.minute.ago)
    order.reserve_quota!
    order.payments.create!(provider: "manual", method: "bank_transfer", amount: order.total_amount, status: payment_status)
    order
  end

  test "expires unpaid orders past payment_due_at" do
    order = unpaid_order
    result = Housekeeping.run
    assert_equal 1, result[:expired]
    order.reload
    assert order.cancelled?
    assert_equal "payment_timeout", order.cancel_reason
    assert order.payments.sole.expired?
    assert_equal [ "pending_payment", "cancelled", "system" ], order.status_history.map { [ _1.from_status, _1.to_status, _1.actor_type ] }.last
    assert_equal 144, @date.reload.remaining_units
  end

  test "keeps orders with a receipt awaiting verification" do
    order = unpaid_order(payment_status: "awaiting_verification")
    assert_equal 0, Housekeeping.run[:expired]
    assert order.reload.pending_payment?
  end

  test "opens scheduled and closes ended batches" do
    preorder_batches(:open_batch).update!(closes_at: 1.minute.ago, opens_at: 2.days.ago)
    due = PreorderBatch.create!(name: "Kilat", slug: "kilat", status: "scheduled", opens_at: 1.hour.ago, closes_at: 2.days.from_now)
    result = Housekeeping.run
    assert_equal({ expired: 0, opened: 1, closed: 1 }, result)
    assert preorder_batches(:open_batch).reload.closed?
    assert due.reload.open?
  end
end
