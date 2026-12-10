module ApplicationHelper
  NAV_LINKS = [ [ "Home", :root_path ], [ "Menu", :menu_path ], [ "Seasonal", :seasonal_path ] ].freeze

  # shortcut: stand-in photographs from Wikimedia Commons; replace with the owner's own and drop these credits.
  PHOTO_CREDITS = [
    [ "Lisa Fotios", "CC0", "https://commons.wikimedia.org/wiki/File:Cookie_stack.jpg" ],
    [ "Erin Brierley", "CC BY 2.0", "https://commons.wikimedia.org/wiki/File:Mom%27s_Chocolate_Chip_Cookies_(53202107056).jpg" ],
    [ "Janet Hudson", "CC BY 2.0", "https://commons.wikimedia.org/wiki/File:Cocoa_crackle_cookies_stacked.jpg" ],
    [ "Janet Hudson", "CC BY 2.0", "https://commons.wikimedia.org/wiki/File:Spring_Break_Cookies_stacked.jpg" ],
    [ "YoAmes", "CC BY-SA 2.0", "https://commons.wikimedia.org/wiki/File:Baked_sugar_cookies_on_tray_and_wire_rack.jpg" ],
    [ "Marek Ślusarczyk", "CC BY 3.0", "https://commons.wikimedia.org/wiki/File:015_Christmas_gingerbread_cookies_in_Austria_-_Austrian_Christmas_food.jpg" ]
  ].freeze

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

    # An unset config.x key returns an empty (truthy) OrderedOptions, so compare with true.
    source = Rails.configuration.x.image_variants == true ? product.photo.variant(resize_to_fill: [ size, size ]) : product.photo
    image_tag(source, **options)
  end

  # The line in the band above the header: when the open batch closes and its pickup days, or when the next one opens.
  def ticker_message
    if (batch = PreorderBatch.current_open)
      days = batch.fulfillment_dates.where(is_active: true).order(:fulfill_date).map { l(_1.fulfill_date, format: :short) }
      [ "Pre-order #{batch.name} ditutup #{l(batch.closes_at, format: :short)}", ("Ambil #{days.join(" & ")}" if days.any?) ].compact.join(" · ")
    elsif (batch = PreorderBatch.upcoming.first)
      "Pre-order #{batch.name} dibuka #{l(batch.opens_at, format: :short)}"
    end
  end

  # Whole days, hours and minutes left until time (never negative).
  def countdown_parts(time, now: Time.current)
    minutes = [ ((time - now) / 60).floor, 0 ].max
    { days: minutes / 1440, hours: minutes % 1440 / 60, mins: minutes % 60 }
  end
end
