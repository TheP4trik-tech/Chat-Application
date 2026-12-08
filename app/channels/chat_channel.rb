class ChatChannel < ApplicationCable::Channel
  def subscribed
    chat = Chat.find_by(id: params[:room_id])
    return if chat.blank?
    unless chat.users.include?(current_user)
      return reject
    end
    stream_from "chat_#{params[:room_id]}"
  end
end
