require "test_helper"

class OrderMailerTest < ActionMailer::TestCase
  setup do
    Setting.set("bank_accounts", [ { "bank" => "BCA", "account_number" => "8830123456", "account_name" => "J's Sweets" } ], admin: nil)
    Setting.set("pickup_location", "Jl. Kenanga 5, Bandung", admin: nil)
    @order = placed_order
    @order.update!(customer_email: "sarah@example.com")
  end

  def mail_for(template)
    notification = Notification.create!(order: @order, channel: "email", template_key: template, recipient: "sarah@example.com")
    OrderMailer.with(notification: notification).public_send(template)
  end

  test "order_placed has the order number, bank account, deadline and tracking link" do
    mail = mail_for("order_placed")
    assert_equal "Pesanan #{@order.order_number} – J's Sweets", mail.subject
    assert_equal [ "sarah@example.com" ], mail.to
    [ mail.html_part.body.to_s, mail.text_part.body.to_s ].each do |body|
      assert_match "8830123456", body
      assert_match "Rp 240.000", body
      assert_match "http://example.com/orders/#{@order.public_token}", body
      assert_match I18n.l(@order.payment_due_at, format: :short), body
    end
  end

  test "order_ready has the pickup place and date" do
    body = mail_for("order_ready").text_part.body.to_s
    assert_match "Jl. Kenanga 5, Bandung", body
    assert_match I18n.l(@order.fulfillment_date.fulfill_date, format: :long), body
  end

  test "every customer template renders" do
    %w[payment_received proof_rejected order_cancelled order_refunded].each do |template|
      assert_match @order.order_number, mail_for(template).subject
    end
  end
end
