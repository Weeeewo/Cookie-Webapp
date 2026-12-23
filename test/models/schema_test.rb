require "test_helper"

# The database itself must refuse bad data, even when code skips the models.
class SchemaTest < ActiveSupport::TestCase
  test "a day can't be oversold" do
    assert_raises(ActiveRecord::CheckViolation) { fulfillment_dates(:saturday).update_columns(sold_units: 145) }
  end

  test "unknown statuses and duplicate order numbers are refused" do
    order = create_order(boxes: 1)
    assert_raises(ActiveRecord::CheckViolation) { Order.where(id: order.id).update_all("status = 'lost'") }
    assert_raises(ActiveRecord::RecordNotUnique) { create_order(boxes: 1, order_number: order.order_number) }
  end
end
