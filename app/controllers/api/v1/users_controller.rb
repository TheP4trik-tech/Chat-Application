module Api
  module V1
    class UsersController < BaseController
      def index
        users = User.where.not(id: current_user.id)
        render json: { users: users.map { |user| user_json(user) } }
      end

      def show
        user = User.find(params[:id])
        render json: { user: user_json(user, include_email: user == current_user) }
      rescue ActiveRecord::RecordNotFound
        render json: { errors: [ "User not found" ] }, status: :not_found
      end

      def update
        unless current_user.id == params[:id].to_i
          return render json: { errors: [ "You can only update your own account" ] }, status: :forbidden
        end
        if update_with_password_params[:password].present?
          if current_user.update_with_password(update_with_password_params)
            render json: { user: user_json(current_user, include_email: true) }
          else
            render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
          end

        else
          if current_user.update(user_params)
          render json: { user: user_json(current_user, include_email: true) }
          else
          render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
          end
        end
        end

      # Deleting an account requires typing your own email as confirmation
      def destroy
        unless current_user.id == params[:id].to_i
          return render json: { errors: [ "You can only delete your own account" ] }, status: :forbidden
        end
        unless params[:email].to_s.strip.casecmp?(current_user.email)
          return render json: { errors: [ "Email does not match your account" ] }, status: :unprocessable_entity
        end

        current_user.destroy!
        head :no_content
      end

      private

      def update_with_password_params
        params.require(:user).permit(:current_password, :password, :password_confirmation)
      end

      def user_params
        params.require(:user).permit(:first_name, :last_name)
      end

      def user_json(user, include_email: false)
        json = { id: user.id, first_name: user.first_name, last_name: user.last_name, created_at: user.created_at }
        json[:email] = user.email if include_email
        json
      end
    end
  end
end
