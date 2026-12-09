class Room < ApplicationRecord
  MAIN_NAME = "Main".freeze

  has_many :messages, dependent: :destroy

  validates :name, presence: true, uniqueness: true

  # The room every user lands in after login. Created on first use, so a fresh
  # database (or the test DB) never needs a seed step for the app to work.
  # create_or_find_by! leans on the unique index, so two first requests at once can't both insert.
  def self.main
    find_by(name: MAIN_NAME) || create_or_find_by!(name: MAIN_NAME)
  end
end
