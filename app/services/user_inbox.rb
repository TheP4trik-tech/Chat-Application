# Every user has one durable RabbitMQ queue, "user.<id>.inbox", that collects every message
# meant for them: all room messages (binding "room.*") and their private ones ("user.<id>").
#
# While the user has the app open, InboxChannel runs a consumer on it and pushes each message
# to their WebSocket(s). While they're offline nothing consumes it, so messages wait in the
# queue and are picked up as soon as they log in again (marked backlog: true).
class UserInbox
  EXCHANGE = "chat_exchange".freeze
  # Caps the backlog of an account nobody logs into (oldest messages dropped first; every
  # message is still in Postgres). Queue arguments can't change later without deleting the queue.
  MAX_LENGTH = 1000

  def self.queue_name(user_id) = "user.#{user_id}.inbox"

  # The ActionCable stream InboxChannel listens on (all of the user's tabs/devices)
  def self.stream_name(user_id) = "inbox_#{user_id}"

  # Safe to call any number of times: declaring/binding an existing queue changes nothing
  def self.declare(user_id, connection: RABBITMQ_CONNECTION)
    with_channel(connection) { |channel| setup_queue(channel, user_id) }
    nil
  end

  def self.delete(user_id, connection: RABBITMQ_CONNECTION)
    with_channel(connection) { |channel| channel.queue_delete(queue_name(user_id)) }
  end

  def self.setup_queue(channel, user_id)
    exchange = channel.topic(EXCHANGE, durable: true)
    queue = channel.queue(queue_name(user_id), durable: true, arguments: { "x-max-length" => MAX_LENGTH })
    queue.bind(exchange, routing_key: "room.*")
    queue.bind(exchange, routing_key: "user.#{user_id}")
    queue
  end

  def self.with_channel(connection)
    channel = connection.create_channel
    yield channel
  ensure
    channel.close if channel&.open?
  end

  def initialize(user_id, connection: RABBITMQ_CONNECTION)
    @user_id = user_id
    @connection = connection
  end

  # Starts consuming. Anything already in the queue (sent while the user was away) arrives first.
  def start
    @started_at = Time.current
    @channel = @connection.create_channel
    @channel.prefetch(50)
    queue = self.class.setup_queue(@channel, @user_id)
    @consumer = queue.subscribe(manual_ack: true) do |delivery_info, _properties, body|
      deliver(delivery_info.delivery_tag, body)
    end
    self
  end

  # Unacked messages go back to the queue, so nothing is lost when the user closes the app
  def stop
    @consumer&.cancel
  ensure
    @channel.close if @channel&.open?
  end

  private

  # Runs on Bunny's consumer thread, not a request thread: executor.wrap gives it a
  # properly managed DB connection (solid_cable writes the broadcast to Postgres).
  def deliver(delivery_tag, body)
    payload = JSON.parse(body)
    payload["backlog"] = backlog?(payload["queued_at"])
    delivered_at = Time.current
    payload["delivered_at"] = delivered_at.iso8601(3)
    Rails.application.executor.wrap do
      ActionCable.server.broadcast(self.class.stream_name(@user_id), payload)
      record_delivery(payload["id"], delivered_at)
    end
    # Only now is it "picked up": acking removes it from this user's queue
    @channel.ack(delivery_tag)
  rescue StandardError => e
    Rails.logger.error "Inbox delivery failed for user #{@user_id}: #{e.class}: #{e.message}"
    # Not requeued: a message that always fails would loop forever. It's still in Postgres.
    @channel.reject(delivery_tag, false) if @channel&.open?
  end

  # The browser already has the message, so a failed receipt (e.g. the message was deleted
  # meanwhile) is only logged: the message is still acked, never redelivered
  def record_delivery(message_id, delivered_at)
    MessageReceipt.record(message_id: message_id, user_id: @user_id, delivered_at: delivered_at)
  rescue StandardError => e
    Rails.logger.error "Could not store delivery of message #{message_id} to user #{@user_id}: #{e.class}: #{e.message}"
  end

  # Queued before this consumer started = it waited in the queue while the user was offline
  def backlog?(queued_at)
    queued_at.present? && Time.iso8601(queued_at) < @started_at
  end
end
