module Web
  class SessionsController < BaseController
    skip_before_action :require_login, only: [ :new, :create ]

    def new
      redirect_to main_room_path if current_user
    end

    def create
      user = User.find_by(email: params[:email].to_s.downcase.strip)
      if user&.valid_password?(params[:password].to_s)
        log_in(user)
        redirect_to main_room_path, status: :see_other
      else
        flash.now[:alert] = "Invalid email or password."
        render :new, status: :unprocessable_content
      end
    end

    def destroy
      reset_session
      redirect_to login_path, notice: "You have been logged out.", status: :see_other
    end
  end
end
