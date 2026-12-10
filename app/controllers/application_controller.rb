class ApplicationController < ActionController::Base
  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action { Housekeeping.run }
  helper_method :cart_count

  private
    def current_cart
      @current_cart ||= Cart.for_token(cookies.signed[:cart_token]).tap do |cart|
        cookies.signed[:cart_token] = { value: cart.session_token, expires: 7.days, httponly: true, same_site: :lax }
      end
    end

    # For the header badge: reads the cart without creating one for every visitor.
    def cart_count
      @cart_count ||= Cart.active.find_by(session_token: cookies.signed[:cart_token])&.cart_items&.sum(:quantity).to_i
    end
end
