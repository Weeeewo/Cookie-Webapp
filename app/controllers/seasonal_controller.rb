class SeasonalController < ApplicationController
  def show
    @shop = Shop.new
    @current = @shop.menu_items(seasonal: true)
    @upcoming = @shop.upcoming_seasonal
    @all = @shop.all_seasonal
  end
end
