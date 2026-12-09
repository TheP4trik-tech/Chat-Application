class Message < ApplicationRecord
  # A message belongs to exactly one of: a private chat, or a room (DB check constraint too)
  belongs_to :chat, optional: true
  belongs_to :room, optional: true
  belongs_to :sender, class_name: "User"

  validates :content, presence: true, length: { minimum: 1, maximum: 1000 }
  validate :belongs_to_chat_or_room
  validate :message_sender_must_be_in_chat, if: :chat

  ## Sending message to rabbitmq
  after_create_commit :forward_message_to_rabbitmq

  private

  def belongs_to_chat_or_room
    return if chat_id.present? ^ room_id.present?
    errors.add(:base, "message must belong to either a chat or a room")
  end

  ## User cant send a message in chat he is not in (rooms are open to every user)
  def message_sender_must_be_in_chat
    return if chat.users.include?(sender)
    errors.add(:sender, "can't send messages in this chat")
  end

  # queued_at = when it entered RabbitMQ: sent with the payload (the consumer uses it to spot
  # backlog) and stored once publishing worked, so reloaded history can show it too
  def forward_message_to_rabbitmq
    now = Time.current.floor(3) # same precision as the payload
    RabbitmqPublisher.new(message:
                            {
                              chat_id: chat_id,
                              room_id: room_id,
                              sender_id: sender.id,
                              sender: sender.public_attributes,
                              content: content,
                              created_at: created_at,
                              queued_at: now.iso8601(3),
                              id: id
                            },
                          routing_keys: inbox_routing_keys
    ).publish
    update_column(:queued_at, now)
  rescue StandardError => e
    Rails.logger.error "Error forwarding message to RabbitMQ: #{e.message}, id: #{id}, #{e.class}"
  end

  def inbox_routing_keys
    return [ "room.#{room_id}" ] if room_id

    chat.users.map { |user| "user.#{user.id}" }
  end
end
