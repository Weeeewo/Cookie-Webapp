class Admin::SettingsController < Admin::BaseController
  before_action :require_owner!

  def show
  end
end
