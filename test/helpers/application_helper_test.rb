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
  test "product_photo serves the original when image variants are not switched on" do
    product = products(:choc_chip)
    product.photo.attach(io: file_fixture("receipt.jpg").open, filename: "cookie.jpg", content_type: "image/jpeg")
    html = product_photo(product, size: 300)
    assert_includes html, "/rails/active_storage/blobs/"
    assert_not_includes html, "/representations/"
  end

  test "countdown_parts splits the time left and never goes below zero" do
    now = Time.current
    assert_equal({ days: 1, hours: 2, mins: 3 }, countdown_parts(now + 1.day + 2.hours + 3.minutes + 20.seconds, now: now))
    assert_equal({ days: 0, hours: 0, mins: 0 }, countdown_parts(now - 5.minutes, now: now))
  end
end
