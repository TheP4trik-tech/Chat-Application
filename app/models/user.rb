class User < ApplicationRecord
  include Devise::JWT::RevocationStrategies::JTIMatcher
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :recoverable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable, :validatable, :jwt_authenticatable, jwt_revocation_strategy: self

  # SVG is left out on purpose: it can carry scripts. The model check below uses the blob's
  # content_type, which Active Storage may take from the browser; AvatarsController also
  # sniffs the real bytes before saving, so a renamed text file can't get in.
  AVATAR_CONTENT_TYPES = %w[image/png image/jpeg image/webp image/gif].freeze
  AVATAR_MAX_SIZE = 2.megabytes
  AVATAR_TYPE_ERROR = "Avatar must be a PNG, JPEG, WebP or GIF image".freeze

  validates :first_name, :last_name, presence: true

  # No image library (vips/ImageMagick) is installed, so the original is stored and
  # the browser crops it round. Removing it falls back to the initials avatar.
  has_one_attached :avatar
  validate :avatar_must_be_a_small_image

  has_many :initiated_chats, class_name: "Chat", foreign_key: "sender_id", dependent: :destroy
  has_many :received_chats, class_name: "Chat", foreign_key: "recipient_id", dependent: :destroy
  # Room messages aren't removed with the chats above; without this the sender_id FK blocks account deletion
  has_many :sent_messages, class_name: "Message", foreign_key: "sender_id", dependent: :destroy

  # Their RabbitMQ inbox queue exists from signup, so messages sent before their first
  # WebSocket connection already wait for them (see UserInbox)
  after_create_commit :create_inbox
  after_destroy_commit :delete_inbox

  # JWT payload config, dont need to make seperate API call for first_name
  def jwt_payload
    super.merge("first_name" => first_name)
  end

  # Relative URL (served through Vite's /rails proxy), or nil → frontend shows initials
  def avatar_url
    return unless avatar.attached?

    Rails.application.routes.url_helpers.rails_blob_path(avatar, only_path: true)
  end

  # What other people may see about a user. Used everywhere a user goes out as JSON
  # (login, chats, room messages, live payloads), so avatar_url is never missing somewhere.
  def public_attributes
    { id: id, first_name: first_name, last_name: last_name, avatar_url: avatar_url }
  end

  private

  # Like publishing: RabbitMQ being down must never break signup or account deletion
  def create_inbox
    UserInbox.declare(id)
  rescue StandardError => e
    Rails.logger.error "Could not create inbox for user #{id}: #{e.class}: #{e.message}"
  end

  def delete_inbox
    UserInbox.delete(id)
  rescue StandardError => e
    Rails.logger.error "Could not delete inbox for user #{id}: #{e.class}: #{e.message}"
  end

  def avatar_must_be_a_small_image
    return unless avatar.attached?

    unless avatar.blob.content_type.in?(AVATAR_CONTENT_TYPES)
      errors.add(:avatar, "must be a PNG, JPEG, WebP or GIF image")
    end
    errors.add(:avatar, "must be smaller than 2 MB") if avatar.blob.byte_size > AVATAR_MAX_SIZE
  end
end
