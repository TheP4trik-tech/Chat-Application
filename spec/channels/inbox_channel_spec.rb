require "rails_helper"

RSpec.describe InboxChannel, type: :channel do
  let(:user) { create(:user) }
  let(:inbox) { instance_double(UserInbox, start: nil, stop: nil) }

  before do
    allow(UserInbox).to receive(:new).and_return(inbox)
    allow(inbox).to receive(:start).and_return(inbox)
  end

  it "streams the current user's inbox and starts consuming their queue" do
    stub_connection current_user: user
    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("inbox_#{user.id}")
    expect(UserInbox).to have_received(:new).with(user.id)
    expect(inbox).to have_received(:start)
  end

  it "stops consuming when the user disconnects" do
    stub_connection current_user: user
    subscribe
    unsubscribe

    expect(inbox).to have_received(:stop)
  end

  it "still confirms when RabbitMQ is down (REST keeps working)" do
    allow(inbox).to receive(:start).and_raise(StandardError, "broker down")
    allow(Rails.logger).to receive(:error)
    stub_connection current_user: user
    subscribe

    expect(subscription).to be_confirmed
    expect(Rails.logger).to have_received(:error).with(/broker down/)
  end
end
