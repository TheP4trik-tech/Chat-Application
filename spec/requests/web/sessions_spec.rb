require "rails_helper"

RSpec.describe "Web sessions (ERB desktop login)", type: :request do
  let!(:user) { create(:user, email: "ann@example.com") }

  describe "GET /login" do
    it "shows the login form" do
      get "/login"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('action="/login"')
    end

    it "sends an already logged-in user to the main room" do
      web_login(user)
      get "/login"
      expect(response).to redirect_to("/room")
    end
  end

  describe "POST /login" do
    it "logs in with the right password and lands in the main room" do
      post "/login", params: { email: user.email, password: "password123" }
      expect(response).to redirect_to("/room")
      expect(response).to have_http_status(:see_other)

      get "/room"
      expect(response).to have_http_status(:ok)
    end

    it "ignores case and spaces around the email" do
      post "/login", params: { email: "  ANN@example.com ", password: "password123" }
      expect(response).to redirect_to("/room")
    end

    it "rejects a wrong password with 422 and stays logged out" do
      post "/login", params: { email: user.email, password: "wrong-password" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Invalid email or password")

      get "/room"
      expect(response).to redirect_to("/login")
    end

    it "rejects an unknown email the same way" do
      post "/login", params: { email: "nobody@example.com", password: "password123" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Invalid email or password")
    end

    it "does not hand out a JWT" do
      post "/login", params: { email: user.email, password: "password123" }
      expect(response.headers["Authorization"]).to be_nil
    end
  end

  describe "DELETE /logout" do
    it "ends the session" do
      web_login(user)
      delete "/logout"
      expect(response).to redirect_to("/login")

      get "/room"
      expect(response).to redirect_to("/login")
    end
  end

  describe "revocation" do
    # Same rule as JWTs: API logout and password change rotate jti and end every session
    it "ends the ERB session when the user's jti is rotated" do
      web_login(user)
      User.revoke_jwt(nil, user)

      get "/room"
      expect(response).to redirect_to("/login")
    end

    it "ends the session of a deleted user" do
      web_login(user)
      user.destroy!

      get "/room"
      expect(response).to redirect_to("/login")
    end
  end

  describe "CSRF protection" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "rejects a form post without the authenticity token" do
      post "/login", params: { email: user.email, password: "password123" }
      expect(response).to have_http_status(:unprocessable_content)

      get "/room"
      expect(response).to redirect_to("/login")
    end
  end
end
