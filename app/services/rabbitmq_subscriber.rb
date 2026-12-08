class RabbitmqSubscriber
  def initialize
    @connection = RABBITMQ_CONNECTION
  end

  def subscribe
    channel = @connection.create_channel
    queue = channel.queue("chat_queue", durable: true)
    exchange = channel.topic("chat_exchange", durable: true)
    queue.bind(exchange, routing_key: "chat_message")
    begin
    queue.subscribe(block: true) do |delivery_info, properties, body|
      message = JSON.parse(body)
      ActionCable.server.broadcast("chat_#{message["chat_id"]}", message)
    end
    rescue Interrupt
      channel.close
      @connection.close
    end
  end
end
