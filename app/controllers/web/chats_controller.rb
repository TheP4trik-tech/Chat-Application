module Web
  class ChatsController < BaseController
    def index
      @chats = Chat.where(sender: current_user).or(Chat.where(recipient: current_user))
                   .includes(sender: { avatar_attachment: :blob }, recipient: { avatar_attachment: :blob })
      # One query for every chat's newest message (same DISTINCT ON as the API, no N+1)
      @last_messages = Message.where(chat_id: @chats.map(&:id))
                              .select("DISTINCT ON (chat_id) *")
                              .order(:chat_id, created_at: :desc, id: :desc)
                              .index_by(&:chat_id)
      @chats = @chats.sort_by { |chat| @last_messages[chat.id]&.created_at || chat.created_at }.reverse
    end

    def show
      @chat = find_chat(params[:id])
      @other_user = @chat.users.find { |user| user != current_user }
      @messages = @chat.messages.includes(sender: { avatar_attachment: :blob }).order(:created_at, :id)
    end

    # "Open chat" from People: reuses the existing chat with that person, like the API
    def create
      chat = Chat.open_between(current_user, params[:recipient_id])

      if chat.persisted?
        redirect_to chat_path(chat), status: :see_other
      else
        redirect_to people_path, alert: chat.errors.full_messages.to_sentence, status: :see_other
      end
    end
  end
end
