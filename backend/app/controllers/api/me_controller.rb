module Api
  class MeController < ApplicationController
    before_action :authenticate_user!

    OPTIONAL_BLANK_KEYS = %i[login_id password password_confirmation].freeze

    def show
      render json: me_json(current_user)
    end

    def update
      if changing_sensitive_fields? && !current_user.authenticate(params[:current_password])
        render json: { errors: [ "現在のパスワードが正しくありません" ] }, status: :unprocessable_entity
        return
      end

      if current_user.update(me_params)
        render json: me_json(current_user)
      else
        render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
      end
    end

    # 退会。メッセージは相手の記録でもあるため残し、本人の情報だけを消す
    def destroy
      current_user.withdraw!
      head :no_content
    end

    private

    def changing_sensitive_fields?
      params[:login_id].present? || params[:password].present?
    end

    def me_json(user)
      {
        id: user.id,
        nickname: user.nickname,
        login_id: user.login_id
      }
    end

    def me_params
      params.permit(:nickname, :login_id, :password, :password_confirmation).to_h.reject do |key, value|
        OPTIONAL_BLANK_KEYS.include?(key.to_sym) && value.blank?
      end
    end
  end
end
