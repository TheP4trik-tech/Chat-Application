require 'rails_helper'

RSpec.describe Message, type: :model do
  let(:sender) { create(:user) }
  let(:recipient) { create(:user) }
  let(:chat) { create(:chat, sender: sender, recipient: recipient) }

  describe 'associations' do
    it { should belong_to(:chat) }
    it { should belong_to(:sender).class_name('User') }
  end

  describe 'content validations' do
    it { should validate_presence_of(:content) }
    it { should validate_length_of(:content).is_at_least(1).is_at_most(1000) }

    it "rejects content that is only whitespace" do
      message = build(:message, chat: chat, sender: sender, content: "  \n  ")

      expect(message).not_to be_valid
      expect(message.errors[:content]).to include("can't be blank")
    end

    it "the database rejects nil content even without validations" do
      message = build(:message, chat: chat, sender: sender, content: nil)
      expect { message.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe 'sender must be in the chat' do
    it "allows the chat's sender to send a message" do
      message = build(:message, chat: chat, sender: sender)
      expect(message).to be_valid
    end

    it "allows the chat's recipient to send a message" do
      message = build(:message, chat: chat, sender: recipient)
      expect(message).to be_valid
    end

    it "does not allow a user outside the chat to send a message" do
      message = build(:message, chat: chat, sender: create(:user))

      expect(message).not_to be_valid
      expect(message.errors[:sender]).to include("can't send messages in this chat")
    end

    it "does not crash when the chat is missing" do
      message = build(:message, chat: nil, sender: sender)

      expect { message.valid? }.not_to raise_error
      expect(message.errors[:chat]).to include("must exist")
    end

    it "the database rejects a nil chat_id even without validations" do
      message = build(:message, chat: nil, sender: sender)
      expect { message.save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe 'publishing to RabbitMQ (after_create_commit)' do
    it "publishes the message with the full payload" do
      publisher = instance_double(RabbitmqPublisher, publish: nil)
      allow(RabbitmqPublisher).to receive(:new).and_return(publisher)
      message = create(:message, chat: chat, sender: recipient, content: "hello")

      expect(RabbitmqPublisher).to have_received(:new).with(
        message: hash_including(id: message.id, chat_id: chat.id, sender_id: recipient.id, content: "hello",
                                created_at: message.created_at)
      )
      expect(publisher).to have_received(:publish)
    end

    it "does not publish when the transaction rolls back" do
      allow(RabbitmqPublisher).to receive(:new)
      ActiveRecord::Base.transaction(requires_new: true) do
        create(:message, chat: chat, sender: sender)
        raise ActiveRecord::Rollback
      end

      expect(RabbitmqPublisher).not_to have_received(:new)
    end

    it "still saves the message and logs the error when publishing fails" do
      allow(RabbitmqPublisher).to receive(:new).and_raise(StandardError, "RabbitMQ is down")
      allow(Rails.logger).to receive(:error)
      message = build(:message, chat: chat, sender: sender)

      expect { message.save }.not_to raise_error
      expect(message).to be_persisted
      expect(Rails.logger).to have_received(:error).with(/RabbitMQ is down/)
    end
  end
end
