require "rails_helper"

RSpec.describe "Api::V1::Rooms", type: :request do
  let(:user) { create(:user) }

  describe "GET /api/v1/rooms" do
    it "requires login" do
      get "/api/v1/rooms"
      expect(response).to have_http_status(:unauthorized)
    end

    it "lists rooms and always includes the main room" do
      lobby = create(:room, name: "Lobby")

      get "/api/v1/rooms", headers: auth_headers_for(user)

      rooms = response.parsed_body["rooms"]
      expect(rooms.map { |room| room["id"] }).to contain_exactly(Room.main.id, lobby.id)
      expect(rooms.find { |room| room["id"] == Room.main.id }["main"]).to be(true)
    end
  end

  describe "GET /api/v1/rooms/:id" do
    it "resolves 'main' to the main room" do
      get "/api/v1/rooms/main", headers: auth_headers_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["room"]["id"]).to eq(Room.main.id)
    end

    it "returns 404 for a missing room" do
      get "/api/v1/rooms/0", headers: auth_headers_for(user)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v1/rooms/:room_id/messages" do
    let(:room) { Room.main }

    it "requires login (only logged-in users can read the room)" do
      get "/api/v1/rooms/#{room.id}/messages"
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns the room's messages oldest first, with each sender's name, for any user" do
      author = create(:user, first_name: "Ada", last_name: "Lovelace")
      older = create(:message, chat: nil, room: room, sender: author, content: "first", created_at: 1.hour.ago)
      newer = create(:message, chat: nil, room: room, sender: author, content: "second")
      create(:message, chat: nil, room: create(:room), sender: author) # another room's message

      get "/api/v1/rooms/#{room.id}/messages", headers: auth_headers_for(user)

      messages = response.parsed_body["messages"]
      expect(messages.map { |message| message["id"] }).to eq([ older.id, newer.id ])
      expect(messages.first["sender"]).to eq("id" => author.id, "first_name" => "Ada", "last_name" => "Lovelace", "avatar_url" => nil)
    end

    it "returns each message's queued_at and the reader's own delivery time only" do
      author = create(:user)
      message = create(:message, chat: nil, room: room, sender: author)
      delivered_at = 1.minute.ago.floor(3)
      MessageReceipt.record(message_id: message.id, user_id: author.id, delivered_at: 2.minutes.ago)
      MessageReceipt.record(message_id: message.id, user_id: user.id, delivered_at: delivered_at)

      get "/api/v1/rooms/#{room.id}/messages", headers: auth_headers_for(user)

      json = response.parsed_body["messages"].sole
      expect(json).to have_key("queued_at")
      expect(Time.iso8601(json["delivered_at"])).to eq(delivered_at)
    end

    it "returns 404 for a missing room" do
      get "/api/v1/rooms/0/messages", headers: auth_headers_for(user)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /api/v1/rooms/:room_id/messages" do
    let(:room) { Room.main }

    it "requires login" do
      post "/api/v1/rooms/#{room.id}/messages", params: { content: "hi" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "lets any user post, with the sender taken from the token" do
      other = create(:user)

      post "/api/v1/rooms/#{room.id}/messages", params: { content: "hello room", sender_id: other.id },
                                                headers: auth_headers_for(user)

      expect(response).to have_http_status(:created)
      message = Message.find(response.parsed_body["message"]["id"])
      expect(message.room).to eq(room)
      expect(message.sender).to eq(user)
      expect(message.content).to eq("hello room")
    end

    it "returns 422 for blank content" do
      post "/api/v1/rooms/#{room.id}/messages", params: { content: "" }, headers: auth_headers_for(user)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 404 for a missing room" do
      post "/api/v1/rooms/0/messages", params: { content: "hi" }, headers: auth_headers_for(user)
      expect(response).to have_http_status(:not_found)
    end
  end
end
