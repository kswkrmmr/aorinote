require "rails_helper"

RSpec.describe "Api::Sessions", type: :request do
  let!(:user) { create(:user, login_id: "taro_01", password: "password123") }

  describe "POST /api/login" do
    it "正しいログインIDとパスワードでトークンを返す" do
      post "/api/login", params: { login_id: "taro_01", password: "password123" }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["token"]).to be_present
      expect(body["user"]).to eq({ "id" => user.id, "nickname" => user.nickname, "login_id" => "taro_01" })
    end

    it "ログインIDの大文字小文字や前後の空白が違ってもログインできる" do
      post "/api/login", params: { login_id: "  TARO_01 ", password: "password123" }

      expect(response).to have_http_status(:ok)
    end

    it "email を送ってもログインには使わない" do
      post "/api/login", params: { email: "taro_01", password: "password123" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "パスワードが違えば unauthorized を返す" do
      post "/api/login", params: { login_id: "taro_01", password: "wrongpassword" }

      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)["errors"]).to eq([ "ログインIDまたはパスワードが正しくありません" ])
    end

    it "退会したアカウントではログインできない" do
      user.withdraw!

      post "/api/login", params: { login_id: "taro_01", password: "password123" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "存在しないログインIDでは unauthorized を返す" do
      post "/api/login", params: { login_id: "nobody", password: "password123" }

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /api/logout" do
    it "returns no content" do
      delete "/api/logout"

      expect(response).to have_http_status(:no_content)
    end
  end
end
