require "test_helper"

class AdminAccessTest < ActionDispatch::IntegrationTest
  test "logged-out visitors are sent to the login page" do
    get admin_orders_path
    assert_redirected_to admin_login_path
  end

  test "staff can see orders but not settings" do
    sign_in_as(admin_users(:staff))
    get admin_orders_path
    assert_response :success
    get admin_settings_path
    assert_response :forbidden
  end

  test "the owner can open settings" do
    sign_in_as(admin_users(:owner))
    get admin_settings_path
    assert_response :success
  end

  test "an admin deactivated after logging in is logged out" do
    sign_in_as(admin_users(:staff))
    admin_users(:staff).update!(is_active: false)
    get admin_orders_path
    assert_redirected_to admin_login_path
  end
end
