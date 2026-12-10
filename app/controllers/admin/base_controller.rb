class Admin::BaseController < ApplicationController
  include AdminAuthentication
  layout "admin"
  before_action :require_admin

  private
    # Owner only: settings, refunds, prices, menu and batch edits. Staff handle orders, receipts and lists.
    def require_owner!
      render plain: "Akses ditolak: hanya pemilik toko.", status: :forbidden unless current_admin.owner?
    end
end
