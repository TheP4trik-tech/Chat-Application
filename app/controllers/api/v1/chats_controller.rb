module Api
  module V1
    class ChatsController < BaseController
      def index
        chats = Chat.where(sender_id: current_user.id).or(Chat.where(recipient_id: current_user.id))
                    .includes(:sender, :recipient)
        # One query for every chat's newest message instead of one query per chat (N+1)
        last_messages = last_messages_by_chat_id(chats.map(&:id))
        # Newest activity first
        sorted = chats.map { |chat| chat_json(chat, last_message: last_messages[chat.id]) }
                      .sort_by { |json| json[:last_message]&.dig(:created_at) || json[:created_at] }
                      .reverse
        render json: { chats: sorted }
      end

      def show
        chat = find_chat
        return render json: { errors: [ "Chat not found" ] }, status: :not_found unless chat

        render json: { chat: chat_json(chat) }
      end

      def create
        # Opening a chat with someone you already talk to returns the existing one
        existing = Chat.where(sender_id: current_user.id, recipient_id: params[:recipient_id])
                       .or(Chat.where(sender_id: params[:recipient_id], recipient_id: current_user.id))
                       .first
        return render json: { chat: chat_json(existing) }, status: :ok if existing

        chat = Chat.new(sender: current_user, recipient_id: params[:recipient_id])

        if chat.save
          render json: { chat: chat_json(chat) }, status: :created
        else
          render json: { errors: chat.errors.full_messages }, status: :unprocessable_content
        end
      end

      private

      def find_chat
        chat = Chat.find_by(id: params[:id])
        chat if chat&.users&.include?(current_user)
      end

      # Postgres DISTINCT ON keeps the first row per chat_id in the ORDER BY, i.e. the newest message.
      def last_messages_by_chat_id(chat_ids)
        Message.where(chat_id: chat_ids)
               .select("DISTINCT ON (chat_id) *")
               .order(:chat_id, created_at: :desc, id: :desc)
               .index_by(&:chat_id)
      end

      # index passes last_message in (preloaded); show/create load it here (one chat, one query)
      def chat_json(chat, last_message: last_messages_by_chat_id([ chat.id ])[chat.id])
        other_user = chat.users.find { |user| user.id != current_user.id }
        {
          id: chat.id,
          other_user: { id: other_user.id, first_name: other_user.first_name, last_name: other_user.last_name },
          last_message: last_message && {
            content: last_message.content,
            sender_id: last_message.sender_id,
            created_at: last_message.created_at
          },
          created_at: chat.created_at
        }
      end
    end
  end
end
