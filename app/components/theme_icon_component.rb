# Mantine <ThemeIcon variant="gradient" radius="xl">: a round teal→blue badge with a white icon
class ThemeIconComponent < ViewComponent::Base
  # Full class names (Tailwind only generates classes it finds written out in the source)
  GRADIENTS = { 45 => "bg-brand-45", 60 => "bg-brand-60" }.freeze

  def initialize(icon:, size: 44, icon_size: nil, variant: "outline", deg: 60)
    @icon = icon
    @size = size
    @icon_size = icon_size || (size * 0.55).round
    @variant = variant
    @deg = deg
  end

  def call
    tag.span helpers.icon(@icon, variant: @variant, style: "width:#{@icon_size}px;height:#{@icon_size}px"),
             class: [ "inline-grid shrink-0 place-items-center rounded-full text-white", GRADIENTS.fetch(@deg) ],
             style: "width:#{@size}px;height:#{@size}px"
  end
end
