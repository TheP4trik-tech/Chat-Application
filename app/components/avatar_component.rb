# Round avatar: the person's photo if they uploaded one, otherwise their initials on their own
# gradient (picked from the id). Same as the React UserAvatar + utils/avatar.js.
class AvatarComponent < ViewComponent::Base
  # Mantine "6" shades of teal→blue, blue→violet, cyan→teal, indigo→cyan, violet→blue
  # (frontend/src/utils/avatar.js). Live messages read this list from the page (inbox.js).
  GRADIENTS = [
    %w[#12b886 #228be6], %w[#228be6 #7950f2], %w[#15aabf #12b886], %w[#4c6ef5 #15aabf], %w[#7950f2 #228be6]
  ].freeze

  def self.gradient_for(user_id)
    GRADIENTS[user_id.to_i.abs % GRADIENTS.size]
  end

  def self.gradient_css(user_id, deg = 135)
    from, to = gradient_for(user_id)
    "linear-gradient(#{deg}deg, #{from}, #{to})"
  end

  # ring: outline in the page colour, for an avatar that overlaps a banner (People cards)
  def initialize(user:, size: 36, ring: false, **html)
    @user = user
    @size = size
    @ring = ring
    @html = html
  end

  def call
    if @user.avatar_url
      image_tag @user.avatar_url, alt: name, class: classes, style: size_style
    else
      tag.span initials, class: classes, title: name,
                         style: "#{size_style};background-image:#{self.class.gradient_css(@user.id)}"
    end
  end

  private

  def classes
    [ "inline-grid shrink-0 place-items-center rounded-full object-cover font-bold text-white select-none",
      ("ring-4 ring-body" if @ring), @html[:class] ]
  end

  # Mantine: initials are size / 2.5
  def size_style
    "width:#{@size}px;height:#{@size}px;font-size:#{(@size / 2.5).round(1)}px"
  end

  def initials
    "#{@user.first_name.to_s.first}#{@user.last_name.to_s.first}".upcase
  end

  def name
    "#{@user.first_name} #{@user.last_name}"
  end
end
