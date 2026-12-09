module Web
  # Sending a message from the ERB composer. With Turbo the answer is a Turbo Stream: the new
  # message is appended to #messages (Turbo replaces it instead if inbox.js already added the
  # live copy with the same id) and the composer error line is cleared or filled. Without
  # JavaScript it's the classic redirect back to the page (303), errors as a flash.
  module PostsMessages
    private

    def respond_to_new_message(message, page_path)
      saved = message.save
      respond_to do |format|
        format.turbo_stream do
          if saved
            render turbo_stream: [
              # no delivered_at yet: inbox.js fills it in when the inbox copy arrives
              turbo_stream.append("messages", MessageComponent.new(message: message, current_user: current_user)),
              turbo_stream.update("composer-errors", "")
            ]
          else
            render turbo_stream: turbo_stream.update("composer-errors", message.errors.full_messages.to_sentence),
                   status: :unprocessable_content
          end
        end
        format.html do
          flash[:alert] = message.errors.full_messages.to_sentence unless saved
          redirect_to page_path, status: :see_other
        end
      end
    end
  end
end
