module Web
  # Private chat messages; find_chat gives 404 to anyone who isn't one of the two participants
  class MessagesController < BaseController
    include PostsMessages

    def create
      chat = find_chat(params[:chat_id])
      message = chat.messages.new(sender: current_user, content: params.dig(:message, :content))
      respond_to_new_message(message, chat_path(chat))
    end
  end
end
