# "Delivered": when this user's RabbitMQ inbox consumer handed the message to their browser.
# Written by UserInbox#deliver; each reader only ever sees their own receipt.
class MessageReceipt < ApplicationRecord
  belongs_to :message
  belongs_to :user

  # First delivery wins: the unique index skips a second one instead of raising
  def self.record(message_id:, user_id:, delivered_at:)
    insert({ message_id: message_id, user_id: user_id, delivered_at: delivered_at }, unique_by: %i[message_id user_id])
  end

  # { message_id => delivered_at } for one reader, in one query
  def self.delivered_at_by_message_id(user, messages)
    where(user: user, message_id: messages.map(&:id)).pluck(:message_id, :delivered_at).to_h
  end
end
