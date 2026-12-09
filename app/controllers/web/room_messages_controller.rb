module Web
  class RoomMessagesController < BaseController
    def create
      room = Room.find(params[:room_id])
      message = room.messages.new(sender: current_user, content: params.dig(:message, :content))
      if message.save
        redirect_to room_page(room), status: :see_other
      else
        redirect_to room_page(room), alert: message.errors.full_messages.to_sentence, status: :see_other
      end
    end

    private

    def room_page(room)
      room.name == Room::MAIN_NAME ? main_room_path : room_path(room)
    end
  end
end
