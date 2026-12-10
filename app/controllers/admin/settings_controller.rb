class Admin::SettingsController < Admin::BaseController
  before_action :require_owner!

  def show
  end

  def update
    attrs = params.expect(settings: [ :store_name, :store_whatsapp, :instagram_url, :pickup_location, :pickup_instructions,
                                      :payment_window_hours, :auto_confirm_paid_orders, :no_show_hold_days,
                                      bank_accounts: [ [ :bank, :account_number, :account_name ] ] ])
    whatsapp = attrs[:store_whatsapp].to_s.strip
    if whatsapp.present? && PhoneNumber.normalize(whatsapp).nil?
      return redirect_to(admin_settings_path, alert: "Nomor WhatsApp toko tidak valid.")
    end

    values = {
      "store_name" => attrs[:store_name].to_s.strip.presence || Setting::DEFAULTS["store_name"],
      "store_whatsapp" => PhoneNumber.normalize(whatsapp),
      "instagram_url" => attrs[:instagram_url].to_s.strip.presence,
      "pickup_location" => attrs[:pickup_location].to_s.strip,
      "pickup_instructions" => attrs[:pickup_instructions].to_s.strip,
      "payment_window_hours" => attrs[:payment_window_hours].to_i.clamp(1, 168),
      "auto_confirm_paid_orders" => attrs[:auto_confirm_paid_orders] == "1",
      "no_show_hold_days" => attrs[:no_show_hold_days].to_i.clamp(0, 30),
      "bank_accounts" => Array(attrs[:bank_accounts]).map { _1.to_h.transform_values { |v| v.to_s.strip } }
                                                    .reject { _1.values.all?(&:empty?) }.first(3)
    }
    values.each { |key, value| Setting.set(key, value, admin: current_admin) if attrs.key?(key) }
    redirect_to admin_settings_path, notice: "Pengaturan disimpan."
  end
end
