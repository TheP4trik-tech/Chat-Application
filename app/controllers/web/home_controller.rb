module Web
  # GET / : phones go to the React app, desktops to the ERB main room
  class HomeController < BaseController
    skip_before_action :require_login

    MOBILE_USER_AGENT = /Mobi|Android|iPhone|iPad|iPod/i

    def index
      if request.user_agent.to_s.match?(MOBILE_USER_AGENT)
        redirect_to Rails.configuration.x.react_app_url, allow_other_host: true
      else
        redirect_to current_user ? main_room_path : login_path
      end
    end
  end
end
