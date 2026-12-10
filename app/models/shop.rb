# Read queries for the public pages.
class Shop
  def initialize(now: Time.current)
    @now = now
  end

  def open_batch
    return @open_batch if defined?(@open_batch)
    @open_batch = PreorderBatch.current_open
  end

  def menu_items(seasonal: false)
    return BatchProduct.none unless open_batch
    with_live_products(BatchProduct.where(batch: open_batch), seasonal: seasonal)
      .order(:sort_order, "products.sort_order", "products.name")
  end

  def upcoming_seasonal
    with_live_products(BatchProduct.joins(:batch).merge(PreorderBatch.live.scheduled), seasonal: true)
      .includes(:batch).order("preorder_batches.opens_at", "products.name")
  end

  def all_seasonal
    Product.where(is_seasonal: true, status: %w[active archived], deleted_at: nil).with_attached_photo.order(:name)
  end

  private
    def with_live_products(scope, seasonal:)
      scope.joins(product_variant: :product)
        .where(products: { status: "active", is_seasonal: seasonal, deleted_at: nil })
        .includes(product_variant: { product: { photo_attachment: :blob } })
    end
end
