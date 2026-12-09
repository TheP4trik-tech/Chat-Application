require "rails_helper"

RSpec.describe "Api::V1::Chats", type: :request do
  let(:user) { create(:user) }

  describe "GET /api/v1/chats" do
    it "connects when authenticated" do
      get "/api/v1/chats", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
    end

    it "returns chats the user started or received, and no others" do
      started = create(:chat, sender: user)
      received = create(:chat, recipient: user)
      create(:chat)

      get "/api/v1/chats", headers: auth_headers_for(user)

      ids = response.parsed_body["chats"].map { |chat| chat["id"] }
      expect(ids).to contain_exactly(started.id, received.id)
    end

    it "returns the other participant as other_user, from either side of the chat" do
      alice = create(:user, first_name: "Alice")
      bob = create(:user, first_name: "Bob")
      create(:chat, sender: user, recipient: alice)
      create(:chat, sender: bob, recipient: user)

      get "/api/v1/chats", headers: auth_headers_for(user)

      other_users = response.parsed_body["chats"].map { |chat| chat["other_user"] }
      expect(other_users).to contain_exactly(
        { "id" => alice.id, "first_name" => "Alice", "last_name" => alice.last_name, "avatar_url" => nil },
        { "id" => bob.id, "first_name" => "Bob", "last_name" => bob.last_name, "avatar_url" => nil }
      )
    end

    it "returns the newest message as last_message (nil when there are none)" do
      chat = create(:chat, sender: user)
      empty_chat = create(:chat, recipient: user)
      create(:message, chat: chat, sender: user, content: "older", created_at: 1.hour.ago)
      create(:message, chat: chat, sender: chat.recipient, content: "newest")

      get "/api/v1/chats", headers: auth_headers_for(user)

      chats = response.parsed_body["chats"].index_by { |c| c["id"] }
      expect(chats[chat.id]["last_message"]).to include("content" => "newest", "sender_id" => chat.recipient_id)
      expect(chats[empty_chat.id]["last_message"]).to be_nil
    end

    it "sorts by newest activity: last message time, or chat creation time when empty" do
      old_chat_new_message = create(:chat, sender: user, created_at: 3.days.ago)
      create(:message, chat: old_chat_new_message, sender: user, created_at: 1.minute.ago)
      newer_empty_chat = create(:chat, recipient: user, created_at: 1.hour.ago)
      old_chat_old_message = create(:chat, sender: user, created_at: 2.days.ago)
      create(:message, chat: old_chat_old_message, sender: user, created_at: 1.day.ago)

      get "/api/v1/chats", headers: auth_headers_for(user)

      ids = response.parsed_body["chats"].map { |chat| chat["id"] }
      expect(ids).to eq([ old_chat_new_message.id, newer_empty_chat.id, old_chat_old_message.id ])
    end

    it "uses the same number of SQL queries no matter how many chats there are (no N+1)" do
      def count_queries
        count = 0
        counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
        count
      end

      def add_chat_with_message
        chat = create(:chat, sender: user)
        create(:message, chat: chat, sender: user)
      end

      headers = auth_headers_for(user)
      add_chat_with_message
      queries_for_one = count_queries { get "/api/v1/chats", headers: headers }

      3.times { add_chat_with_message }
      queries_for_four = count_queries { get "/api/v1/chats", headers: headers }

      expect(response.parsed_body["chats"].size).to eq(4)
      expect(queries_for_four).to eq(queries_for_one)
    end
  end

  describe "GET /api/v1/chats/:id" do
    it "returns the chat when the user is a participant" do
      chat = create(:chat, sender: user)

      get "/api/v1/chats/#{chat.id}", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for a chat the user is not part of" do
      other_chat = create(:chat)

      get "/api/v1/chats/#{other_chat.id}", headers: auth_headers_for(user)

      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for a nonexistent chat" do
      get "/api/v1/chats/0", headers: auth_headers_for(user)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /api/v1/chats" do
    it "creates a chat with the current user as sender" do
      recipient = create(:user)

      expect {
        post "/api/v1/chats", params: { recipient_id: recipient.id }, headers: auth_headers_for(user)
      }.to change(Chat, :count).by(1)

      expect(response).to have_http_status(:created)
      chat = Chat.find(response.parsed_body["chat"]["id"])
      expect(chat.sender).to eq(user)
      expect(chat.recipient).to eq(recipient)
    end

    it "ignores a sender_id param (cannot create chats on someone else's behalf)" do
      someone_else = create(:user)
      recipient = create(:user)

      post "/api/v1/chats", params: { recipient_id: recipient.id, sender_id: someone_else.id },
                            headers: auth_headers_for(user)

      expect(Chat.find(response.parsed_body["chat"]["id"]).sender).to eq(user)
    end

    it "returns 422 when starting a chat with yourself" do
      post "/api/v1/chats", params: { recipient_id: user.id }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns the existing chat instead of creating a duplicate" do
      recipient = create(:user)
      existing = create(:chat, sender: recipient, recipient: user)

      expect {
        post "/api/v1/chats", params: { recipient_id: recipient.id }, headers: auth_headers_for(user)
      }.not_to change(Chat, :count)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["chat"]["id"]).to eq(existing.id)
    end

    it "returns 422 for a nonexistent recipient" do
      post "/api/v1/chats", params: { recipient_id: 0 }, headers: auth_headers_for(user)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
