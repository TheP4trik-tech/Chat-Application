module Web
  class PeopleController < BaseController
    def index
      @people = User.where.not(id: current_user.id).with_attached_avatar.order(:first_name, :last_name)
      chats = Chat.where(sender: current_user).or(Chat.where(recipient: current_user))
      @chat_by_user_id = chats.index_by { |chat| chat.sender_id == current_user.id ? chat.recipient_id : chat.sender_id }
    end
  end
end
