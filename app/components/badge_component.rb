# Mantine <Badge radius="xl">: pill with uppercase text (tt="none" → uppercase: false)
class BadgeComponent < ViewComponent::Base
  # Mantine badge sizes: height / font size / horizontal padding
  SIZES = {
    sm: "h-[18px] text-[10px] px-2 gap-1",
    md: "h-5 text-[11px] px-2.5 gap-1",
    lg: "h-[26px] text-[13px] px-3 gap-1.5"
  }.freeze

  COLORS = {
    teal: "border-transparent bg-teal-light text-teal-light-color",
    blue: "border-transparent bg-blue-light text-blue-light-color",
    white: "border-transparent bg-white text-teal-6",
    default: "glass border-default-border text-text"
  }.freeze

  def initialize(color: :teal, size: :md, icon: nil, icon_variant: "outline", uppercase: true, **html)
    @color = color
    @size = size
    @icon = icon
    @icon_variant = icon_variant
    @uppercase = uppercase
    @html = html
  end

  def call
    tag.span(**@html.except(:class), class: classes) do
      safe_join([ (helpers.icon(@icon, variant: @icon_variant, class: icon_size) if @icon), content ].compact)
    end
  end

  private

  def classes
    [ "inline-flex w-fit shrink-0 items-center rounded-full border font-bold tracking-[0.25px] whitespace-nowrap",
      SIZES.fetch(@size), COLORS.fetch(@color), ("uppercase" if @uppercase), @html[:class] ]
  end

  def icon_size
    @size == :lg ? "size-3.5" : "size-3"
  end
end
