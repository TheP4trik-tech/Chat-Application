# One message (Conversation.jsx MessageBubble). The same markup is used three ways:
# rendered for the page, appended by a Turbo Stream after you send, and cloned by inbox.js
# for live messages (ConversationComponent puts a blank copy in a <template>).
#
# State lives in data attributes, styled with Tailwind group-data variants:
#   data-mine     your own message (right side, gradient bubble, double tick)
#   data-grouped  same sender within 2 minutes (set by conversation_controller.js): no name row
# and the list's data-show-senders (rooms) turns on the avatar + name row.
class MessageComponent < ViewComponent::Base
  def initialize(message:, current_user:)
    @message = message
    @current_user = current_user
  end

  # The blank copy for <template>: inbox.js fills in the data-slot parts
  def self.blank
    new(message: Message.new(content: "", created_at: Time.current, sender: User.new(first_name: "", last_name: "")),
        current_user: nil)
  end

  private

  attr_reader :message

  def mine?
    @current_user && message.sender_id == @current_user.id
  end

  def sender
    message.sender
  end

  def dom_id_value
    message.id ? "message_#{message.id}" : nil
  end
end
