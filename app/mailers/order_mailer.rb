class OrderMailer < ApplicationMailer
  before_action do
    @notification = params[:notification]
    @order = @notification.order
    @store = Setting.get("store_name")
  end

  def order_placed = deliver_with("Pesanan #{@order.order_number} – #{@store}")
  def payment_received = deliver_with("Pembayaran diterima – #{@order.order_number}")
  def proof_rejected = deliver_with("Bukti transfer perlu diunggah ulang – #{@order.order_number}")
  def order_cancelled = deliver_with("Pesanan dibatalkan – #{@order.order_number}")
  def order_ready = deliver_with("Pesanan siap diambil – #{@order.order_number}")
  def order_refunded = deliver_with("Dana dikembalikan – #{@order.order_number}")

  private
    def deliver_with(subject) = mail(to: @notification.recipient, subject: subject)
end
