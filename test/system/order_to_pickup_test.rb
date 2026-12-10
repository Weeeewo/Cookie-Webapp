require "application_system_test_case"

class OrderToPickupTest < ApplicationSystemTestCase
  setup do
    Setting.set("bank_accounts", [ { "bank" => "BCA", "account_number" => "8830123456", "account_name" => "J's Sweets" } ], admin: nil)
    Setting.set("pickup_location", "Jl. Kenanga 5, Bandung", admin: nil)
  end

  test "customer orders, uploads receipt, owner approves and hands over" do
    date = fulfillment_dates(:saturday)

    visit menu_path
    click_on "Tambah Chocolate Chip ke keranjang"
    assert_text "Chocolate Chip ditambahkan"
    click_on "Order"
    click_on "Checkout"
    fill_in "Nama", with: "Sarah"
    fill_in "Nomor WhatsApp", with: "0812-3456-7890"
    choose I18n.l(date.fulfill_date, format: :long)
    click_on "Buat pesanan"

    assert_text "Pesanan PO-"
    assert_text "8830123456"
    order_number = find("h1").text.delete_prefix("Pesanan ")
    tracking_path = current_path
    attach_file "Foto atau PDF bukti transfer (maks. 5 MB)", file_fixture("receipt.jpg")
    click_on "Kirim bukti transfer"
    assert_text "Menunggu verifikasi"

    visit admin_login_path
    fill_in "Email", with: "owner@jsweets.test"
    fill_in "Kata sandi", with: "rahasia-123"
    click_on "Masuk"
    assert_text "Bukti transfer perlu dicek: 1"
    click_on "Bukti transfer perlu dicek: 1"
    click_on order_number
    accept_confirm { click_on "Setujui" }
    assert_text "Pembayaran disetujui"
    click_on "Mulai produksi"
    assert_text "Status: Sedang dipanggang"

    visit admin_packing_list_path(date: date.fulfill_date)
    check "Pilih #{order_number}"
    click_on "Tandai siap"
    assert_text "1 pesanan dipindah ke Siap diambil"
    check "Pilih #{order_number}"
    click_on "Sudah diambil"
    assert_text "1 pesanan dipindah ke Sudah diambil"

    visit tracking_path
    assert_text "Selesai"
  end
end
