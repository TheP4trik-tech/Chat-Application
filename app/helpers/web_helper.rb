# Small view helpers for the ERB desktop frontend. The building blocks themselves (avatar,
# badge, message, …) are ViewComponents in app/components; icons come from rails_icons (`icon`).
module WebHelper
  def user_name(user)
    "#{user.first_name} #{user.last_name}"
  end

  # <time> shown in the browser's own timezone by local_time_controller.js.
  # Formats (same rules as frontend/src/utils/time.js): message, chat, date
  def local_time(time, format:, **html)
    tag.time time.strftime("%H:%M"), datetime: time.iso8601, **html,
                                     data: { controller: "local-time", local_time_format_value: format }
  end

  # Which navbar tab is active
  def nav_section
    case controller_name
    when "rooms" then :room
    when "chats" then :chats
    when "people" then :people
    end
  end

  # Mantine TextInput (size sm): label 14px semibold, 36px field with 8px corners
  def field_label_classes
    "mb-0.5 block text-sm font-semibold"
  end

  def field_input_classes
    "input-base h-9 w-full rounded-md px-3 text-sm"
  end
end
