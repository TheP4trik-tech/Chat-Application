class ChatChannel < ApplicationCable::Channel
  def subscribed
    chat = Chat.find_by(id: params[:room_id])
    # Same rule as the REST controllers: only the chat's two participants may listen.
    # A missing chat is rejected too (not silently confirmed), so the client knows it failed.
    return reject unless chat&.users&.include?(current_user)

    # Use the real id, not the raw param ("5abc" would find chat 5 but stream "chat_5abc")
    stream_from "chat_#{chat.id}"
  end
end
