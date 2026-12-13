module Api
  class IrritationsController < ApplicationController
    before_action :authenticate_user!

    # イライラボタン。押すたびに自分の回数を1増やし、相手の画面にもすぐ反映する
    def create
      room_member = current_user.room_members.find_by(room_id: params[:room_id])

      unless room_member
        render json: { errors: [ "ルームが見つかりません" ] }, status: :not_found
        return
      end

      # 同時に押されても数がずれないよう、DB 上で加算する
      RoomMember.update_counters(room_member.id, irritation_count: 1)
      count = room_member.reload.irritation_count

      payload = { user_id: current_user.id, count: count }
      MessagesChannel.broadcast_to(room_member.room, payload.merge(type: "irritation"))
      render json: payload
    end
  end
end
