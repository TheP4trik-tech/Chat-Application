require 'rails_helper'

RSpec.describe Message, type: :model do
  describe 'associations' do
    it { should belong_to(:chat) }
    it { should belong_to(:sender).class_name('User') }
  end

  describe 'validations' do
    it { should validate_presence_of(:content) }
  end

  describe 'length validations' do
    it { should validate_length_of(:content).is_at_least(1).is_at_most(1000) }
  end



  describe 'custom validations' do
  it "should be valid with valid attributes and allows user to send message in chat he is in" do
    user = create(:user)
    chat = create(:chat, sender: user, recipient: create(:user))
    message = build(:message, chat: chat, sender: user)
    expect(message).to be_valid
  end
  describe 'after_commit' do
    it "should not trigger after_commit :forward_message_to_rabbitmq if message is not valid" do
      user = create(:user)
      message = build(:message, chat: nil, sender: user)
      expect(message).not_to receive(:forward_message_to_rabbitmq)
      message.save
    end

    it "should publish message to RabbitMQ with correct format" do
      user = create(:user)
      chat = create(:chat, sender: create(:user), recipient: user)

      publisher = instance_double(RabbitmqPublisher, publish: nil)
      allow(RabbitmqPublisher).to receive(:new).and_return(publisher)
      message = create(:message, chat: chat, sender: user, content: "hello")

      expect(RabbitmqPublisher).to have_received(:new).with(
        message: hash_including(id: message.id, chat_id: chat.id, sender_id: user.id, content: "hello")
      )
      expect(publisher).to have_received(:publish)
    end
    it "should trigger forward_message_to_rabbitmq after save, but rescue when publish fails" do
      user = create(:user)
      chat = create(:chat, sender: create(:user), recipient: user)
      message = build(:message, chat: chat, sender: user)
      allow(RabbitmqPublisher).to receive(:new).and_raise(StandardError, "RabbitMQ is down")
      allow(Rails.logger).to receive(:error)
      expect { message.save }.not_to raise_error
      expect(message).to be_persisted
      expect(RabbitmqPublisher).to have_received(:new)
      expect(Rails.logger).to have_received(:error)
    end
  end
  end

  it "Should not allow user to send message into chat he is not in" do
    user = create(:user)
    chat = create(:chat, sender: create(:user), recipient: create(:user))
    message = build(:message, chat: chat, sender: user)
    expect(message).not_to be_valid
  end

  it "should allow chat recipient to send message in chat he is in" do
    user = create(:user)
    chat = create(:chat, sender: create(:user), recipient: user)
    message = build(:message, chat: chat, sender: user)
    expect(message).to be_valid
  end
end
