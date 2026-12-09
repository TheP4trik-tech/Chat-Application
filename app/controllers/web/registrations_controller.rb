module Web
  class RegistrationsController < BaseController
    skip_before_action :require_login

    def new
      return redirect_to main_room_path if current_user

      @user = User.new
    end

    def create
      @user = User.new(params.require(:user).permit(:first_name, :last_name, :email, :password, :password_confirmation))
      if @user.save
        log_in(@user.reload) # reload: JTIMatcher sets jti on create
        redirect_to main_room_path, notice: "Welcome, #{@user.first_name}!", status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end
  end
end
