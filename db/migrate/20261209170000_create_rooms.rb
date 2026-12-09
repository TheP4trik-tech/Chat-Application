class CreateRooms < ActiveRecord::Migration[8.1]
  def change
    create_table :rooms do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :rooms, :name, unique: true

    # A message now lives either in a private chat or in a room, never both, never neither.
    change_column_null :messages, :chat_id, true
    add_reference :messages, :room, foreign_key: true, null: true
    add_check_constraint :messages, "num_nonnulls(chat_id, room_id) = 1", name: "messages_chat_xor_room"
  end
end
