# Indonesian mobile numbers only (WhatsApp is the shop's channel). Returns "+628…" or nil.
module PhoneNumber
  def self.normalize(input)
    digits = input.to_s.gsub(/[\s.\-()]/, "")
    "+62#{$1}" if digits =~ /\A(?:\+?62|0)(8\d{9,12})\z/
  end
end
