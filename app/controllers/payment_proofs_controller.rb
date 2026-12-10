class PaymentProofsController < ApplicationController
  rate_limit to: 10, within: 1.minute, only: :create

  def create
    @order = Order.find_by(public_token: params[:order_token].to_s)
    return render("orders/not_found", status: :not_found) unless @order

    attrs = params.fetch(:payment_proof, {}).permit(:file, :sender_bank, :sender_account_name, :transfer_amount)
    @proof = @order.current_payment.submit_proof!(file: attrs[:file], sender_bank: attrs[:sender_bank],
                                                  sender_account_name: attrs[:sender_account_name], transfer_amount: attrs[:transfer_amount])
    if @proof.persisted?
      redirect_to order_path(@order.public_token), notice: "Bukti transfer terkirim. Kami akan mengecek dan mengabarimu."
    else
      render "orders/show", status: :unprocessable_entity
    end
  end
end
