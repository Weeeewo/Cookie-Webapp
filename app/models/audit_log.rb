class AuditLog < ApplicationRecord
  enum :actor_type, %w[customer admin system gateway].index_with(&:itself), prefix: :by
  belongs_to :admin_user, optional: true
end
