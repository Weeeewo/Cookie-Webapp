require "test_helper"

class PaymentProofTest < ActiveSupport::TestCase
  setup do
    @order = placed_order
    @payment = @order.payments.sole
  end

  def submit(file) = @payment.submit_proof!(file: file, sender_bank: "BCA", sender_account_name: "Sarah", transfer_amount: 240_000)

  test "accepts a jpeg receipt and sets payment awaiting_verification" do
    proof = submit(upload("receipt.jpg"))
    assert proof.persisted?
    assert proof.pending_review?
    assert_equal "image/jpeg", proof.file.blob.content_type
    assert @payment.reload.awaiting_verification?
  end

  test "accepts a pdf receipt" do
    assert submit(upload("receipt.pdf", "application/pdf")).persisted?
  end

  test "rejects a renamed exe" do
    proof = submit(upload("fake.jpg"))
    assert_not proof.persisted?
    assert proof.errors[:file].any?
    assert @payment.reload.pending?
  end

  test "rejects a 6 MB file" do
    proof = submit(big_jpeg)
    assert_not proof.persisted?
    assert_match "5 MB", proof.errors[:file].join
    assert @payment.reload.pending?
  end

  test "refuses upload after the deadline" do
    @order.update!(payment_due_at: 1.minute.ago)
    proof = submit(upload("receipt.jpg"))
    assert_not proof.persisted?
    assert @payment.reload.pending?
  end

  test "refuses a second upload while one awaits verification" do
    submit(upload("receipt.jpg"))
    assert_not submit(upload("receipt.jpg")).persisted?
  end

  test "requires a file" do
    assert_not submit(nil).persisted?
  end
end
