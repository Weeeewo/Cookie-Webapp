class Admin::SessionsController < ApplicationController
  include AdminAuthentication
  layout "admin"
  rate_limit to: 5, within: 15.minutes, only: :create,
             with: -> { redirect_to admin_login_path, alert: "Terlalu banyak percobaan. Coba lagi 15 menit lagi." }

  def new
    redirect_to admin_root_path if resume_session
  end

  def create
    admin = AdminUser.authenticate_by(email: params[:email].to_s.strip.downcase, password: params[:password].to_s)
    if admin&.active?
      admin.update_column(:last_login_at, Time.current)
      start_new_session_for(admin)
      redirect_to admin_root_path
    else
      flash.now[:alert] = "Email atau kata sandi salah."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    resume_session
    terminate_session
    redirect_to admin_login_path, status: :see_other
  end
end
