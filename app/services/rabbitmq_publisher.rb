class RabbitmqPublisher
    def initialize(message:)
      @message = message
    end

    def publish
      connection = RABBITMQ_CONNECTION
      channel = connection.create_channel
      exchange = channel.topic("chat_exchange", durable: true)
      exchange.publish(@message.to_json, routing_key: "chat_message")
    ensure
      ## Close the channel and the connection otherwise the process will hang
      channel.close if channel.open?
    end
end
