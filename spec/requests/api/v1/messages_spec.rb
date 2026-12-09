require "rails_helper"

RSpec.describe "Api::V1::Messages", type: :request do
  let(:user) { create(:user) }
  let(:chat) { create(:chat, sender: user) }

  describe "GET /api/v1/chats/:chat_id/messages" do
    it "connects when authenticated" do
      get "/api/v1/chats/#{chat.id}/messages", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
    end

    it "returns messages in creation order" do
      older = create(:message, chat: chat, sender: user, content: "first", created_at: 1.hour.ago)
      newer = create(:message, chat: chat, sender: user, content: "second")

      get "/api/v1/chats/#{chat.id}/messages", headers: auth_headers_for(user)

      body = JSON.parse(response.body)
      ids = body["messages"].map { |message| message["id"] }
      expect(ids).to eq([ older.id, newer.id ])
    end

    it "returns queued_at and only the current user's own delivery time" do
      message = create(:message, chat: chat, sender: chat.recipient)
      queued_at = 3.minutes.ago.floor(3)
      delivered_at = 1.minute.ago.floor(3)
      message.update_column(:queued_at, queued_at)
      MessageReceipt.record(message_id: message.id, user_id: user.id, delivered_at: delivered_at)
      MessageReceipt.record(message_id: message.id, user_id: chat.recipient_id, delivered_at: Time.current)

      get "/api/v1/chats/#{chat.id}/messages", headers: auth_headers_for(user)

      json = response.parsed_body["messages"].sole
      expect(Time.iso8601(json["queued_at"])).to eq(queued_at)
      expect(Time.iso8601(json["delivered_at"])).to eq(delivered_at)
    end

    it "returns null times for a message never queued or delivered" do
      create(:message, chat: chat, sender: user).update_column(:queued_at, nil) # publishing failed

      get "/api/v1/chats/#{chat.id}/messages", headers: auth_headers_for(user)

      expect(response.parsed_body["messages"].sole).to include("queued_at" => nil, "delivered_at" => nil)
    end

    it "returns only this chat's messages" do
      mine = create(:message, chat: chat, sender: user)
      other_chat = create(:chat, sender: user)
      create(:message, chat: other_chat, sender: user)

      get "/api/v1/chats/#{chat.id}/messages", headers: auth_headers_for(user)

      ids = response.parsed_body["messages"].map { |message| message["id"] }
      expect(ids).to eq([ mine.id ])
    end

    it "returns 404 for a chat the user is not part of" do
      other_chat = create(:chat)

      get "/api/v1/chats/#{other_chat.id}/messages", headers: auth_headers_for(user)

      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for a nonexistent chat" do
      get "/api/v1/chats/0/messages", headers: auth_headers_for(user)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /api/v1/chats/:chat_id/messages" do
    it "saves the message with the current user as sender and returns it" do
      expect {
        post "/api/v1/chats/#{chat.id}/messages", params: { content: "hello" }, headers: auth_headers_for(user)
      }.to change(chat.messages, :count).by(1)

      expect(response).to have_http_status(:created)
      message = chat.messages.last
      expect(message.sender).to eq(user)
      expect(message.content).to eq("hello")
      expect(response.parsed_body["message"]).to include(
        "id" => message.id, "chat_id" => chat.id, "sender_id" => user.id, "content" => "hello"
      )
    end

    it "ignores a sender_id param (cannot send as the other participant)" do
      post "/api/v1/chats/#{chat.id}/messages", params: { content: "hello", sender_id: chat.recipient_id },
                                                headers: auth_headers_for(user)

      expect(chat.messages.last.sender).to eq(user)
    end

    it "returns 422 for blank content" do
      post "/api/v1/chats/#{chat.id}/messages", params: { content: "" }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 404 and saves nothing for a chat the user is not part of" do
      other_chat = create(:chat)
      headers = auth_headers_for(user)

      expect {
        post "/api/v1/chats/#{other_chat.id}/messages", params: { content: "hello" }, headers: headers
      }.not_to change(Message, :count)

      expect(response).to have_http_status(:not_found)
    end
  end
end
