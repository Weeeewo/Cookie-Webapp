# Creates any missing setting rows with their defaults; never overwrites the owner's values.
# nil defaults get no row (Setting.get falls back to the default).
Setting::DEFAULTS.compact.each do |key, value|
  Setting.find_or_create_by!(key: key) { |s| s.value = value }
end
