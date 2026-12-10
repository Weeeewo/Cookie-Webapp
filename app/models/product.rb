class Product < ApplicationRecord
  include Sluggable

  ALLERGENS = %w[gluten susu telur kacang kedelai].freeze
  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze

  enum :status, %w[draft active archived].index_with(&:itself)
  has_one_attached :photo
  has_many :product_variants, dependent: :destroy
  has_one :standard_variant, -> { where(name: "Standard") }, class_name: "ProductVariant"
  has_many :order_items

  validates :name, presence: true, length: { maximum: 120 }
  validate :price_is_valid
  validate :photo_is_valid
  after_save :save_standard_variant

  # Every product has one "Standard" variant; the admin edits its price and size here.
  def price = @price || standard_variant&.price
  def price=(value)
    @price = value.to_s.strip.empty? ? nil : value.to_i
  end

  def units_per_item = @units_per_item || standard_variant&.units_per_item || 1
  def units_per_item=(value)
    @units_per_item = value.to_s.strip.empty? ? nil : value.to_i
  end

  def in_use? = order_items.exists? || BatchProduct.joins(:product_variant).where(product_variants: { product_id: id }).exists?

  private
    def price_is_valid
      errors.add(:price, "wajib diisi.") if price.nil?
      errors.add(:price, "tidak boleh negatif.") if price&.negative?
      errors.add(:units_per_item, "minimal 1.") if units_per_item < 1
    end

    def photo_is_valid
      return unless photo.attached? && attachment_changes["photo"]
      errors.add(:photo, "harus JPG, PNG atau WebP.") unless PHOTO_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "maksimal 5 MB.") if photo.blob.byte_size > 5.megabytes
    end

    def save_standard_variant
      return if @price.nil? && @units_per_item.nil?
      variant = standard_variant || build_standard_variant
      variant.update!(price: price, units_per_item: units_per_item)
      @price = @units_per_item = nil
    end
end
