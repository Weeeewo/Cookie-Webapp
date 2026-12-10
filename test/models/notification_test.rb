require "test_helper"

class NotificationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @order = placed_order }

  test "enqueueing the same event twice creates one row" do
    @order.update!(customer_email: "sarah@example.com")
    assert_difference("Notification.count", 1) do
      2.times { Notification.enqueue(@order, :order_placed) }
    end
    assert_equal "#{@order.id}:order_placed:email", Notification.sole.dedupe_key
  end

  test "an order without email is skipped" do
    Notification.enqueue(@order, :order_placed)
    assert_equal "skipped", Notification.sole.status
    assert_no_enqueued_jobs
  end

  test "a queued email is sent by the job and marked sent" do
    @order.update!(customer_email: "sarah@example.com")
    perform_enqueued_jobs { Notification.enqueue(@order, :order_placed) }
    notification = Notification.sole
    assert_equal "sent", notification.status
    assert_not_nil notification.sent_at
    assert_equal [ "sarah@example.com" ], ActionMailer::Base.deliveries.last.to
  end

  test "owner notifications go to the active owner" do
    perform_enqueued_jobs { Notification.enqueue(@order, :proof_uploaded_owner, ref: "p1") }
    assert_equal "owner@jsweets.test", Notification.sole.recipient
    assert_equal [ "owner@jsweets.test" ], ActionMailer::Base.deliveries.last.to
  end

  test "each rejected receipt gets its own email" do
    @order.update!(customer_email: "sarah@example.com")
    assert_difference("Notification.count", 2) do
      Notification.enqueue(@order, :proof_rejected, ref: "a")
      Notification.enqueue(@order, :proof_rejected, ref: "b")
    end
  end

  test "an expired order gets a cancellation email" do
    @order.update!(customer_email: "sarah@example.com", payment_due_at: 1.minute.ago)
    Housekeeping.run
    assert_equal [ "order_cancelled" ], Notification.where(order: @order).pluck(:template_key)
  end
end
