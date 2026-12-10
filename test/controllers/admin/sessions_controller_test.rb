require "test_helper"

class Admin::SessionsControllerTest < ActionDispatch::IntegrationTest
  test "login page renders" do
    get admin_login_path
    assert_response :success
  end

  test "correct login goes to the dashboard and records the session" do
    assert_difference("Session.count", 1) { sign_in_as(admin_users(:owner)) }
    assert_redirected_to admin_root_path
    assert_not_nil admin_users(:owner).reload.last_login_at
  end

  test "email is matched case-insensitively" do
    post admin_login_path, params: { email: " Owner@JSweets.test ", password: "rahasia-123" }
    assert_redirected_to admin_root_path
  end

  test "wrong password shows the generic message" do
    sign_in_as(admin_users(:owner), password: "salah")
    assert_response :unprocessable_entity
    assert_match "Email atau kata sandi salah", response.body
  end

  test "an inactive admin can't log in" do
    assert_no_difference("Session.count") { sign_in_as(admin_users(:inactive)) }
    assert_match "Email atau kata sandi salah", response.body
  end

  test "logout ends the session" do
    sign_in_as(admin_users(:owner))
    assert_difference("Session.count", -1) { delete admin_logout_path }
    get admin_orders_path
    assert_redirected_to admin_login_path
  end
end
