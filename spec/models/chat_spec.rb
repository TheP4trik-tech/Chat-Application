require 'rails_helper'

RSpec.describe Chat, type: :model do
  let(:user1) { create(:user) }
  let(:user2) { create(:user) }

  describe 'associations' do
    it { should belong_to(:sender).class_name('User') }
    it { should belong_to(:recipient).class_name('User') }
    it { should have_many(:messages).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:sender) }
    it { should validate_presence_of(:recipient) }

    it "the database rejects a nil sender_id even without validations" do
      chat = build(:chat, sender: nil, recipient: user2)
      expect { chat.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "the database rejects a nil recipient_id even without validations" do
      chat = build(:chat, sender: user1, recipient: nil)
      expect { chat.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe 'dependencies' do
    it "deletes its messages when the chat is destroyed" do
      allow(RabbitmqPublisher).to receive(:new).and_return(instance_double(RabbitmqPublisher, publish: nil))
      chat = create(:chat, sender: user1, recipient: user2)
      create(:message, chat: chat, sender: user1)
      create(:message, chat: chat, sender: user2)

      expect { chat.destroy }.to change(Message, :count).by(-2)
    end
  end

  describe '#users' do
    it "returns the sender and the recipient" do
      chat = create(:chat, sender: user1, recipient: user2)
      expect(chat.users).to eq([ user1, user2 ])
    end
  end

  describe 'self-chat rule' do
    it "does not allow sender and recipient to be the same user" do
      chat = build(:chat, sender: user1, recipient: user1)

      expect(chat).not_to be_valid
      expect(chat.errors.of_kind?(:recipient_id, :other_than)).to be(true)
    end
  end

  describe 'unique user pair' do
    it "allows a user to have chats with different users" do
      create(:chat, sender: user1, recipient: user2)
      new_chat = build(:chat, sender: user1, recipient: create(:user))

      expect(new_chat).to be_valid
    end

    it "does not allow a second chat between the same users" do
      create(:chat, sender: user1, recipient: user2)
      duplicate = build(:chat, sender: user1, recipient: user2)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:base]).to include("a chat between these users already exists")
    end

    it "does not allow a second chat even when sender and recipient are reversed" do
      create(:chat, sender: user1, recipient: user2)
      duplicate = build(:chat, sender: user2, recipient: user1)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:base]).to include("a chat between these users already exists")
    end

    it "does not treat an existing chat as a duplicate of itself" do
      chat = create(:chat, sender: user1, recipient: user2)

      expect(chat.valid?(:create)).to be(true)
      expect(chat.update(updated_at: 1.minute.from_now)).to be(true)
    end

    it "the database rejects a duplicate pair even without validations" do
      create(:chat, sender: user1, recipient: user2)
      duplicate = build(:chat, sender: user1, recipient: user2)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "the database rejects a reversed duplicate pair even without validations" do
      create(:chat, sender: user1, recipient: user2)
      duplicate = build(:chat, sender: user2, recipient: user1)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe '.open_between' do
    let(:user) { create(:user) }
    let(:other) { create(:user) }

    it "creates a chat with the user as sender when there is none" do
      chat = described_class.open_between(user, other.id)

      expect(chat).to be_persisted
      expect(chat).to be_previously_new_record
      expect(chat).to have_attributes(sender_id: user.id, recipient_id: other.id)
    end

    it "returns the existing chat, whichever user started it" do
      existing = create(:chat, sender: other, recipient: user)

      chat = described_class.open_between(user, other.id)

      expect(chat).to eq(existing)
      expect(chat).not_to be_previously_new_record
    end

    it "returns an unsaved chat with errors for a self-chat" do
      chat = described_class.open_between(user, user.id)

      expect(chat).not_to be_persisted
      expect(chat.errors[:recipient_id]).to be_present
    end

    # Both people click "open chat" at the same moment. Replayed step by step: our lookup
    # and validation run before the other request's insert, so both see no chat; our insert
    # then hits the unique index, and we must return the other request's chat, not raise.
    it "returns the chat the other request created when both open it at once" do
      winner = create(:chat, sender: other, recipient: user)
      allow(described_class).to receive(:between).and_return(described_class.none, described_class.where(id: winner.id))
      allow_any_instance_of(described_class).to receive(:unique_user_pair)

      chat = nil
      expect { chat = described_class.open_between(user, other.id) }.not_to change(described_class, :count)
      expect(chat).to eq(winner)
    end
  end
end
