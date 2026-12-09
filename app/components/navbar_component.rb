# The logged-in top bar (React components/Navbar.jsx): logo, pill navigation, theme toggle,
# account menu. The gradient pill behind the active link has view-transition-name "nav-pill",
# so on a Turbo page change it slides to the new tab (like framer-motion's layoutId in React).
# Profile and Settings are React-only pages, so they aren't here.
class NavbarComponent < ViewComponent::Base
  LINKS = [
    { section: :room, label: "Main room", icon: "world", path: :main_room_path },
    { section: :chats, label: "Chats", icon: "messages", path: :chats_path },
    { section: :people, label: "People", icon: "users", path: :people_path }
  ].freeze

  def initialize(current_user:, active:)
    @current_user = current_user
    @active = active
  end

  private

  def links
    LINKS.map { |link| link.merge(href: helpers.public_send(link[:path]), active: link[:section] == @active) }
  end
end
