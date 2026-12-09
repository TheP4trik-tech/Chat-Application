# The login/signup page (React AuthPage.jsx + PublicNavbar + AuroraBackground): moving
# colour blobs, top bar with the logo and theme toggle, and the card with "Log in" / "Sign up"
# tabs. The tabs are links between /login and /signup (Turbo makes the switch smooth).
class AuthCardComponent < ViewComponent::Base
  # Alerts go between the logo and the tabs, like on the React card
  renders_one :alerts

  TABS = { login: [ "Log in", :login_path ], signup: [ "Sign up", :signup_path ] }.freeze

  def initialize(active:)
    @active = active
  end

  private

  def tabs
    TABS.map { |key, (label, path)| { label: label, href: helpers.public_send(path), active: key == @active } }
  end
end
