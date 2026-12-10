require "test_helper"
require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

Capybara.enable_aria_label = true # buttons are found by their accessible names

# shortcut: Chrome 158 rejects Capybara 3.40's reset call Storage.clearDataForOrigin(origin: "*");
# clear cookies with another CDP call instead. Remove when a Capybara release fixes reset!.
module ChromeResetFix
  private
    def execute_cdp(cmd, params = {})
      return super("Network.clearBrowserCookies") if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      super
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetFix)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]
end
