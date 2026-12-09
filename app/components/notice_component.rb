# Mantine notification (the React app's toasts): coloured round icon, title, optional text,
# close button. notice_controller.js closes it after a few seconds. inbox.js clones a blank
# copy from <template id="notice-template"> for "N new messages while you were away".
class NoticeComponent < ViewComponent::Base
  COLORS = { teal: "bg-teal-6", red: "bg-red-6", blue: "bg-blue-6" }.freeze

  def initialize(title:, message: nil, color: :teal, icon: "inbox")
    @title = title
    @message = message
    @color = color
    @icon = icon
  end
end
