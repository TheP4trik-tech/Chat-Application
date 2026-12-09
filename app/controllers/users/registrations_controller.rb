class Users::RegistrationsController < Devise::RegistrationsController
  respond_to :json

  before_action :configure_sign_up_params, only: [ :create ]

  private

  # Devise's sign_up stores the new user in the session cookie, which the API would then
  # accept without a JWT. The token still goes out in the Authorization header.
  def sign_up(resource_name, resource)
    sign_in(resource_name, resource, store: false)
  end

  def configure_sign_up_params
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :first_name, :last_name ])
  end

  ## by default devise would send json with all user rows, this prevents it from happening
  def respond_with(resource, _opts = {})
    if resource.persisted?
      render json: { user: resource.public_attributes }, status: :created
    else
      render json: { errors: resource.errors.full_messages }, status: :unprocessable_content
    end
  end
end
