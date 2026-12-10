# Fills `slug` from `name` on create: "Red Velvet" -> "red-velvet", then "red-velvet-2", ...
module Sluggable
  extend ActiveSupport::Concern

  included do
    before_validation :assign_slug, if: -> { slug.blank? && name.present? }
  end

  private
    def assign_slug
      base = name.parameterize.presence || SecureRandom.hex(3)
      candidate, n = base, 1
      candidate = "#{base}-#{n += 1}" while self.class.exists?(slug: candidate)
      self.slug = candidate
    end
end
