module Api
  class UsersController < ApplicationController
    def create
      user = User.new(user_params)

      if user.save
        token = JsonWebToken.encode(user_id: user.id)
        render json: { token: token, user: { id: user.id, nickname: user.nickname, login_id: user.login_id } },
               status: :created
      else
        render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def user_params
      params.require(:user).permit(:nickname, :login_id, :password, :password_confirmation)
    end
  end
end
