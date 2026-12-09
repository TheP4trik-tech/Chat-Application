# The only live channel: every message for the current user (rooms + private chats)
# arrives here from their RabbitMQ inbox queue. Subscribe with { channel: 'InboxChannel' }.
# The connection already rejected anonymous/revoked tokens, so there's no param to check.
class InboxChannel < ApplicationCable::Channel
  def subscribed
    stream_from UserInbox.stream_name(current_user.id)
    # One consumer per open tab. Several consumers on one queue share the messages, but each
    # broadcasts to the same stream, so every tab still sees everything.
    @inbox = UserInbox.new(current_user.id).start
  rescue StandardError => e
    # RabbitMQ down: the app still works over REST, only live updates are missing
    Rails.logger.error "Could not start inbox for user #{current_user.id}: #{e.class}: #{e.message}"
  end

  def unsubscribed
    @inbox&.stop
  end
end
