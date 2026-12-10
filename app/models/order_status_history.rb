class OrderStatusHistory < ApplicationRecord
  self.table_name = "order_status_history"
  enum :actor_type, %w[customer admin system gateway].index_with(&:itself), prefix: :by
  belongs_to :order
  belongs_to :actor_admin, class_name: "AdminUser", optional: true
end
