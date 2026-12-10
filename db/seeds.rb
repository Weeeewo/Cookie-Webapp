load Rails.root.join("db/seeds/settings.rb")
load Rails.root.join("db/seeds/demo.rb") if Rails.env.development?
