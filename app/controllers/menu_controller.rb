class MenuController < ApplicationController
  def show
    @shop = Shop.new
    @items = @shop.menu_items
  end
end
