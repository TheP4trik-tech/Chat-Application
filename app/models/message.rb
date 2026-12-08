class Message < ApplicationRecord
  belongs_to :chat
  belongs_to :sender, class_name: "User"

  validates :content, presence: true, length: { minimum: 1, maximum: 1000 }
  validate :message_sender_must_be_in_chat

  ## Sending message to rabbitmq
  after_create_commit :forward_message_to_rabbitmq

  private
  ## User cant send a message in chat he is not in
  def message_sender_must_be_in_chat
    return if chat&.users&.include?(sender)
    errors.add(:sender, "can't send messages in this chat")
  end

  def forward_message_to_rabbitmq
    RabbitmqPublisher.new(message:
                            {
                              chat_id: chat.id,
                              sender_id: sender.id,
                              content: content,
                              created_at: created_at,
                              id: id

                            }
    ).publish
  rescue StandardError => e
    Rails.logger.error "Error forwarding message to RabbitMQ: #{e.message}, id: #{id}, #{e.class}"
  end
end
