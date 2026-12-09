# Mantine <Button>. Renders a link (href:), a one-button form (href: + method: :post, like
# button_to) or a plain <button type="submit"> inside your own form (no href).
class ButtonComponent < ViewComponent::Base
  VARIANTS = {
    gradient: "bg-brand-60 text-white hover:brightness-105",
    light: "bg-teal-light text-teal-light-color hover:bg-teal-light-hover"
  }.freeze

  def initialize(variant: :gradient, href: nil, method: :get, params: {}, icon: nil, radius: :xl, full_width: false, **html)
    @variant = variant
    @href = href
    @method = method
    @params = params
    @icon = icon
    @radius = radius
    @full_width = full_width
    @html = html
  end

  def call
    if @href && @method == :get
      link_to @href, **@html.except(:class), class: classes do
        body
      end
    elsif @href
      button_to @href, method: @method, params: @params, class: classes, form_class: ("w-full" if @full_width), **@html.except(:class) do
        body
      end
    else
      tag.button(type: "submit", **@html.except(:class), class: classes) { body }
    end
  end

  private

  def body
    safe_join([ (helpers.icon(@icon, class: "size-4") if @icon), tag.span(content) ].compact)
  end

  def classes
    [ "inline-flex h-9 items-center justify-center gap-2.5 px-[18px] text-sm font-semibold no-underline transition",
      "active:translate-y-px disabled:cursor-not-allowed disabled:opacity-60",
      @radius == :xl ? "rounded-xl" : "rounded-md",
      ("w-full" if @full_width), VARIANTS.fetch(@variant), @html[:class] ]
  end
end
