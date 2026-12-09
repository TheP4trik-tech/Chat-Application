require "rails_helper"

RSpec.describe ChatChannel, type: :channel do
  let(:sender) { create(:user) }
  let(:recipient) { create(:user) }
  let(:chat) { create(:chat, sender: sender, recipient: recipient) }

  it "lets the chat's sender subscribe and streams that chat" do
    stub_connection current_user: sender
    subscribe room_id: chat.id

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("chat_#{chat.id}")
  end

  it "lets the chat's recipient subscribe and streams that chat" do
    stub_connection current_user: recipient
    subscribe room_id: chat.id

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("chat_#{chat.id}")
  end

  it "rejects a user who is not in the chat" do
    stub_connection current_user: create(:user)
    subscribe room_id: chat.id

    expect(subscription).to be_rejected
    expect(subscription.streams).to be_empty
  end

  it "rejects a chat that does not exist" do
    stub_connection current_user: sender
    subscribe room_id: 0

    expect(subscription).to be_rejected
    expect(subscription.streams).to be_empty
  end

  it "rejects a subscription without a room_id" do
    stub_connection current_user: sender
    subscribe

    expect(subscription).to be_rejected
  end

  it "streams by the chat's real id, not the raw param" do
    stub_connection current_user: sender
    subscribe room_id: "#{chat.id}abc"

    expect(subscription).to have_stream_from("chat_#{chat.id}")
    expect(subscription.streams).not_to include("chat_#{chat.id}abc")
  end
end
