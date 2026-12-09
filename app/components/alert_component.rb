# Mantine <Alert variant="light"> as used on the React login card (AuthPage.jsx):
# blue for notices, red with "Something went wrong" for errors
class AlertComponent < ViewComponent::Base
  def initialize(color: :blue, title: nil)
    @color = color
    @title = title
  end

  def call
    tag.div role: "alert", class: [ "mb-4 flex gap-3 rounded-md px-4 py-3 text-sm", box_color ] do
      safe_join([
        helpers.icon(@color == :red ? "alert-circle" : "info-circle", variant: "filled", class: [ "mt-px size-[18px]", icon_color ]),
        tag.div(class: "min-w-0 flex-1") do
          safe_join([ (tag.p(@title, class: [ "mb-1 font-bold", icon_color ]) if @title), tag.div(content) ].compact)
        end
      ])
    end
  end

  private

  def box_color
    @color == :red ? "bg-red-light" : "bg-blue-light"
  end

  def icon_color
    @color == :red ? "text-red-light-color" : "text-blue-light-color"
  end
end
