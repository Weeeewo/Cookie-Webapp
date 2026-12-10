class CheckoutsController < ApplicationController
  rate_limit to: 10, within: 1.minute, only: :create

  def new
    @checkout = Checkout.new(cart: current_cart)
    redirect_to cart_path if current_cart.cart_items.empty?
  end

  def create
    # Any status: a double-submitted form finds the converted cart and gets its order back.
    cart = Cart.find_by(session_token: cookies.signed[:cart_token])
    return redirect_to(cart_path) unless cart

    @checkout = Checkout.new(cart: cart, params: params.expect(checkout: [ :name, :phone, :email, :fulfillment_date_id, :customer_note ]))
    if (order = @checkout.place)
      redirect_to order_path(order.public_token)
    else
      render :new, status: :unprocessable_entity
    end
  end
end
