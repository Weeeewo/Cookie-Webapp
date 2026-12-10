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

  validates :customer_name, presence: true
  validate { errors.add(:base, "Isi nomor WhatsApp atau email") if customer_phone.blank? && customer_email.blank? }

  def reserve_quota! = call_quota_function("SELECT reserve_order_quota($1)")
  def mark_quota_sold! = call_quota_function("SELECT mark_order_quota_sold($1)")
  def release_quota! = call_quota_function("SELECT release_order_quota($1)")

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
    # The SQL functions lock rows and RAISE on overselling; a savepoint keeps the outer transaction usable.
    def call_quota_function(sql)
      self.class.transaction(requires_new: true) do
        self.class.connection.exec_query(sql, "Quota", [ id ])
      end
      reload
    rescue ActiveRecord::StatementInvalid => e
      raise SoldOut, $1 if e.message =~ /\b(DATE_SOLD_OUT|ITEM_SOLD_OUT:[0-9a-f-]+)/
      raise
    end
end
