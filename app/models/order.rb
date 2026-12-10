class Order < ApplicationRecord
  class SoldOut < StandardError; end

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

  def reserve_quota! = call_quota_function("reserve_order_quota")
  def mark_quota_sold! = call_quota_function("mark_order_quota_sold")
  def release_quota! = call_quota_function("release_order_quota")

  def current_payment = payments.order(:created_at).last
  def units = order_items.sum { |item| item.quantity * item.units_per_item }
  def amount_owed = total_amount - amount_paid

  private
    # The SQL functions lock rows and RAISE on overselling; a savepoint keeps the outer transaction usable.
    def call_quota_function(name)
      self.class.transaction(requires_new: true) do
        self.class.connection.exec_query("SELECT #{name}($1)", "SQL", [ id ])
      end
      reload
    rescue ActiveRecord::StatementInvalid => e
      raise SoldOut, $1 if e.message =~ /\b(DATE_SOLD_OUT|ITEM_SOLD_OUT:[0-9a-f-]+)/
      raise
    end
end
