require 'rails_helper'

RSpec.describe User, type: :model do
  subject { build(:user) }

  it 'is valid with valid attributes' do
    expect(subject).to be_valid
  end

  describe 'associations' do
    it { should have_many(:initiated_chats).class_name('Chat').with_foreign_key('sender_id').dependent(:destroy) }
    it { should have_many(:received_chats).class_name('Chat').with_foreign_key('recipient_id').dependent(:destroy) }

    it "initiated_chats and received_chats only contain the user's own chats" do
      user1 = create(:user)
      user2 = create(:user)
      user3 = create(:user)
      started = create(:chat, sender: user1, recipient: user2)
      received = create(:chat, sender: user3, recipient: user1)
      other = create(:chat, sender: user2, recipient: user3)

      expect(user1.initiated_chats).to contain_exactly(started)
      expect(user1.received_chats).to contain_exactly(received)
      expect(user1.initiated_chats + user1.received_chats).not_to include(other)
    end
  end

  describe 'name validations' do
    it { should validate_presence_of(:first_name) }
    it { should validate_presence_of(:last_name) }

    it "rejects names that are only whitespace" do
      subject.first_name = "   "
      subject.last_name = ""

      expect(subject).not_to be_valid
      expect(subject.errors[:first_name]).to include("can't be blank")
      expect(subject.errors[:last_name]).to include("can't be blank")
    end

    it "the database rejects a nil first_name even without validations" do
      subject.first_name = nil
      expect { subject.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "the database rejects a nil last_name even without validations" do
      subject.last_name = nil
      expect { subject.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe 'email validations (Devise)' do
    it { should validate_presence_of(:email) }

    it "rejects an email without @" do
      subject.email = "not-an-email"

      expect(subject).not_to be_valid
      expect(subject.errors[:email]).to include("is invalid")
    end

    it "rejects a duplicate email, ignoring case and surrounding spaces" do
      create(:user, email: "taken@example.com")
      subject.email = "  TAKEN@example.com "

      expect(subject).not_to be_valid
      expect(subject.errors[:email]).to include("has already been taken")
    end
  end

  describe 'password validations (Devise)' do
    it { should validate_presence_of(:password) }
    it { should validate_length_of(:password).is_at_least(6).is_at_most(128) }
  end

  describe 'destroying a user' do
    it "deletes their chats (started and received) and those chats' messages, but not other chats" do
      allow(RabbitmqPublisher).to receive(:new).and_return(instance_double(RabbitmqPublisher, publish: nil))
      user1 = create(:user)
      user2 = create(:user)
      user3 = create(:user)
      started = create(:chat, sender: user1, recipient: user2)
      received = create(:chat, sender: user3, recipient: user1)
      other = create(:chat, sender: user2, recipient: user3)
      create(:message, chat: started, sender: user2)
      create(:message, chat: received, sender: user1)
      other_message = create(:message, chat: other, sender: user2)

      expect { user1.destroy }.to change(Chat, :count).by(-2).and change(Message, :count).by(-2)
      expect(Chat.exists?(started.id)).to be(false)
      expect(Chat.exists?(received.id)).to be(false)
      expect(Chat.exists?(other.id)).to be(true)
      expect(Message.exists?(other_message.id)).to be(true)
    end
  end
end
