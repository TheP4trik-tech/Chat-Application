require "rails_helper"

RSpec.describe UserInbox do
  # rails_helper stubs declare/delete globally; this spec tests the real methods
  before do
    allow(UserInbox).to receive(:declare).and_call_original
    allow(UserInbox).to receive(:delete).and_call_original
  end

  let(:exchange) { instance_double(Bunny::Exchange) }
  let(:queue) { instance_double(Bunny::Queue, bind: nil) }
  let(:channel) do
    instance_double(Bunny::Channel, topic: exchange, queue: queue, close: nil, open?: true,
                                    prefetch: nil, ack: nil, reject: nil, queue_delete: nil)
  end
  let(:connection) { instance_double(Bunny::Session, create_channel: channel) }

  describe ".declare" do
    it "creates the user's durable, capped queue bound to all rooms and to their private key" do
      described_class.declare(42, connection: connection)

      expect(channel).to have_received(:queue)
        .with("user.42.inbox", durable: true, arguments: { "x-max-length" => UserInbox::MAX_LENGTH })
      expect(queue).to have_received(:bind).with(exchange, routing_key: "room.*")
      expect(queue).to have_received(:bind).with(exchange, routing_key: "user.42")
      expect(channel).to have_received(:close)
    end
  end

  describe ".delete" do
    it "deletes the user's queue" do
      described_class.delete(42, connection: connection)

      expect(channel).to have_received(:queue_delete).with("user.42.inbox")
      expect(channel).to have_received(:close)
    end
  end

  describe "consuming (#start / #stop)" do
    let(:consumer) { instance_double(Bunny::Consumer, cancel: nil) }
    let(:delivery_info) { instance_double(Bunny::DeliveryInfo, delivery_tag: 9) }
    let(:inbox) { described_class.new(42, connection: connection) }

    # Captures the block given to queue.subscribe, so the spec can play RabbitMQ delivering a message
    def start_and_capture_handler
      handler = nil
      allow(queue).to receive(:subscribe) { |**_opts, &block| handler = block; consumer }
      inbox.start
      handler
    end

    def deliver(handler, payload)
      handler.call(delivery_info, nil, payload.to_json)
    end

    before { allow(ActionCable.server).to receive(:broadcast) }

    it "subscribes with manual acks, so a message only leaves the queue once delivered" do
      start_and_capture_handler
      expect(queue).to have_received(:subscribe).with(manual_ack: true)
    end

    it "broadcasts each message to the user's stream, then acks it" do
      handler = start_and_capture_handler

      deliver(handler, { "id" => 1, "content" => "hi", "queued_at" => 1.second.from_now.iso8601(3) })

      expect(ActionCable.server).to have_received(:broadcast)
        .with("inbox_42", hash_including("id" => 1, "content" => "hi", "backlog" => false))
      expect(channel).to have_received(:ack).with(9)
    end

    it "adds delivered_at to the broadcast and stores it as the user's receipt" do
      user = create(:user)
      message = create(:message, chat: nil, room: Room.main)
      inbox = described_class.new(user.id, connection: connection)
      handler = nil
      allow(queue).to receive(:subscribe) { |**_opts, &block| handler = block; consumer }
      inbox.start

      freeze_time do
        deliver(handler, { "id" => message.id, "queued_at" => 1.second.ago.iso8601(3) })

        expect(ActionCable.server).to have_received(:broadcast)
          .with("inbox_#{user.id}", hash_including("delivered_at" => Time.current.iso8601(3)))
        expect(MessageReceipt.find_by(message: message, user: user).delivered_at).to eq(Time.current.floor(6))
      end
    end

    it "still acks a delivered message when its receipt can't be stored" do
      allow(Rails.logger).to receive(:error)
      handler = start_and_capture_handler

      # user 42 and message 0 don't exist: the receipt insert fails on the foreign keys
      deliver(handler, { "id" => 0, "queued_at" => 1.second.ago.iso8601(3) })

      expect(ActionCable.server).to have_received(:broadcast)
      expect(channel).to have_received(:ack).with(9)
      expect(channel).not_to have_received(:reject)
      expect(Rails.logger).to have_received(:error).with(/delivery of message 0 to user 42/)
    end

    it "marks messages queued before the consumer started as backlog (waited while offline)" do
      handler = start_and_capture_handler

      deliver(handler, { "id" => 1, "queued_at" => 1.hour.ago.iso8601(3) })

      expect(ActionCable.server).to have_received(:broadcast).with("inbox_42", hash_including("backlog" => true))
    end

    it "rejects (without requeue) a message it can't deliver, and does not ack it" do
      allow(Rails.logger).to receive(:error)
      handler = start_and_capture_handler

      handler.call(delivery_info, nil, "not json")

      expect(channel).to have_received(:reject).with(9, false)
      expect(channel).not_to have_received(:ack)
      expect(Rails.logger).to have_received(:error).with(/user 42/)
    end

    it "stop cancels the consumer and closes its channel (unacked messages return to the queue)" do
      start_and_capture_handler
      inbox.stop

      expect(consumer).to have_received(:cancel)
      expect(channel).to have_received(:close)
    end
  end
end
