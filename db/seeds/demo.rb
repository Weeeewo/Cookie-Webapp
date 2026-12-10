# Demo data for development: bin/rails db:seed (needs ADMIN_PASSWORD for the owner login).
password = ENV["ADMIN_PASSWORD"].to_s
if password.length >= 12
  AdminUser.find_or_create_by!(email: "owner@jsweets.test") do |admin|
    admin.full_name = "Pemilik Demo"
    admin.role = "owner"
    admin.password = password
  end
else
  puts "Skipping the demo owner: set ADMIN_PASSWORD (12+ characters) to create owner@jsweets.test."
end

Setting.set("pickup_location", "Jl. Kenanga No. 5, Bandung", admin: nil)
Setting.set("pickup_instructions", "Ambil pukul 10.00–16.00. Sebutkan nomor pesanan.", admin: nil)
Setting.set("store_whatsapp", "+6281200000000", admin: nil)
Setting.set("bank_accounts", [ { "bank" => "BCA", "account_number" => "1234567890", "account_name" => "J's Sweets (demo)" } ], admin: nil)

cookies = {
  "Chocolate Chip" => [ 120_000, false, "Cokelat Belgia, renyah di luar, lembut di dalam." ],
  "Oatmeal Raisin" => [ 110_000, false, "Gandum utuh, kismis, sedikit kayu manis." ],
  "Matcha White Choc" => [ 135_000, true, "Matcha Jepang dengan cokelat putih." ],
  "Gingerbread" => [ 125_000, true, "Jahe, kayu manis dan cengkih untuk akhir tahun." ]
}
products = cookies.to_h do |name, (price, seasonal, description)|
  product = Product.find_or_initialize_by(name: name)
  product.update!(price: product.price || price, units_per_item: 12, is_seasonal: seasonal, description: description, status: "active")
  photo = Rails.root.join("db/seeds/photos/#{name.parameterize}.webp")
  product.photo.attach(io: photo.open("rb"), filename: photo.basename.to_s, content_type: "image/webp") if photo.exist? && !product.photo.attached?
  [ name, product ]
end

now = Time.current
open_batch = PreorderBatch.find_or_create_by!(slug: "minggu-ini") do |batch|
  batch.name = "Minggu Ini"
  batch.status = "open"
  batch.opens_at = now - 1.day
  batch.closes_at = now.next_occurring(:friday).change(hour: 20)
end
saturday = open_batch.closes_at.to_date.next_occurring(:saturday)
open_batch.fulfillment_dates.find_or_create_by!(fulfill_date: saturday) { _1.capacity_units = 144 }
open_batch.fulfillment_dates.find_or_create_by!(fulfill_date: saturday + 1) { _1.capacity_units = 96 }
[ "Chocolate Chip", "Oatmeal Raisin", "Matcha White Choc" ].each do |name|
  open_batch.batch_products.find_or_create_by!(product_variant: products[name].standard_variant)
end

holiday = PreorderBatch.find_or_create_by!(slug: "spesial-natal") do |batch|
  batch.name = "Spesial Natal"
  batch.status = "scheduled"
  batch.opens_at = open_batch.closes_at + 2.days
  batch.closes_at = open_batch.closes_at + 6.days
end
holiday.fulfillment_dates.find_or_create_by!(fulfill_date: holiday.closes_at.to_date + 1) { _1.capacity_units = 144 }
holiday.batch_products.find_or_create_by!(product_variant: products["Gingerbread"].standard_variant)

puts "Demo data ready: #{Product.count} products, batches #{PreorderBatch.pluck(:name).join(", ")}."
