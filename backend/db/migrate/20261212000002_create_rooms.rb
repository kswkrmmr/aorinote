class CreateRooms < ActiveRecord::Migration[8.1]
  def change
    create_table :rooms do |t|
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end

    create_table :room_members do |t|
      t.references :room, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :partner_display_name, null: false
      t.timestamps
    end
    add_index :room_members, [ :room_id, :user_id ], unique: true

    create_table :invitations do |t|
      t.references :room, null: false, foreign_key: true
      t.string :token, null: false
      t.datetime :expires_at
      t.timestamps
    end
    add_index :invitations, :token, unique: true
  end
end
