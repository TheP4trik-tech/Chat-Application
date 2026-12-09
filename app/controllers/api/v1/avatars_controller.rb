module Api
  module V1
    # /api/v1/users/:user_id/avatar: only your own avatar can be changed
    class AvatarsController < BaseController
      before_action :require_own_account

      def update
        file = params[:avatar]
        unless file.is_a?(ActionDispatch::Http::UploadedFile)
          return render json: { errors: [ "Please choose an image to upload" ] }, status: :unprocessable_content
        end
        # Active Storage trusts the browser's declared type when the bytes look like plain text,
        # so "evil.png" full of <script> would pass the model check. Sniff the bytes only.
        unless Marcel::MimeType.for(Pathname.new(file.path)).in?(User::AVATAR_CONTENT_TYPES)
          return render json: { errors: [ User::AVATAR_TYPE_ERROR ] }, status: :unprocessable_content
        end

        # Assign + save (not attach): the file is only stored when validation passes,
        # and an invalid upload leaves the previous avatar untouched
        current_user.avatar = file
        if current_user.save
          render json: { user: current_user.public_attributes }
        else
          render json: { errors: current_user.errors.full_messages }, status: :unprocessable_content
        end
      end

      def destroy
        current_user.avatar.purge if current_user.avatar.attached?
        render json: { user: current_user.public_attributes }
      end

      private

      def require_own_account
        return if current_user.id == params[:user_id].to_i

        render json: { errors: [ "You can only change your own avatar" ] }, status: :forbidden
      end
    end
  end
end
