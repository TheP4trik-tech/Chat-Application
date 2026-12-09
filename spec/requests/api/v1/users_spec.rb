require "rails_helper"

RSpec.describe "Api::V1::Users", type: :request do
  let(:user) { create(:user) }

  describe "GET /api/v1/users/:id" do
    it "connects when authenticated" do
      get "/api/v1/users/#{user.id}", headers: auth_headers_for(user)
      expect(response).to have_http_status(:ok)
    end
    it "returns your own profile including your email" do
      get "/api/v1/users/#{user.id}", headers: auth_headers_for(user)

      expect(response.parsed_body["user"]).to include("id" => user.id, "email" => user.email)
    end

    it "does not reveal another user's email" do
      other_user = create(:user)

      get "/api/v1/users/#{other_user.id}", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["user"]["id"]).to eq(other_user.id)
      expect(response.parsed_body["user"]).not_to have_key("email")
    end

    it "does not let PATCH change the email (only names are permitted)" do
      patch "/api/v1/users/#{user.id}", params: { user: { first_name: "New", email: "hijack@example.com" } },
                                        headers: auth_headers_for(user)

      expect(user.reload.email).not_to eq("hijack@example.com")
      expect(user.first_name).to eq("New")
    end
    it "updates the user" do
      patch "/api/v1/users/#{user.id}", params: { user: { first_name: "new name" } }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
      expect(user.reload.first_name).to eq("new name")
    end

    it "returns 404 for a nonexistent user" do
      get "/api/v1/users/0", headers: auth_headers_for(user)

      expect(response).to have_http_status(:not_found)
    end

    it "forbids updating another user's account" do
      other_user = create(:user)

      patch "/api/v1/users/#{other_user.id}", params: { user: { first_name: "hijacked" } }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:forbidden)
      expect(other_user.reload.first_name).not_to eq("hijacked")
    end

    it "returns 422 for invalid update params" do
      patch "/api/v1/users/#{user.id}", params: { user: { first_name: "" } }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "PATCH /api/v1/users/:id (password change)" do
    def change_password(current_password:, headers:)
      patch "/api/v1/users/#{user.id}",
            params: { user: { current_password: current_password, password: "newpass123", password_confirmation: "newpass123" } },
            headers: headers
    end

    it "changes the password and revokes existing tokens" do
      old_headers = auth_headers_for(user)

      change_password(current_password: "password123", headers: old_headers)
      expect(response).to have_http_status(:ok)
      expect(user.reload.valid_password?("newpass123")).to be(true)

      get "/api/v1/chats", headers: old_headers
      expect(response).to have_http_status(:unauthorized)
    end

    it "keeps the password and existing tokens when the current password is wrong" do
      old_headers = auth_headers_for(user)

      change_password(current_password: "wrong-password", headers: old_headers)
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.valid_password?("password123")).to be(true)

      get "/api/v1/chats", headers: old_headers
      expect(response).to have_http_status(:ok)
    end
  end

  describe "DELETE /api/v1/users/:id" do
    it "deletes the account when the password is correct" do
      user # create before counting
      expect {
        delete "/api/v1/users/#{user.id}", params: { password: "password123" }, headers: auth_headers_for(user)
      }.to change(User, :count).by(-1)

      expect(response).to have_http_status(:no_content)
    end

    it "also deletes the user's chats and messages" do
      chat = create(:chat, sender: user)
      create(:message, chat: chat, sender: user)

      delete "/api/v1/users/#{user.id}", params: { password: "password123" }, headers: auth_headers_for(user)

      expect(Chat.exists?(chat.id)).to be(false)
      expect(Message.where(chat_id: chat.id)).to be_empty
    end

    it "also deletes the user's room messages, but keeps other users' ones" do
      mine = create(:message, chat: nil, room: Room.main, sender: user)
      theirs = create(:message, chat: nil, room: Room.main, sender: create(:user))

      delete "/api/v1/users/#{user.id}", params: { password: "password123" }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:no_content)
      expect(Message.exists?(mine.id)).to be(false)
      expect(Message.exists?(theirs.id)).to be(true)
    end

    it "returns 422 and keeps the account when the password is wrong" do
      delete "/api/v1/users/#{user.id}", params: { password: "wrong-password" }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(User.exists?(user.id)).to be(true)
    end

    it "returns 422 and keeps the account when the password is missing" do
      delete "/api/v1/users/#{user.id}", headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(User.exists?(user.id)).to be(true)
    end

    it "forbids deleting another user's account" do
      other_user = create(:user)

      delete "/api/v1/users/#{other_user.id}", params: { password: "password123" }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:forbidden)
      expect(User.exists?(other_user.id)).to be(true)
    end
  end

  describe "GET /api/v1/users" do
    it "connects when authenticated" do
      get "/api/v1/users", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
    end
    it "returns every other user, but not the one making the request" do
      user2 = create(:user)
      user3 = create(:user)

      get "/api/v1/users", headers: auth_headers_for(user)

      ids = response.parsed_body["users"].map { |u| u["id"] }
      expect(ids).to contain_exactly(user2.id, user3.id)
    end

    it "does not reveal anyone's email" do
      create(:user)

      get "/api/v1/users", headers: auth_headers_for(user)

      expect(response.parsed_body["users"]).to all(satisfy { |u| !u.key?("email") })
    end
  end
end
