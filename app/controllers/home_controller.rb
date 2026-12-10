class HomeController < ApplicationController
  def show
    @shop = Shop.new
    @next_batch = PreorderBatch.upcoming.first unless @shop.open_batch
  end
end
