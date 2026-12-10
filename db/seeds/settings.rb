# Creates any missing setting rows with their defaults; never overwrites the owner's values.
Setting::DEFAULTS.each do |key, value|
  Setting.find_or_create_by!(key: key) { |s| s.value = value }
end
