# The Chattero logo: gradient chat-bubble icon + gradient word (Navbar / PublicNavbar / AuthPage)
class BrandComponent < ViewComponent::Base
  SIZES = {
    nav: { icon: 36, glyph: 20, text: "text-xl" },
    public: { icon: 40, glyph: 22, text: "text-xl" },
    card: { icon: 36, glyph: 20, text: "text-[26px] leading-[1.35]" }
  }.freeze

  def initialize(size: :nav, href: nil)
    @size = SIZES.fetch(size)
    @href = href
  end

  def call
    body = safe_join([
      tag.span(render(ThemeIconComponent.new(icon: "message-circle", variant: "filled", size: @size[:icon],
                                             icon_size: @size[:glyph], deg: 45)),
               class: "inline-grid transition-transform duration-200 group-hover/brand:-rotate-8 group-hover/brand:scale-108"),
      tag.span("Chattero", class: [ "font-bold text-brand", @size[:text] ])
    ])
    classes = "group/brand flex items-center gap-2.5 no-underline"
    @href ? link_to(body, @href, class: classes) : tag.div(body, class: classes)
  end
end
