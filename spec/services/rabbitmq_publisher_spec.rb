require "rails_helper"

RSpec.describe RabbitmqPublisher do
  # rails_helper stubs RabbitmqPublisher.new globally; this spec tests the real class
  before { allow(RabbitmqPublisher).to receive(:new).and_call_original }

  let(:exchange) { instance_double(Bunny::Exchange, publish: nil) }
  let(:channel) { instance_double(Bunny::Channel, topic: exchange, close: nil, open?: true) }

  before { allow(RABBITMQ_CONNECTION).to receive(:create_channel).and_return(channel) }

  it "publishes one persistent copy per routing key and closes the channel" do
    freeze_time do
      described_class.new(message: { id: 7, content: "hi", queued_at: "2026-12-10T10:00:00.000Z" },
                          routing_keys: %w[user.1 user.2]).publish

      expected_body = { id: 7, content: "hi", queued_at: "2026-12-10T10:00:00.000Z" }.to_json
      %w[user.1 user.2].each do |key|
        expect(exchange).to have_received(:publish)
          .with(expected_body, routing_key: key, persistent: true, content_type: "application/json")
      end
      expect(channel).to have_received(:topic).with("chat_exchange", durable: true)
      expect(channel).to have_received(:close)
    end
  end

  it "closes the channel even when publishing fails" do
    allow(exchange).to receive(:publish).and_raise(StandardError, "boom")

    expect { described_class.new(message: {}, routing_keys: [ "room.1" ]).publish }.to raise_error("boom")
    expect(channel).to have_received(:close)
  end
end
