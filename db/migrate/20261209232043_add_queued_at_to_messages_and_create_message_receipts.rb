class AddQueuedAtToMessagesAndCreateMessageReceipts < ActiveRecord::Migration[8.1]
  def change
    # When the message entered RabbitMQ (null if publishing failed or it predates this column)
    add_column :messages, :queued_at, :datetime

    # When a user's inbox consumer handed the message to their browser(s): one row per reader
    create_table :message_receipts do |t|
      t.references :message, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :delivered_at, null: false
    end
    add_index :message_receipts, %i[message_id user_id], unique: true
  end
end
