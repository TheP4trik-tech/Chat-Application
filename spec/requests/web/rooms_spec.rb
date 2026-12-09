require "rails_helper"

RSpec.describe "Web rooms", type: :request do
  let(:user) { create(:user, first_name: "Ann") }
  let(:other) { create(:user, first_name: "Bob", last_name: "Builder") }

  it "requires login to read the main room" do
    get "/room"
    expect(response).to redirect_to("/login")
  end

  it "shows the main room's messages with sender names" do
    create(:message, room: Room.main, chat: nil, sender: other, content: "Hello everyone")
    web_login(user)

    get "/room"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Hello everyone", "Bob Builder")
  end

  it "shows the reader's own delivery time, not anyone else's" do
    message = create(:message, room: Room.main, chat: nil, sender: other)
    MessageReceipt.record(message_id: message.id, user_id: user.id, delivered_at: Time.utc(2026, 12, 10, 14, 5, 9))
    MessageReceipt.record(message_id: message.id, user_id: other.id, delivered_at: Time.utc(2026, 12, 10, 9, 0, 0))
    web_login(user)

    get "/room"
    delivered = Nokogiri::HTML(response.body).css("#message_#{message.id} time[data-slot=delivered]")
    expect(delivered.map { |time| time["datetime"] }).to eq([ "2026-12-10T14:05:09.000Z" ])
  end

  it "escapes message content (no HTML from other users)" do
    create(:message, room: Room.main, chat: nil, sender: other, content: "<script>alert(1)</script>")
    web_login(user)

    get "/room"
    expect(response.body).not_to include("<script>alert(1)</script>")
    expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
  end

  it "posts a message to the room" do
    web_login(user)
    room = Room.main

    expect { post "/rooms/#{room.id}/messages", params: { message: { content: "Hi from desktop" } } }
      .to change { room.messages.count }.by(1)
    expect(room.messages.last).to have_attributes(sender_id: user.id, content: "Hi from desktop")
    expect(response).to redirect_to("/room")
  end

  it "publishes the posted message to RabbitMQ like the API" do
    publisher = instance_double(RabbitmqPublisher, publish: nil)
    allow(RabbitmqPublisher).to receive(:new).and_return(publisher)
    web_login(user)

    post "/rooms/#{Room.main.id}/messages", params: { message: { content: "Live?" } }
    expect(RabbitmqPublisher).to have_received(:new)
      .with(hash_including(routing_keys: [ "room.#{Room.main.id}" ]))
  end

  it "does not save an empty message and says why" do
    web_login(user)

    expect { post "/rooms/#{Room.main.id}/messages", params: { message: { content: "" } } }
      .not_to change(Message, :count)
    follow_redirect!
    expect(response.body).to include("Content can&#39;t be blank")
  end

  it "does not let a logged-out visitor post" do
    expect { post "/rooms/#{Room.main.id}/messages", params: { message: { content: "anon" } } }
      .not_to change(Message, :count)
    expect(response).to redirect_to("/login")
  end
end
