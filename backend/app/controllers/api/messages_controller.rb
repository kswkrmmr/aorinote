module Api
  class MessagesController < ApplicationController
    include AiErrorHandling

    before_action :authenticate_user!
    before_action :set_room

    def index
      render json: @room.messages.order(:created_at).map { |message| message_json(message) }
    end

    # 煽り変換の結果を返すだけで、保存はしない。送信前に本人が編集できるようにするため
    def preview
      original_body = preview_params[:original_body]

      if original_body.blank?
        render json: { errors: [ "本文を入力してください" ] }, status: :unprocessable_entity
        return
      end

      character = preview_params[:character].presence || MessageTranslator::DEFAULT_CHARACTER

      unless MessageTranslator::CHARACTERS.key?(character)
        render json: { errors: [ "煽りキャラが正しくありません" ] }, status: :unprocessable_entity
        return
      end

      translated_body = translate(original_body, character)
      return if performed?

      render json: { translated_body: translated_body }
    end

    def create
      message = @room.messages.build(create_params.merge(user: current_user))

      if message.save
        MessagesChannel.broadcast_to(@room, message_json(message))
        render json: message_json(message), status: :created
      else
        render json: { errors: message.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def translate(text, character)
      handle_ai_error("AI変換に失敗しました。もう一度お試しください。") do
        partner_display_name = @room.room_members.find_by(user: current_user).partner_display_name
        MessageTranslator.translate(text, partner_display_name: partner_display_name, character: character)
      end
    end

    def preview_params
      params.require(:message).permit(:original_body, :character)
    end

    def create_params
      params.require(:message).permit(:original_body, :translated_body)
    end

    def set_room
      @room = Room.joins(:room_members)
        .where(room_members: { user_id: current_user.id })
        .find_by(id: params[:room_id])

      render json: { errors: [ "ルームが見つかりません" ] }, status: :not_found unless @room
    end

    def message_json(message)
      {
        id: message.id,
        user_id: message.user_id,
        original_body: message.original_body,
        translated_body: message.translated_body
      }
    end
  end
end
