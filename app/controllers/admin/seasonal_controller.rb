class Admin::SeasonalController < Admin::BaseController
  before_action :require_owner!

  def show
    @shop = Shop.new
    @current = @shop.menu_items(seasonal: true)
    @upcoming = @shop.upcoming_seasonal
    @all = @shop.all_seasonal
    @target_batches = PreorderBatch.live.where(status: %w[draft scheduled open]).order(:opens_at)
  end

  # "Tambahkan ke batch" on a past flavour.
  def create
    product = Product.find(params[:product_id])
    batch = PreorderBatch.live.where(status: %w[draft scheduled open]).find(params[:batch_id])
    item = batch.batch_products.new(product_variant: product.standard_variant)
    if item.save
      redirect_to admin_seasonal_path, notice: "#{product.name} ditambahkan ke #{batch.name}."
    else
      redirect_to admin_seasonal_path, alert: item.errors.full_messages.to_sentence
    end
  end
end
