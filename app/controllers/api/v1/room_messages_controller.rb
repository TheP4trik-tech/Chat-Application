module Api
  module V1
    class RoomMessagesController < BaseController
      before_action :set_room

      def index
        # A room has many senders, so each message carries its sender's name (one extra query, not N)
        messages = @room.messages.includes(sender: { avatar_attachment: :blob }).order(:created_at, :id)
        # Delivery times are per reader: only the current user's own receipts
        delivered = MessageReceipt.delivered_at_by_message_id(current_user, messages)
        render json: { messages: messages.map { |message| message_json(message, delivered[message.id]) } }
      end

      def create
        message = @room.messages.new(sender: current_user, content: params[:content])

        if message.save
          render json: { message: message_json(message) }, status: :created
        else
          render json: { errors: message.errors.full_messages }, status: :unprocessable_content
        end
      end

      private

      def set_room
        @room = Room.find_by(id: params[:room_id])
        render json: { errors: [ "Room not found" ] }, status: :not_found unless @room
      end

      def message_json(message, delivered_at = nil)
        {
          id: message.id,
          room_id: message.room_id,
          sender_id: message.sender_id,
          sender: message.sender.public_attributes,
          content: message.content,
          created_at: message.created_at,
          queued_at: message.queued_at,
          delivered_at: delivered_at
        }
      end
    end
  end
end
