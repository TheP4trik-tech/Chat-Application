module Web
  # Rooms are open to every logged-in user (like Api::V1::RoomsController)
  class RoomsController < BaseController
    def main
      @room = Room.main
      show_room
    end

    def show
      @room = Room.find(params[:id])
      show_room
    end

    private

    def show_room
      @rooms = Room.order(:id)
      @messages = @room.messages.includes(sender: { avatar_attachment: :blob }).order(:created_at, :id)
      @message = Message.new
      render :show
    end
  end
end
