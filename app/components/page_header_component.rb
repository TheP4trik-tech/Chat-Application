# AppPage.jsx PageHeader: eyebrow pill, big title with a gradient word, description, `right` slot
class PageHeaderComponent < ViewComponent::Base
  renders_one :right

  def initialize(title:, eyebrow: nil, highlight: nil, description: nil)
    @title = title
    @eyebrow = eyebrow
    @highlight = highlight
    @description = description
  end

  def call
    tag.header class: "mb-8 flex flex-wrap items-end justify-between gap-4" do
      safe_join([ intro, (right if right?) ].compact)
    end
  end

  private

  def intro
    tag.div class: "flex flex-col gap-2" do
      safe_join([
        (render(BadgeComponent.new(color: :teal)) { @eyebrow } if @eyebrow),
        tag.h1(class: "text-[28px] font-bold leading-[1.1] sm:text-4xl") do
          safe_join([ @title, (tag.span(" #{@highlight}", class: "text-brand") if @highlight) ].compact)
        end,
        (tag.p(@description, class: "max-w-[520px] text-dimmed") if @description)
      ].compact)
    end
  end
end
