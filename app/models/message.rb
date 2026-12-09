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

  def forward_message_to_rabbitmq
    RabbitmqPublisher.new(message:
                            {
                              chat_id: chat_id,
                              room_id: room_id,
                              sender_id: sender.id,
                              # Rooms have many senders; the live payload needs the name like the REST one
                              sender: sender.public_attributes,
                              content: content,
                              created_at: created_at,
                              id: id
                            },
                          routing_keys: inbox_routing_keys
    ).publish
  rescue StandardError => e
    Rails.logger.error "Error forwarding message to RabbitMQ: #{e.message}, id: #{id}, #{e.class}"
  end

  # Which inboxes get a copy (see UserInbox): a room message goes to everyone's,
  # a private one to both participants' (the sender's too, for their other tabs/devices)
  def inbox_routing_keys
    return [ "room.#{room_id}" ] if room_id

    chat.users.map { |user| "user.#{user.id}" }
  end
end
