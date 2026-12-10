class AdminUser < ApplicationRecord
  has_secure_password
  enum :role, %w[owner staff courier].index_with(&:itself)
  has_many :sessions, dependent: :destroy
  has_many :audit_logs

  normalizes :email, with: ->(email) { email.strip.downcase }
  validates :email, presence: true, uniqueness: true
  validates :full_name, presence: true

  scope :active, -> { where(is_active: true, deleted_at: nil) }

  def active? = is_active && deleted_at.nil?
end
