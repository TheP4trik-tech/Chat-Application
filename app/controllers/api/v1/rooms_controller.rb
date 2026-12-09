module Api
  module V1
    # Rooms are public to every logged-in user (BaseController's authenticate_user!),
    # unlike chats, which only their two participants can see.
    class RoomsController < BaseController
      def index
        Room.main # make sure the main room exists before listing
        rooms = Room.order(:id)
        render json: { rooms: rooms.map { |room| room_json(room) } }
      end

      # GET /api/v1/rooms/main resolves the landing room without the client knowing its id
      def show
        room = params[:id] == "main" ? Room.main : Room.find_by(id: params[:id])
        return render json: { errors: [ "Room not found" ] }, status: :not_found unless room

        render json: { room: room_json(room) }
      end

      private

      def room_json(room)
        { id: room.id, name: room.name, main: room.name == Room::MAIN_NAME }
      end
    end
  end
end
