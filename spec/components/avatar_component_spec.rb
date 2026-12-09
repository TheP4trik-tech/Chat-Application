require "rails_helper"

RSpec.describe AvatarComponent, type: :component do
  let(:user) { create(:user, first_name: "ada", last_name: "lovelace") }

  it "shows initials on the person's own gradient when there is no photo" do
    avatar = render_inline(described_class.new(user: user, size: 40)).at_css("span")

    expect(avatar.text).to eq("AL")
    from, to = described_class::GRADIENTS[user.id % described_class::GRADIENTS.size]
    expect(avatar["style"]).to include("width:40px", "linear-gradient(135deg, #{from}, #{to})")
  end

  it "shows the uploaded photo" do
    user.avatar.attach(io: StringIO.new(Rails.root.join("public/icon.png").binread), filename: "a.png", content_type: "image/png")

    image = render_inline(described_class.new(user: user)).at_css("img")
    expect(image["src"]).to eq(user.avatar_url)
    expect(image["alt"]).to eq("ada lovelace")
  end
end
