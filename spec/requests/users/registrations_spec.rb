require "rails_helper"

RSpec.describe "Users::Registrations", type: :request do
  let(:json_headers) { { "Accept" => "application/json" } }
  let(:valid_params) do
    { email: "new@example.com", password: "password123", first_name: "Ada", last_name: "Lovelace" }
  end

  def signup(**overrides)
    post "/api/v1/signup", params: { user: valid_params.merge(overrides) }, headers: json_headers
  end

  describe "POST /api/v1/signup" do
    context "with valid params" do
      it "returns 201 and a Bearer JWT in the Authorization header" do
        signup

        expect(response).to have_http_status(:created)
        expect(response.headers["Authorization"]).to match(/\ABearer \S+\z/)
      end

      it "creates the user with the submitted names" do
        expect { signup }.to change(User, :count).by(1)

        user = User.find_by!(email: "new@example.com")
        expect(user.first_name).to eq("Ada")
        expect(user.last_name).to eq("Lovelace")
      end

      it "returns only the public user fields in the body" do
        signup
        user = User.find_by!(email: "new@example.com")

        expect(response.parsed_body).to eq(
          "user" => { "id" => user.id, "first_name" => "Ada", "last_name" => "Lovelace", "avatar_url" => nil }
        )
      end

      it "returns a token that works on a protected route" do
        signup

        get "/api/v1/users", headers: { "Authorization" => response.headers["Authorization"] }
        expect(response).to have_http_status(:ok)
      end

      it "saves the email lowercased and without surrounding spaces" do
        signup(email: "  NEW@Example.com ")

        expect(response).to have_http_status(:created)
        expect(User.exists?(email: "new@example.com")).to be(true)
      end

      # (jti isn't tested here: JTIMatcher overwrites it on create even if it were permitted.)
      it "ignores fields that are not permitted (id)" do
        signup(id: 999_999)
        user = User.find_by!(email: "new@example.com")

        expect(user.id).not_to eq(999_999)
      end
    end

    context "with invalid params" do
      # Every failed signup: 422, the error message in { "errors": [...] }, no token, no user created.
      shared_examples "a rejected signup" do |expected_error|
        it "returns 422 with \"#{expected_error}\", no token, and creates no user" do
          expect { make_request }.not_to change(User, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body["errors"]).to include(expected_error)
          expect(response.headers["Authorization"]).to be_nil
        end
      end

      context "when email is blank" do
        let(:make_request) { signup(email: "") }
        it_behaves_like "a rejected signup", "Email can't be blank"
      end

      context "when email has an invalid format" do
        let(:make_request) { signup(email: "not-an-email") }
        it_behaves_like "a rejected signup", "Email is invalid"
      end

      context "when email is already taken" do
        before { create(:user, email: "taken@example.com") }
        let(:make_request) { signup(email: "taken@example.com") }
        it_behaves_like "a rejected signup", "Email has already been taken"
      end

      context "when email is taken in a different case" do
        before { create(:user, email: "taken@example.com") }
        let(:make_request) { signup(email: "TAKEN@example.com") }
        it_behaves_like "a rejected signup", "Email has already been taken"
      end

      context "when password is blank" do
        let(:make_request) { signup(password: "") }
        it_behaves_like "a rejected signup", "Password can't be blank"
      end

      context "when password is shorter than 6 characters" do
        let(:make_request) { signup(password: "12345") }
        it_behaves_like "a rejected signup", "Password is too short (minimum is 6 characters)"
      end

      context "when first_name is blank" do
        let(:make_request) { signup(first_name: "") }
        it_behaves_like "a rejected signup", "First name can't be blank"
      end

      context "when last_name is blank" do
        let(:make_request) { signup(last_name: "") }
        it_behaves_like "a rejected signup", "Last name can't be blank"
      end

      context "when no user params are sent" do
        let(:make_request) { post "/api/v1/signup", headers: json_headers }
        it_behaves_like "a rejected signup", "Email can't be blank"
      end
    end
  end

  # devise_for would normally also create these; they are skipped in config/routes.rb
  # because DELETE deleted the account with only a token (no password check).
  describe "Devise's other registration routes" do
    let(:user) { create(:user) }

    it "DELETE /api/v1/signup does not exist and does not delete the account" do
      delete "/api/v1/signup", headers: auth_headers_for(user).merge(json_headers)

      expect(response).to have_http_status(:not_found)
      expect(User.exists?(user.id)).to be(true)
    end

    it "PATCH /api/v1/signup does not exist and does not change the account" do
      patch "/api/v1/signup", params: { user: { first_name: "Changed" } },
                              headers: auth_headers_for(user).merge(json_headers)

      expect(response).to have_http_status(:not_found)
      expect(user.reload.first_name).not_to eq("Changed")
    end
  end
end
