class OwnerMailer < ApplicationMailer
  def proof_uploaded_owner
    @notification = params[:notification]
    @order = @notification.order
    mail(to: @notification.recipient, subject: "Bukti transfer baru – #{@order.order_number}")
  end
end
