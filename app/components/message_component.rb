# One message (Conversation.jsx MessageBubble). The same markup is used three ways:
# rendered for the page, appended by a Turbo Stream after you send, and cloned by inbox.js
# for live messages (ConversationComponent puts a blank copy in a <template>).
#
# State lives in data attributes, styled with Tailwind group-data variants:
#   data-mine     your own message (right side, gradient bubble, double tick)
#   data-grouped  same sender within 2 minutes (set by conversation_controller.js): no name row
# The "Queued … · Delivered …" row only shows the parts whose <time> has a datetime.
# and the list's data-show-senders (rooms) turns on the avatar + name row.
class MessageComponent < ViewComponent::Base
  # delivered_at: when the current user's inbox delivered it (MessageReceipt), nil if not (yet)
  def initialize(message:, current_user:, delivered_at: nil)
    @message = message
    @current_user = current_user
    @delivered_at = delivered_at
  end

  # The blank copy for <template>: inbox.js fills in the data-slot parts
  def self.blank
    new(message: Message.new(content: "", created_at: Time.current, sender: User.new(first_name: "", last_name: "")),
        current_user: nil)
  end

  private

  attr_reader :message, :delivered_at

  def mine?
    @current_user && message.sender_id == @current_user.id
  end

  def sender
    message.sender
  end

  # Formatted in the browser (local-time "receipt": with seconds); no datetime = part hidden
  def receipt_time(time, slot)
    tag.time time&.strftime("%H:%M:%S"), datetime: time&.iso8601(3),
             data: { controller: "local-time", local_time_format_value: "receipt", slot: slot }
  end

  def dom_id_value
    message.id ? "message_#{message.id}" : nil
  end
end
