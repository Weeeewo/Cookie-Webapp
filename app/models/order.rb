class Order < ApplicationRecord
  class SoldOut < StandardError; end
  class InvalidTransition < StandardError; end

  enum :status, %w[pending_payment paid confirmed in_production ready out_for_delivery completed cancelled refunded].index_with(&:itself)
  enum :quota_state, %w[none reserved sold released].index_with(&:itself), prefix: :quota
  enum :fulfillment_method, %w[pickup delivery].index_with(&:itself)
  enum :source, %w[web admin].index_with(&:itself), prefix: true

  belongs_to :customer
  belongs_to :batch, class_name: "PreorderBatch"
  belongs_to :fulfillment_date
  has_many :order_items, dependent: :destroy
  has_many :status_history, -> { order(:created_at) }, class_name: "OrderStatusHistory"
  has_many :payments
  has_many :refunds
  has_many :notifications
  accepts_nested_attributes_for :order_items

  has_secure_token :public_token, length: 64
  before_create :assign_order_number

  validates :customer_name, presence: true
  validate { errors.add(:base, "Isi nomor WhatsApp atau email") if customer_phone.blank? && customer_email.blank? }

  # Quota: remaining = capacity - reserved - sold. quota_state makes each step safe to repeat, and the
  # CHECK constraints on fulfillment_dates and batch_products are the last guard against overselling.
  # requires_new: when SoldOut is raised, the savepoint undoes the counters and the caller's transaction lives on.
  def reserve_quota!
    with_lock(requires_new: true) do
      next if quota_reserved? || quota_sold?
      raise "order #{id} has no items" if units.zero?

      date = FulfillmentDate.where(id: fulfillment_date_id, is_active: true)
                            .where("capacity_units - reserved_units - sold_units >= ?", units)
      raise SoldOut, "DATE_SOLD_OUT" if date.update_counters(reserved_units: units, touch: true).zero?

      order_items.each do |item|
        product = BatchProduct.where(id: item.batch_product_id, is_available: true)
                              .where("quota_qty IS NULL OR quota_qty - reserved_qty - sold_qty >= ?", item.quantity)
        raise SoldOut, "ITEM_SOLD_OUT:#{item.batch_product_id}" if product.update_counters(reserved_qty: item.quantity, touch: true).zero?
      end
      update!(quota_state: "reserved")
    end
  end

  def mark_quota_sold!
    with_lock(requires_new: true) do
      next if quota_sold?
      raise "order #{id} has quota #{quota_state}, not reserved" unless quota_reserved?

      shift_quota(reserved: -1, sold: 1)
      update!(quota_state: "sold")
    end
  end

  def release_quota!
    with_lock(requires_new: true) do
      next unless quota_reserved? || quota_sold?

      quota_reserved? ? shift_quota(reserved: -1) : shift_quota(sold: -1)
      update!(quota_state: "released")
    end
  end

  def transition_to!(to, actor:, admin: nil, note: nil)
    to = to.to_s
    transaction do
      lock!
      from = status
      raise InvalidTransition, "tidak bisa dari #{from} ke #{to}" unless OrderTransition.allowed?(from, to)

      release_quota! if to == "cancelled"
      stamp = OrderTransition::TIMESTAMPS[to]
      update!({ status: to }.merge(stamp ? { stamp => Time.current } : {}))
      status_history.create!(from_status: from, to_status: to, actor_type: actor, actor_admin: admin, note: note)
      if admin
        AuditLog.create!(admin_user: admin, actor_type: "admin", action: "order.status_changed", entity_type: "Order",
                         entity_id: id, before: { status: from }, after: { status: to })
      end
      template = OrderTransition::NOTIFICATIONS[to]
      Notification.enqueue(self, template) if template
    end
    self
  end

  def cancel!(reason:, actor:, admin: nil)
    if reason.blank? && OrderTransition::REASON_REQUIRED_FROM.include?(status)
      raise InvalidTransition, "Alasan pembatalan wajib diisi."
    end
    transaction do
      update!(cancel_reason: reason.presence)
      transition_to!(:cancelled, actor: actor, admin: admin, note: reason.presence)
    end
  end

  def current_payment = payments.order(:created_at).last
  def units = order_items.sum { |item| item.quantity * item.units_per_item }
  def amount_owed = total_amount - amount_paid

  private
    # Race-free: an insert runs in a BEGIN IMMEDIATE transaction, so no other order can take the same number.
    def assign_order_number
      last = Order.maximum(:order_number)&.delete_prefix("PO-") || 1000
      self.order_number ||= format("PO-%06d", last.to_i + 1)
    end

    def shift_quota(reserved: 0, sold: 0)
      FulfillmentDate.where(id: fulfillment_date_id)
                     .update_counters(reserved_units: reserved * units, sold_units: sold * units, touch: true)
      order_items.each do |item|
        BatchProduct.where(id: item.batch_product_id)
                    .update_counters(reserved_qty: reserved * item.quantity, sold_qty: sold * item.quantity, touch: true)
      end
    end
end
