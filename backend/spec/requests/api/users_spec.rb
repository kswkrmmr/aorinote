require "rails_helper"

RSpec.describe "Api::Users", type: :request do
  describe "POST /api/users" do
    it "ログインIDで登録でき、ログインIDを含むユーザー情報とトークンを返す" do
      expect {
        post "/api/users", params: { user: { nickname: "たろう", login_id: "Taro_01", password: "password123" } }
      }.to change(User, :count).by(1)

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body["user"]).to eq({ "id" => User.last.id, "nickname" => "たろう", "login_id" => "taro_01" })
      expect(body["token"]).to be_present
    end

    it "返したトークンで本人として認証できる" do
      post "/api/users", params: { user: { nickname: "たろう", login_id: "taro_01", password: "password123" } }
      token = JSON.parse(response.body)["token"]

      get "/api/me", headers: { "Authorization" => "Bearer #{token}" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["login_id"]).to eq("taro_01")
    end

    it "email を送っても使わず、ログインIDがなければ登録できない" do
      expect {
        post "/api/users", params: { user: { nickname: "たろう", email: "new@example.com", password: "password123" } }
      }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to include("ログインIDを入力してください")
    end

    it "不正な値ではエラーを返す" do
      expect {
        post "/api/users", params: { user: { nickname: "たろう", login_id: "x", password: "short" } }
      }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end
  end
end
