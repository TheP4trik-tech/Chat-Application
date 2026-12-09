require "rails_helper"

RSpec.describe "Api::V1::Avatars", type: :request do
  let(:user) { create(:user) }
  let(:path) { "/api/v1/users/#{user.id}/avatar" }

  describe "PUT /api/v1/users/:user_id/avatar" do
    it "requires login" do
      put path, params: { avatar: avatar_upload }
      expect(response).to have_http_status(:unauthorized)
    end

    it "stores the avatar and returns its url" do
      put path, params: { avatar: avatar_upload }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
      expect(user.reload.avatar).to be_attached
      expect(response.parsed_body["user"]["avatar_url"]).to eq(user.avatar_url)
      expect(user.avatar_url).to start_with("/rails/active_storage/")
    end

    it "replaces an existing avatar" do
      user.update!(avatar: avatar_upload)
      old_blob_id = user.avatar.blob.id

      put path, params: { avatar: avatar_upload }, headers: auth_headers_for(user)

      expect(user.reload.avatar.blob.id).not_to eq(old_blob_id)
    end

    it "rejects a file that only claims to be an image, and keeps the old avatar" do
      user.update!(avatar: avatar_upload)
      old_blob_id = user.avatar.blob.id

      put path, params: { avatar: fake_png_upload }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("Avatar must be a PNG, JPEG, WebP or GIF image")
      expect(user.reload.avatar.blob.id).to eq(old_blob_id)
    end

    it "rejects images over 2 MB" do
      put path, params: { avatar: oversized_png_upload }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("Avatar must be smaller than 2 MB")
      expect(user.reload.avatar).not_to be_attached
    end

    it "returns 422 when no file is sent" do
      put path, params: {}, headers: auth_headers_for(user)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "forbids changing someone else's avatar" do
      other = create(:user)

      put "/api/v1/users/#{other.id}/avatar", params: { avatar: avatar_upload }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:forbidden)
      expect(other.reload.avatar).not_to be_attached
    end
  end

  describe "DELETE /api/v1/users/:user_id/avatar" do
    it "removes the avatar so the frontend falls back to initials" do
      user.update!(avatar: avatar_upload)

      delete path, headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["user"]["avatar_url"]).to be_nil
      expect(user.reload.avatar).not_to be_attached
    end

    it "is fine when there is no avatar" do
      delete path, headers: auth_headers_for(user)
      expect(response).to have_http_status(:ok)
    end

    it "forbids removing someone else's avatar" do
      other = create(:user)
      other.update!(avatar: avatar_upload)

      delete "/api/v1/users/#{other.id}/avatar", headers: auth_headers_for(user)

      expect(response).to have_http_status(:forbidden)
      expect(other.reload.avatar).to be_attached
    end
  end

  describe "avatar_url in other responses" do
    let(:author) { create(:user).tap { |u| u.update!(avatar: avatar_upload) } }

    it "is in the users list" do
      author
      get "/api/v1/users", headers: auth_headers_for(user)

      listed = response.parsed_body["users"].find { |u| u["id"] == author.id }
      expect(listed["avatar_url"]).to eq(author.avatar_url)
    end

    it "is on room message senders" do
      create(:message, chat: nil, room: Room.main, sender: author)
      get "/api/v1/rooms/#{Room.main.id}/messages", headers: auth_headers_for(user)

      expect(response.parsed_body["messages"].first["sender"]["avatar_url"]).to eq(author.avatar_url)
    end

    it "is on the other user of a chat" do
      create(:chat, sender: user, recipient: author)
      get "/api/v1/chats", headers: auth_headers_for(user)

      expect(response.parsed_body["chats"].first["other_user"]["avatar_url"]).to eq(author.avatar_url)
    end

    it "is in the login response" do
      author
      post "/api/v1/login", params: { user: { email: author.email, password: "password123" } }, as: :json

      expect(response.parsed_body["user"]["avatar_url"]).to eq(author.avatar_url)
    end
  end
end
