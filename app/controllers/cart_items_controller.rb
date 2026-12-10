class CartItemsController < ApplicationController
  def create
    @item = BatchProduct.where(batch: PreorderBatch.current_open).find(params[:batch_product_id])
    if @item.sold_out?
      redirect_back fallback_location: menu_path, alert: "Maaf, #{@item.name} sudah habis."
    else
      current_cart.add(@item)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_back fallback_location: menu_path, notice: "#{@item.name} ditambahkan ke keranjang." }
      end
    end
  end

  def update
    current_cart.set_quantity(cart_item, params[:quantity])
    redirect_to cart_path, status: :see_other
  end

  def destroy
    cart_item.destroy!
    redirect_to cart_path, status: :see_other
  end

  private
    def cart_item = current_cart.cart_items.find(params[:id])
end
