class Setting < ApplicationRecord
  self.primary_key = "key"
  belongs_to :updater, class_name: "AdminUser", foreign_key: :updated_by, optional: true

  DEFAULTS = {
    "store_name" => "J's Sweets",
    "store_whatsapp" => nil,
    "instagram_url" => nil,
    "pickup_location" => "",
    "pickup_instructions" => "",
    "bank_accounts" => [], # each { "bank", "account_number", "account_name" }
    "payment_window_hours" => 24,
    "auto_confirm_paid_orders" => true,
    "no_show_hold_days" => 2
  }.freeze

  def self.get(key)
    row = find_by(key: key.to_s)
    row ? row.value : DEFAULTS[key.to_s]
  end

  def self.set(key, value, admin:)
    return where(key: key.to_s).delete_all if value.nil? # value is NOT NULL; no row means "use the default"
    row = find_or_initialize_by(key: key.to_s)
    row.update!(value: value, updater: admin)
  end
end
