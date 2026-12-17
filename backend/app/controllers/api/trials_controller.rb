module Api
  # ログインせずに AI を相手に試すための API。DB には何も保存しない
  class TrialsController < ApplicationController
    include AiErrorHandling

    PARTNER_DISPLAY_NAME = "AIさん".freeze
    ORIGINAL_BODY_MAX_LENGTH = 200

    def preview
      message = hash_param(params[:message])
      original_body = string_param(message[:original_body])
      character = message[:character].presence || MessageTranslator::DEFAULT_CHARACTER

      error = preview_error(original_body, character)
      return render_invalid(error) if error

      translated_body = handle_ai_error("AI変換に失敗しました。もう一度お試しください。") do
        MessageTranslator.translate(original_body, partner_display_name: PARTNER_DISPLAY_NAME, character: character)
      end
      return if performed?

      render json: { translated_body: translated_body }
    end

    def reply
      character = params[:character]
      messages = conversation

      error = reply_error(messages, character)
      return render_invalid(error) if error

      body = handle_ai_error("AIの返信に失敗しました。もう一度お試しください。") do
        TrialReplier.reply(messages, character: character)
      end
      return if performed?

      render json: { body: body }
    end

    private

    # 形が違うものは空として扱い、reply_error で弾く
    def conversation
      return [] unless params[:messages].is_a?(Array)

      params[:messages].map do |item|
        message = hash_param(item)
        { role: message[:role], body: string_param(message[:body]) }
      end
    end

    # 誰でも呼べる API なので、想定外の型が届いても例外にせず 422 で返せるようにする
    def hash_param(value)
      value.is_a?(ActionController::Parameters) ? value : {}
    end

    def string_param(value)
      value.is_a?(String) ? value : ""
    end

    def preview_error(original_body, character)
      return "本文を入力してください" if original_body.blank?
      return "本文は#{ORIGINAL_BODY_MAX_LENGTH}文字以内で入力してください" if original_body.length > ORIGINAL_BODY_MAX_LENGTH

      "煽りキャラが正しくありません" unless MessageTranslator::CHARACTERS.key?(character)
    end

    def reply_error(messages, character)
      return "煽りキャラが正しくありません" unless MessageTranslator::CHARACTERS.key?(character)
      return "メッセージがありません" if messages.empty?
      return "会話の形式が正しくありません" unless messages.all? { |message| TrialReplier::OPENAI_ROLES.key?(message[:role]) }
      return "空のメッセージがあります" if messages.any? { |message| message[:body].blank? }
      return "最後のメッセージが自分のものではありません" unless messages.last[:role] == "user"

      max_length = TrialReplier::BODY_MAX_LENGTH
      "メッセージは#{max_length}文字以内で入力してください" if messages.last[:body].length > max_length
    end

    def render_invalid(error)
      render json: { errors: [ error ] }, status: :unprocessable_entity
    end
  end
end
