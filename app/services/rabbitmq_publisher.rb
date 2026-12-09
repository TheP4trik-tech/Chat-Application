class RabbitmqPublisher
  # routing_keys: "room.<id>" reaches every user's inbox (they all bind "room.*");
  # "user.<id>" reaches one user's inbox (private messages: one key per participant)
  def initialize(message:, routing_keys:)
    @message = message
    @routing_keys = routing_keys
  end

  def publish
    channel = RABBITMQ_CONNECTION.create_channel
    exchange = channel.topic(UserInbox::EXCHANGE, durable: true)
    # queued_at: when it entered RabbitMQ (ms precision; tells the consumer what is backlog)
    body = @message.merge(queued_at: Time.current.iso8601(3)).to_json
    @routing_keys.each do |routing_key|
      # persistent: survives a broker restart while it waits for an offline user
      exchange.publish(body, routing_key: routing_key, persistent: true, content_type: "application/json")
    end
  ensure
    ## Close the channel, otherwise channels leak until Bunny's per-connection limit
    channel.close if channel&.open?
  end
end
