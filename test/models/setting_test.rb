require "test_helper"

class SettingTest < ActiveSupport::TestCase
  test "falls back to defaults, then returns the stored value" do
    assert_equal 24, Setting.get("payment_window_hours")
    Setting.set("payment_window_hours", 12, admin: nil)
    assert_equal 12, Setting.get("payment_window_hours")
  end

  test "stores structured values" do
    accounts = [ { "bank" => "BCA", "account_number" => "1234567890", "account_name" => "J Sweets" } ]
    Setting.set("bank_accounts", accounts, admin: nil)
    assert_equal accounts, Setting.get("bank_accounts")
    assert_equal "J's Sweets", Setting.get("store_name")
  end
end
