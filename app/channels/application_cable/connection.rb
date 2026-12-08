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
    ## checks for JWT token, if user has it, Devise will check that, if authenticated, it will open websocket
    private
    def find_verified_user
      token = jwt_from_subprotocol
      reject_unauthorized_connection unless token
      current_user = Warden::JWTAuth::UserDecoder.new.call(token, :user, nil)
      current_user || reject_unauthorized_connection
      rescue JWT::DecodeError
      reject_unauthorized_connection
    end

    def jwt_from_subprotocol
      offered = request.headers["Sec-WebSocket-Protocol"]&.split(",")&.map(&:strip)
      offered&.find { |protocol| !protocol.start_with?("actioncable-") }
    end
  end
end
