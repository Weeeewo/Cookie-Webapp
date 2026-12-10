class HomeController < ApplicationController
  def show
    @shop = Shop.new
    if (batch = @shop.open_batch)
      @items = @shop.menu_items.limit(4)
      @pickup_dates = batch.fulfillment_dates.where(is_active: true).order(:fulfill_date)
    else
      @next_batch = PreorderBatch.upcoming.first
    end
  end
end
