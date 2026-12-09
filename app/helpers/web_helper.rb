module WebHelper
  AVATAR_GRADIENTS = [
    %w[#14b8a6 #0ea5e9], %w[#0ea5e9 #6366f1], %w[#8b5cf6 #d946ef], %w[#10b981 #14b8a6], %w[#3b82f6 #8b5cf6]
  ].freeze

  # Photo if uploaded, otherwise initials on a gradient picked from the id (like the React UserAvatar)
  def user_avatar(user, size: 36)
    style = "width:#{size}px;height:#{size}px;font-size:#{(size * 0.4).round}px"
    if user.avatar_url
      image_tag user.avatar_url, alt: user_name(user), class: "avatar", style: style
    else
      from, to = AVATAR_GRADIENTS[user.id % AVATAR_GRADIENTS.size]
      tag.span initials(user), class: "avatar", title: user_name(user),
                               style: "#{style};background:linear-gradient(135deg,#{from},#{to})"
    end
  end

  def initials(user)
    "#{user.first_name.to_s.first}#{user.last_name.to_s.first}".upcase
  end

  def user_name(user)
    "#{user.first_name} #{user.last_name}"
  end

  # Rendered in the browser's own timezone by app/javascript/local_time.js
  def local_time(time, format: "time")
    tag.time time.strftime("%H:%M"), datetime: time.iso8601, data: { local_time: format }
  end

  def nav_link(label, path, active)
    link_to label, path, class: [ "nav-link", ("active" if active) ]
  end
end
