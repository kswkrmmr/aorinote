require "rails_helper"

RSpec.describe "Api::Irritations", type: :request do
  let(:user) { create(:user) }
  let(:partner) { create(:user) }
  let(:token) { JsonWebToken.encode(user_id: user.id) }
  let(:headers) { { "Authorization" => "Bearer #{token}" } }
  let(:room) { create(:room, owner: user) }
  let!(:my_member) { create(:room_member, room: room, user: user, partner_display_name: "妻") }

  describe "POST /api/rooms/:room_id/irritations" do
    it "押すと自分の回数が1増え、user_id と count が返る" do
      post "/api/rooms/#{room.id}/irritations", headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({ "user_id" => user.id, "count" => 1 })
      expect(my_member.reload.irritation_count).to eq(1)
    end

    it "押した回数だけ増え、上限はない" do
      my_member.update_columns(irritation_count: 999)

      post "/api/rooms/#{room.id}/irritations", headers: headers
      post "/api/rooms/#{room.id}/irritations", headers: headers

      expect(JSON.parse(response.body)).to eq({ "user_id" => user.id, "count" => 1001 })
      expect(my_member.reload.irritation_count).to eq(1001)
    end

    it "相手の回数は変わらない" do
      partner_member = create(:room_member, room: room, user: partner, partner_display_name: "夫")

      post "/api/rooms/#{room.id}/irritations", headers: headers

      expect(partner_member.reload.irritation_count).to eq(0)
    end

    it "相手がまだ参加していないルームでも押せる" do
      post "/api/rooms/#{room.id}/irritations", headers: headers

      expect(response).to have_http_status(:ok)
      expect(room.room_members.count).to eq(1)
    end

    it "押すと MessagesChannel に type: irritation が配信される" do
      expect {
        post "/api/rooms/#{room.id}/irritations", headers: headers
      }.to have_broadcasted_to(room).from_channel(MessagesChannel).with(
        "type" => "irritation", "user_id" => user.id, "count" => 1
      )
    end

    it "参加していないルームは 404 で、回数は増えない" do
      other_member = create(:room_member)

      post "/api/rooms/#{other_member.room_id}/irritations", headers: headers

      expect(response).to have_http_status(:not_found)
      expect(other_member.reload.irritation_count).to eq(0)
    end

    it "未ログインなら 401" do
      post "/api/rooms/#{room.id}/irritations"

      expect(response).to have_http_status(:unauthorized)
      expect(my_member.reload.irritation_count).to eq(0)
    end
  end
end
