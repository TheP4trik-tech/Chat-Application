module Web
  # Base for the ERB desktop frontend. ActionController::Base (not ::API like the JSON
  # controllers): views, layouts, flash, CSRF protection.
  #
  # Login is our own session[:user_id], not Devise's Warden session, so the API can never
  # pick it up (the API reads only the JWT; spec/requests/api/v1/session_cookie_spec.rb).
  class BaseController < ActionController::Base
    protect_from_forgery with: :exception

    layout "application"

    before_action :require_login

    # A chat you aren't in looks exactly like one that doesn't exist
    rescue_from ActiveRecord::RecordNotFound do
      render file: Rails.public_path.join("404.html"), status: :not_found, layout: false
    end

    helper_method :current_user

    private

    # The session also keeps the user's jti. It changes on API logout and password change
    # (User.revoke_jwt), which then ends ERB sessions too, like it ends every JWT.
    def current_user
      return @current_user if defined?(@current_user)

      @current_user = session[:user_id] && User.find_by(id: session[:user_id], jti: session[:user_jti])
    end

    def require_login
      return if current_user

      reset_session
      redirect_to login_path, alert: "Please log in first."
    end

    def log_in(user)
      reset_session # new session id on login (no session fixation)
      session[:user_id] = user.id
      session[:user_jti] = user.jti
    end

    # Same rule as the API: only the chat's two participants see it, everyone else gets 404
    def find_chat(id)
      chat = Chat.find_by(id: id)
      raise ActiveRecord::RecordNotFound, "Chat not found" unless chat&.users&.include?(current_user)

      chat
    end
  end
end
