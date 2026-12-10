class Admin::ProductsController < Admin::BaseController
  before_action :require_owner!
  before_action :set_product, only: [ :edit, :update, :destroy ]

  def index
    @products = Product.where(deleted_at: nil).includes(:standard_variant).with_attached_photo.order(:status, :sort_order, :name)
  end

  def new
    @product = Product.new(status: "active")
  end

  def create
    @product = Product.new(product_params)
    if @product.save
      redirect_to admin_products_path, notice: "#{@product.name} ditambahkan."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @product.update(product_params)
      redirect_to admin_products_path, notice: "#{@product.name} disimpan."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # A product that was ever ordered or put in a batch is archived, so old orders keep their link.
  def destroy
    if @product.in_use?
      @product.update!(status: "archived")
      redirect_to admin_products_path, notice: "#{@product.name} sudah pernah dipesan, jadi diarsipkan."
    else
      @product.destroy!
      redirect_to admin_products_path, notice: "#{@product.name} dihapus.", status: :see_other
    end
  end

  private
    def set_product = @product = Product.find(params[:id])

    def product_params
      attrs = params.expect(product: [ :name, :price, :units_per_item, :description, :is_seasonal, :status, :photo, :allergens_other, allergens: [] ])
      if attrs.key?(:allergens) || attrs.key?(:allergens_other)
        other = attrs.delete(:allergens_other).to_s.split(",").map(&:strip)
        attrs[:allergens] = (Array(attrs[:allergens]) & Product::ALLERGENS) + other.reject(&:empty?)
      end
      attrs
    end
end
