class Chat < ApplicationRecord
  belongs_to :sender, class_name: "User"
  belongs_to :recipient, class_name: "User"
  has_many :messages, dependent: :destroy
  validates :sender, :recipient, presence: true

  # User cant have a chat with himself
  validates :recipient_id, comparison: { other_than: :sender_id }
  # If there is a chat between these users, it must be unique
  validate :unique_user_pair, on: :create

  # Chats between two users, whichever of them started it
  scope :between, ->(user_id, other_id) {
    where(sender_id: user_id, recipient_id: other_id).or(where(sender_id: other_id, recipient_id: user_id))
  }

  # "Open chat": the existing chat with that person, or a new one. Not saved if invalid
  # (check persisted?); previously_new_record? tells a new chat from an existing one.
  #
  # Race: when both people click at the same moment, both requests find nothing and pass
  # unique_user_pair; the unique index then stops the second insert. That request returns
  # the chat the first one just created instead of failing with a 500.
  def self.open_between(user, other_id)
    between(user.id, other_id).first || create(sender: user, recipient_id: other_id)
  rescue ActiveRecord::RecordNotUnique
    between(user.id, other_id).first!
  end

  def users
    [ sender, recipient ]
  end

  private

  def unique_user_pair
    return if sender_id.blank? || recipient_id.blank?

    duplicate = Chat.between(sender_id, recipient_id).where.not(id: id).exists?

    errors.add(:base, "a chat between these users already exists") if duplicate
  end
end
