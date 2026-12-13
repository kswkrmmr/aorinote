# イライラボタンを押した回数を、ルームの参加者ごとに数える
class AddIrritationCountToRoomMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :room_members, :irritation_count, :integer, default: 0, null: false
  end
end
