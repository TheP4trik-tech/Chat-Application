module AuthHelpers
  def auth_headers_for(user)
    post "/api/v1/login", params: { user: { email: user.email, password: user.password } }
    token = response.headers["Authorization"]
    raise "auth_headers_for: login failed for #{user.email} (status #{response.status})" if token.blank?

    { "Authorization" => token }
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
