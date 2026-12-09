module Web
  # Private chat messages; find_chat gives 404 to anyone who isn't one of the two participants
  class MessagesController < BaseController
    def create
      chat = find_chat(params[:chat_id])
      message = chat.messages.new(sender: current_user, content: params.dig(:message, :content))
      flash[:alert] = message.errors.full_messages.to_sentence unless message.save
      redirect_to chat_path(chat), status: :see_other
    end
  end
end
