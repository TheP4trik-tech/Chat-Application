# The chat window shared by rooms and private chats (Room.jsx / Chat.jsx + Conversation.jsx):
# header slot, scrolling message list, composer. Live updates find the list by id="messages"
# and its data-room-id / data-chat-id (inbox.js); Turbo Streams append to it after sending.
class ConversationComponent < ViewComponent::Base
  renders_one :header
  renders_one :empty_state

  def initialize(messages:, current_user:, form_url:, placeholder:, show_senders: false, room_id: nil, chat_id: nil)
    @messages = messages
    # The reader's own delivery times (MessageReceipt), one query for the whole list
    @delivered_at = MessageReceipt.delivered_at_by_message_id(current_user, messages)
    @current_user = current_user
    @form_url = form_url
    @placeholder = placeholder
    @show_senders = show_senders
    @room_id = room_id
    @chat_id = chat_id
  end

  private

  def list_data
    { controller: "conversation", conversation_me_value: @current_user.id,
      room_id: @room_id, chat_id: @chat_id, show_senders: (true if @show_senders),
      avatar_gradients: AvatarComponent::GRADIENTS.to_json }
  end
end
