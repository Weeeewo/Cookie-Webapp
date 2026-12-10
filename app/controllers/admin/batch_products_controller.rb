class Admin::BatchProductsController < Admin::BaseController
  before_action :require_owner!
  before_action { @batch = PreorderBatch.find(params[:batch_id]) }

  def create
    product = Product.find(params[:product_id])
    item = @batch.batch_products.new(product_variant: product.standard_variant,
                                     price_override: params[:price_override].presence, quota_qty: params[:quota_qty].presence)
    if item.save
      redirect_back fallback_location: admin_batch_path(@batch), notice: "#{product.name} ditambahkan ke #{@batch.name}."
    else
      redirect_back fallback_location: admin_batch_path(@batch), alert: item.errors.full_messages.to_sentence
    end
  end

  def update
    item = @batch.batch_products.find(params[:id])
    attrs = params.expect(batch_product: [ :price_override, :quota_qty, :is_available ])
    attrs[:price_override] = attrs[:price_override].presence if attrs.key?(:price_override)
    attrs[:quota_qty] = attrs[:quota_qty].presence if attrs.key?(:quota_qty)
    if item.update(attrs)
      redirect_to admin_batch_path(@batch), notice: "#{item.name} disimpan."
    else
      redirect_to admin_batch_path(@batch), alert: item.errors.full_messages.to_sentence
    end
  end

  def destroy
    item = @batch.batch_products.find(params[:id])
    if item.destroy
      redirect_to admin_batch_path(@batch), notice: "#{item.name} dihapus dari batch.", status: :see_other
    else
      redirect_to admin_batch_path(@batch), alert: "#{item.name} sudah dipesan. Tandai tidak tersedia saja."
    end
  end
end
