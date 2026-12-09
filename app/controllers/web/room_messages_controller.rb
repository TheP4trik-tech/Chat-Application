module Web
  class RoomMessagesController < BaseController
    include PostsMessages

    def create
      room = Room.find(params[:room_id])
      message = room.messages.new(sender: current_user, content: params.dig(:message, :content))
      respond_to_new_message(message, room.name == Room::MAIN_NAME ? main_room_path : room_path(room))
    end
  end
end
