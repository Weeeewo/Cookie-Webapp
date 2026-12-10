module ApplicationHelper
  def rupiah(amount)
    number_to_currency(amount, unit: "Rp ", delimiter: ".", precision: 0, format: "%u%n")
  end

  def whatsapp_link(phone, text)
    digits = phone.to_s.gsub(/\D/, "")
    return if digits.empty?
    "https://wa.me/#{digits}?#{{ text: text }.to_query}"
  end

  def product_photo(product, size:)
    options = { alt: product.name, width: size, height: size, loading: "lazy", class: "aspect-square w-full object-cover" }
    return image_tag("placeholder.svg", **options) unless product.photo.attached?

    source = Rails.configuration.x.image_variants ? product.photo.variant(resize_to_fill: [ size, size ]) : product.photo
    image_tag(source, **options)
  end
end
