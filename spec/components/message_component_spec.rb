require "rails_helper"

RSpec.describe MessageComponent, type: :component do
  let(:ann) { create(:user, first_name: "Ann", last_name: "Lee") }
  let(:bob) { create(:user, first_name: "Bob", last_name: "Builder") }
  let(:message) { create(:message, room: Room.main, chat: nil, sender: bob, content: "<b>hi</b>\nthere") }

  it "marks your own message as mine (right side, ticks) and someone else's not" do
    own = render_inline(described_class.new(message: message, current_user: bob))
    expect(own.at_css("[data-message]")["data-mine"]).to be_present

    theirs = render_inline(described_class.new(message: message, current_user: ann))
    expect(theirs.at_css("[data-message]")["data-mine"]).to be_nil
  end

  it "carries what the live code and the grouping need" do
    node = render_inline(described_class.new(message: message, current_user: ann)).at_css("[data-message]")

    expect(node["id"]).to eq("message_#{message.id}") # Turbo Stream append replaces by this id
    expect(node["data-sender-id"]).to eq(bob.id.to_s)
    expect(Time.iso8601(node["data-created-at"])).to be_within(0.001).of(message.created_at)
    expect(node.at_css("[data-slot=sender-name]").text).to eq("Bob Builder")
  end

  it "shows the text as text, never as HTML" do
    node = render_inline(described_class.new(message: message, current_user: ann))

    expect(node.at_css("[data-slot=content]").text).to eq("<b>hi</b>\nthere")
    expect(node.css("[data-slot=content] b")).to be_empty
  end

  it "renders a blank copy for the live <template>" do
    node = render_inline(described_class.blank).at_css("[data-message]")

    expect(node["id"]).to be_nil
    expect(node["data-mine"]).to be_nil
    %w[avatar sender-name content time].each { |slot| expect(node.at_css("[data-slot=#{slot}]")).to be_present }
  end
end
