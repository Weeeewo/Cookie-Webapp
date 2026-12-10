class AdminUser < ApplicationRecord
  enum :role, %w[owner staff courier].index_with(&:itself)
  has_many :audit_logs
end
