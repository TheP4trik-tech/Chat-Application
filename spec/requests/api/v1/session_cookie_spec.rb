require "rails_helper"

# The API authenticates with the JWT only. A session cookie (from the ERB login, or one that
# Devise might write on API login/signup) must never be enough: the API has no CSRF protection,
# so accepting cookies would let other sites act as the user.
RSpec.describe "API ignores session cookies", type: :request do
  let(:user) { create(:user) }

  it "returns 401 after an API login when only the cookie is sent back" do
    post "/api/v1/login", params: { user: { email: user.email, password: user.password } }
    expect(response).to have_http_status(:ok)

    get "/api/v1/chats" # the integration session re-sends any cookie it received
    expect(response).to have_http_status(:unauthorized)
  end

  it "returns 401 after an API signup when only the cookie is sent back" do
    post "/api/v1/signup", params: { user: { email: "new@example.com", password: "password123",
                                             first_name: "New", last_name: "User" } }
    expect(response).to have_http_status(:created)

    get "/api/v1/chats"
    expect(response).to have_http_status(:unauthorized)
  end

  it "returns 401 for a request with only the ERB session cookie and no JWT" do
    post "/login", params: { email: user.email, password: user.password }
    expect(response).to redirect_to("/room")

    get "/api/v1/chats"
    expect(response).to have_http_status(:unauthorized)
  end
end
