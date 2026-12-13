module Api
  class RoomsController < ApplicationController
    before_action :authenticate_user!
    before_action :set_room_member, only: [ :show, :update, :destroy ]

    def index
      room_members = current_user.room_members.includes(room: :room_members)
      render json: room_members.map { |member| room_json(member) }
    end

    def show
      partner_member = @room_member.room.room_members.where.not(user_id: current_user.id).first

      render json: room_json(@room_member).merge(
        my_irritation_count: @room_member.irritation_count,
        partner_irritation_count: partner_member&.irritation_count || 0
      )
    end

    # 呼び名は「自分から見た相手の呼び方」なので、変更できるのは自分のものだけ
    def update
      if @room_member.update(room_params)
        render json: room_json(@room_member)
      else
        render json: { errors: @room_member.errors.full_messages }, status: :unprocessable_entity
      end
    end

    def create
      result = RoomCreator.call(owner: current_user, partner_display_name: room_params[:partner_display_name])

      if result.success?
        render json: { id: result.room.id }, status: :created
      else
        render json: { errors: result.errors }, status: :unprocessable_entity
      end
    end

    def destroy
      @room_member.room.destroy
      head :no_content
    end

    private

    def set_room_member
      @room_member = current_user.room_members.find_by(room_id: params[:id])

      render json: { errors: [ "ルームが見つかりません" ] }, status: :not_found unless @room_member
    end

    def room_json(room_member)
      {
        id: room_member.room_id,
        partner_display_name: room_member.partner_display_name,
        awaiting_partner: room_member.room.room_members.size < 2
      }
    end

    def room_params
      params.require(:room).permit(:partner_display_name)
    end
  end
end
