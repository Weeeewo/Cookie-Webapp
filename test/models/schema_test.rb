require "test_helper"

class SchemaTest < ActiveSupport::TestCase
  def select_value(sql) = ActiveRecord::Base.connection.select_value(sql)

  test "core tables and functions exist" do
    assert ActiveRecord::Base.connection.table_exists?(:orders)
    assert_equal 1, select_value("select count(*) from pg_proc where proname = 'reserve_order_quota'")
  end

  test "quota drift view is empty" do
    assert_equal 0, select_value("select count(*) from v_quota_drift")
  end
end
