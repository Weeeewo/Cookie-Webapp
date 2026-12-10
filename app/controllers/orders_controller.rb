class OrdersController < ApplicationController
  def show
    @order = Order.find_by(public_token: params[:token].to_s)
    render :not_found, status: :not_found unless @order
  end
end
