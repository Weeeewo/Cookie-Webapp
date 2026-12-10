class CartsController < ApplicationController
  def show
    @cart = current_cart
    @lines = @cart.lines
    @problems = @cart.problems
  end
end
