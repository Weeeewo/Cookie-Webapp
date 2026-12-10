require "test_helper"

class PhoneNumberTest < ActiveSupport::TestCase
  test "normalizes Indonesian mobile formats to +62" do
    assert_equal "+6281234567890", PhoneNumber.normalize("0812-3456-7890")
    assert_equal "+6281234567890", PhoneNumber.normalize("+62 812 3456 7890")
    assert_equal "+6281234567890", PhoneNumber.normalize("6281234567890")
    assert_equal "+6281234567890", PhoneNumber.normalize("0812.3456.7890")
  end

  test "rejects landlines, short numbers and blanks" do
    assert_nil PhoneNumber.normalize("021-555-1234")
    assert_nil PhoneNumber.normalize("08123")
    assert_nil PhoneNumber.normalize("")
    assert_nil PhoneNumber.normalize(nil)
  end
end
