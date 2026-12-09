require "rails_helper"

RSpec.describe MessageReceipt, type: :model do
  let(:user) { create(:user) }
  let(:message) { create(:message, chat: nil, room: Room.main) }

  describe ".record" do
    it "keeps the first delivery time when the same message is delivered again" do
      first = 2.minutes.ago.floor(6)
      described_class.record(message_id: message.id, user_id: user.id, delivered_at: first)
      described_class.record(message_id: message.id, user_id: user.id, delivered_at: Time.current)

      expect(described_class.where(message: message, user: user).pluck(:delivered_at)).to eq([ first ])
    end
  end

  describe ".delivered_at_by_message_id" do
    it "returns only this reader's delivery times" do
      other = create(:user)
      mine = 1.minute.ago.floor(6)
      described_class.record(message_id: message.id, user_id: user.id, delivered_at: mine)
      described_class.record(message_id: message.id, user_id: other.id, delivered_at: Time.current)

      expect(described_class.delivered_at_by_message_id(user, [ message ])).to eq(message.id => mine)
    end
  end

  it "is unique per message and reader in the database too" do
    described_class.create!(message: message, user: user, delivered_at: Time.current)
    duplicate = described_class.new(message: message, user: user, delivered_at: Time.current)

    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "disappears with its message and with its reader" do
    described_class.record(message_id: message.id, user_id: user.id, delivered_at: Time.current)
    other_message = create(:message, chat: nil, room: Room.main)
    described_class.record(message_id: other_message.id, user_id: user.id, delivered_at: Time.current)

    expect { message.destroy }.to change(described_class, :count).by(-1)
    expect { user.destroy }.to change(described_class, :count).by(-1)
  end
end
