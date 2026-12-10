class ApplicationMailer < ActionMailer::Base
  default from: -> { "#{Setting.get("store_name")} <#{ENV.fetch("MAIL_FROM", "no-reply@example.com")}>" }
  layout "mailer"
  helper :application
end
