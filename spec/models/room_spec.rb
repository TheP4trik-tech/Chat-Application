require 'rails_helper'

RSpec.describe Room, type: :model do
  describe 'validations' do
    subject { build(:room) }

    it { should have_many(:messages).dependent(:destroy) }
    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name) }

    it "the database rejects a duplicate name even without validations" do
      create(:room, name: "Lobby")
      expect { build(:room, name: "Lobby").save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "the database rejects a nil name even without validations" do
      expect { build(:room, name: nil).save(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe '.main' do
    it "creates the main room the first time" do
      expect { Room.main }.to change(Room, :count).by(1)
      expect(Room.main.name).to eq(Room::MAIN_NAME)
    end

    it "returns the same room afterwards" do
      first = Room.main
      expect { expect(Room.main).to eq(first) }.not_to change(Room, :count)
    end
  end
end
