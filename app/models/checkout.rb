# Places an order from a cart: validates, reserves capacity, and opens a bank-transfer payment.
class Checkout
  include ActiveModel::Model
  include ActiveModel::Attributes

  EMAIL = /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/

  attribute :name, :string
  attribute :phone, :string
  attribute :email, :string
  attribute :fulfillment_date_id, :string
  attribute :customer_note, :string

  attr_reader :cart

  validate :cart_is_orderable
  validates :name, presence: { message: "Isi nama kamu." }, length: { maximum: 120 }
  validate :contact_is_usable
  validate :date_has_room

  def initialize(cart:, params: {})
    @cart = cart
    super(params.to_h.symbolize_keys.slice(*self.class.attribute_names.map(&:to_sym)))
  end

  def available_dates = cart.batch ? cart.batch.fulfillment_dates.where(is_active: true) : FulfillmentDate.none
  def orderable_dates = cart.batch ? FulfillmentDate.orderable_for(cart.batch, units: cart.units) : FulfillmentDate.none

  # Returns the order, or false with errors. Placing the same cart twice returns the first order.
  def place
    Cart.transaction do
      cart.lock! # a double-tapped submit waits here, then sees the cart already converted
      next cart.converted_order if cart.converted?
      next false unless valid?

      create_order!.tap { |order| Notification.enqueue(order, :order_placed) }
    rescue Order::SoldOut => e
      errors.add(:base, sold_out_message(e.message))
      raise ActiveRecord::Rollback
    end || false
  end

  private
    def normalized_phone = PhoneNumber.normalize(phone)
    def normalized_email = email.to_s.strip.downcase.presence

    def cart_is_orderable
      return errors.add(:base, "Keranjang masih kosong.") if cart.cart_items.empty?
      cart.problems.each { errors.add(:base, _1) }
    end

    def contact_is_usable
      return errors.add(:base, "Isi nomor WhatsApp atau email.") if phone.blank? && email.blank?
      errors.add(:phone, "bukan nomor HP Indonesia yang valid (contoh 0812-3456-7890).") if phone.present? && normalized_phone.nil?
      errors.add(:email, "tidak valid.") if email.present? && normalized_email !~ EMAIL
    end

    def date_has_room
      return if errors[:base].any?
      @date = orderable_dates.find_by(id: fulfillment_date_id)
      return if @date
      full = available_dates.find_by(id: fulfillment_date_id)
      errors.add(:base, full ? "Hari itu baru saja penuh. Pilih hari lain." : "Pilih hari pengambilan.")
    end

    def find_or_create_customer
      (normalized_phone && Customer.find_by(phone: normalized_phone)) ||
        (normalized_email && Customer.find_by(email: normalized_email)) ||
        Customer.create!(full_name: name.strip, phone: normalized_phone, email: normalized_email)
    end

    def create_order!
      lines = cart.lines
      total = lines.sum { _1[:line_total] }
      order = Order.create!(
        customer: find_or_create_customer, batch: cart.batch, fulfillment_date: @date,
        customer_name: name.strip, customer_phone: normalized_phone, customer_email: normalized_email,
        customer_note: customer_note.presence, subtotal_amount: total, total_amount: total,
        payment_due_at: Setting.get("payment_window_hours").to_i.hours.from_now, locale: "id",
        public_token: SecureRandom.hex(32),
        order_items_attributes: lines.map { |line| order_item_attributes(line) }
      )
      order.reserve_quota!
      order.payments.create!(provider: "manual", method: "bank_transfer", amount: total, status: "pending", expires_at: order.payment_due_at)
      order.status_history.create!(from_status: nil, to_status: "pending_payment", actor_type: "customer")
      cart.update!(status: "converted", converted_order: order, customer: order.customer)
      order.reload
    end

    def order_item_attributes(line)
      bp = line[:item].batch_product
      variant = bp.product_variant
      { batch_product: bp, product: variant.product, product_variant: variant,
        product_name: variant.product.name, variant_name: variant.name, unit_price: line[:unit_price],
        quantity: line[:quantity], units_per_item: variant.units_per_item, line_total: line[:line_total] }
    end

    def sold_out_message(code)
      return "Hari itu baru saja penuh. Pilih hari lain." if code == "DATE_SOLD_OUT"
      "#{BatchProduct.find_by(id: code.delete_prefix("ITEM_SOLD_OUT:"))&.name || "Salah satu item"} baru saja habis. Ubah keranjangmu."
    end
end
