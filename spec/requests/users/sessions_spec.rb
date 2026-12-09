require "rails_helper"

RSpec.describe "Users::Sessions", type: :request do
  let(:user) { create(:user, first_name: "Ada", last_name: "Lovelace") }
  # The frontend (AuthPage.jsx) sends this; Devise only answers failed logins with JSON when it's present.
  let(:json_headers) { { "Accept" => "application/json" } }

  def login(email: user.email, password: user.password)
    post "/api/v1/login", params: { user: { email: email, password: password } }, headers: json_headers
  end

  describe "POST /api/v1/login" do
    context "with valid credentials" do
      it "returns a Bearer JWT in the Authorization header" do
        login

        expect(response).to have_http_status(:ok)
        expect(response.headers["Authorization"]).to match(/\ABearer \S+\z/)
      end

      it "returns only the public user fields in the body" do
        login

        expect(response.parsed_body).to eq(
          "user" => { "id" => user.id, "first_name" => "Ada", "last_name" => "Lovelace", "avatar_url" => nil }
        )
      end

      it "returns a token that works on a protected route" do
        login
        token = response.headers["Authorization"]

        get "/api/v1/users", headers: { "Authorization" => token }
        expect(response).to have_http_status(:ok)
      end

      it "puts the user's id and first_name into the token" do
        login
        payload = JWT.decode(response.headers["Authorization"].delete_prefix("Bearer "), nil, false).first

        expect(payload["sub"]).to eq(user.id.to_s)
        expect(payload["first_name"]).to eq("Ada")
      end

      it "accepts the email in a different case" do
        login(email: user.email.upcase)
        expect(response).to have_http_status(:ok)
      end
    end

    context "with invalid credentials" do
      it "returns 401, a JSON error and no token for the wrong password" do
        login(password: "wrong-password")

        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("error" => "Invalid email or password.")
        expect(response.headers["Authorization"]).to be_nil
      end

      it "returns 401, a JSON error and no token for a nonexistent email" do
        login(email: "nobody@example.com", password: "password123")

        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("error" => "Invalid email or password.")
        expect(response.headers["Authorization"]).to be_nil
      end

      it "returns 401 and no token when no credentials are sent" do
        post "/api/v1/login", headers: json_headers

        expect(response).to have_http_status(:unauthorized)
        expect(response.headers["Authorization"]).to be_nil
      end
    end
  end

  describe "DELETE /api/v1/logout" do
    it "returns 204 No Content" do
      delete "/api/v1/logout", headers: auth_headers_for(user)
      expect(response).to have_http_status(:no_content)
    end

    it "returns 204 even without a token" do
      delete "/api/v1/logout"
      expect(response).to have_http_status(:no_content)
    end

    it "revokes the token so it can't be reused" do
      headers = auth_headers_for(user)

      delete "/api/v1/logout", headers: headers
      get "/api/v1/users", headers: headers

      expect(response).to have_http_status(:unauthorized)
    end

    it "rotates the user's jti" do
      headers = auth_headers_for(user)

      expect { delete "/api/v1/logout", headers: headers }.to(change { user.reload.jti })
    end

    it "logs the user out on every device (one jti per user)" do
      phone = auth_headers_for(user)
      laptop = auth_headers_for(user)

      delete "/api/v1/logout", headers: phone
      get "/api/v1/users", headers: laptop

      expect(response).to have_http_status(:unauthorized)
    end

    it "does not affect other users' tokens" do
      other_user = create(:user)
      other_headers = auth_headers_for(other_user)

      delete "/api/v1/logout", headers: auth_headers_for(user)
      get "/api/v1/users", headers: other_headers

      expect(response).to have_http_status(:ok)
    end
  end

  describe "invalid tokens" do
    it "rejects a token after it expires (120 minutes)" do
      headers = auth_headers_for(user)

      travel 119.minutes do
        get "/api/v1/users", headers: headers
        expect(response).to have_http_status(:ok)
      end

      travel 121.minutes do
        get "/api/v1/users", headers: headers
        expect(response).to have_http_status(:unauthorized)
      end
    end

    it "rejects a malformed token" do
      get "/api/v1/users", headers: { "Authorization" => "Bearer not-a-real-token" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a token signed with a different secret" do
      user.reload # jti is assigned on create
      forged = JWT.encode(
        { sub: user.id.to_s, scp: "user", jti: user.jti, exp: 1.hour.from_now.to_i },
        "not-the-real-secret", "HS256"
      )

      get "/api/v1/users", headers: { "Authorization" => "Bearer #{forged}" }
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
