require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "rupiah" do
    assert_equal "Rp 120.000", rupiah(120000)
    assert_equal "Rp 0", rupiah(0)
  end

  test "whatsapp_link" do
    assert_equal "https://wa.me/6281234567890?text=Halo+%23PO-001001", whatsapp_link("+6281234567890", "Halo #PO-001001")
    assert_nil whatsapp_link("", "Halo")
  end

  test "product_photo falls back to a placeholder" do
    assert_includes product_photo(products(:choc_chip), size: 300), "placeholder"
  end
end
