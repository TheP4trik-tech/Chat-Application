module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def subscribed
    end
    def unsubscribed
    end
    def connect
      self.current_user = find_verified_user
    end
    # React app: JWT as an extra WebSocket subprotocol (same decode + revocation check as REST).
    # ERB pages: no token, so the session cookie from Web::SessionsController is used instead.
    # A token that is offered but invalid is rejected; it never falls back to the session.
    private
    def find_verified_user
      token = jwt_from_subprotocol
      return session_user || reject_unauthorized_connection unless token

      current_user = Warden::JWTAuth::UserDecoder.new.call(token, :user, nil)
      current_user || reject_unauthorized_connection
    rescue JWT::DecodeError
      reject_unauthorized_connection
    end

    # Same rule as Web::BaseController#current_user: the jti must still match (not revoked)
    def session_user
      user_id = request.session[:user_id]
      user_id && User.find_by(id: user_id, jti: request.session[:user_jti])
    end

    def jwt_from_subprotocol
      offered = request.headers["Sec-WebSocket-Protocol"]&.split(",")&.map(&:strip)
      offered&.find { |protocol| !protocol.start_with?("actioncable-") }
    end
  end
end
