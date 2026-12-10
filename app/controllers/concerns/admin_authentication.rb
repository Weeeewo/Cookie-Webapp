# The Rails 8 authentication generator's concern, adapted to AdminUser and the /admin area.
module AdminAuthentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_admin
  end

  private
    def current_admin = Current.admin_user

    def require_admin
      resume_session || redirect_to(admin_login_path)
    end

    def resume_session
      Current.session ||= find_session_by_cookie
    end

    def find_session_by_cookie
      session = Session.find_by(id: cookies.signed[:admin_session_id]) if cookies.signed[:admin_session_id]
      return session if session&.admin_user&.active?
      session&.destroy
      nil
    end

    def start_new_session_for(admin_user)
      admin_user.sessions.create!(user_agent: request.user_agent.to_s.truncate(500), ip_address: request.remote_ip).tap do |session|
        Current.session = session
        cookies.signed.permanent[:admin_session_id] = { value: session.id, httponly: true, same_site: :lax, secure: Rails.env.production? }
      end
    end

    def terminate_session
      Current.session&.destroy
      cookies.delete(:admin_session_id)
    end
end
