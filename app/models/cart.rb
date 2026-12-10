class Cart < ApplicationRecord
  MAX_QUANTITY = 99

  enum :status, %w[active converted abandoned].index_with(&:itself)
  belongs_to :customer, optional: true
  belongs_to :batch, class_name: "PreorderBatch", optional: true
  belongs_to :converted_order, class_name: "Order", optional: true
  has_many :cart_items, -> { order(:created_at) }, dependent: :destroy

  def self.for_token(token, now: Time.current)
    (token.present? && active.where("expires_at > ?", now).find_by(session_token: token)) ||
      create!(session_token: SecureRandom.hex(32), expires_at: now + 7.days, batch: PreorderBatch.current_open)
  end

  def add(batch_product, qty = 1)
    if batch_id != batch_product.batch_id
      # A cart left over from an earlier batch: drop its old items and follow the new batch.
      cart_items.destroy_all
      update!(batch: batch_product.batch)
    end
    item = cart_items.find_or_initialize_by(batch_product: batch_product)
    item.update!(quantity: (item.quantity.to_i + qty).clamp(1, MAX_QUANTITY))
  end

  def set_quantity(cart_item, qty)
    qty = qty.to_i
    qty <= 0 ? cart_item.destroy! : cart_item.update!(quantity: [ qty, MAX_QUANTITY ].min)
  end

  # Priced from current data on every call, never from what was shown when the item was added.
  def lines
    cart_items.includes(batch_product: { product_variant: :product }).map do |item|
      price = item.batch_product.price
      { item: item, unit_price: price, quantity: item.quantity, line_total: price * item.quantity }
    end
  end

  def total = lines.sum { _1[:line_total] }
  def units = lines.sum { _1[:quantity] * _1[:item].batch_product.units_per_item }

  def problems(now: Time.current)
    current = lines
    return [] if current.empty?

    list = []
    list << "Pemesanan untuk batch ini sudah ditutup." unless batch&.open? && batch.closes_at > now
    current.each do |line|
      bp = line[:item].batch_product
      if bp.batch_id != batch_id || !bp.is_available || !bp.product_variant.product.active?
        list << "#{bp.name} sedang tidak tersedia."
      elsif bp.quota_left && bp.quota_left < line[:quantity]
        list << "#{bp.name} tinggal #{[ bp.quota_left, 0 ].max}. Kurangi jumlahnya."
      end
    end
    list
  end
end
