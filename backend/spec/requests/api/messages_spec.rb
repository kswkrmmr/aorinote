require "rails_helper"

RSpec.describe "Api::Messages", type: :request do
  let(:user) { create(:user) }
  let(:token) { JsonWebToken.encode(user_id: user.id) }
  let(:headers) { { "Authorization" => "Bearer #{token}" } }
  let(:room) { create(:room, owner: user) }
  let(:room_member) { create(:room_member, room: room, user: user, partner_display_name: "妻") }

  describe "GET /api/rooms/:room_id/messages" do
    it "returns the messages for the room in creation order" do
      room_member
      older_message = create(:message, room: room, user: user, original_body: "原文1", translated_body: "変換後1", created_at: 1.day.ago)
      newer_message = create(:message, room: room, user: user, original_body: "原文2", translated_body: "変換後2")

      get "/api/rooms/#{room.id}/messages", headers: headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq(
        [
          { "id" => older_message.id, "user_id" => user.id, "original_body" => "原文1", "translated_body" => "変換後1" },
          { "id" => newer_message.id, "user_id" => user.id, "original_body" => "原文2", "translated_body" => "変換後2" }
        ]
      )
    end

    it "returns not_found for a room the current user is not a member of" do
      other_room = create(:room)

      get "/api/rooms/#{other_room.id}/messages", headers: headers

      expect(response).to have_http_status(:not_found)
    end

    it "returns unauthorized without a token" do
      room_member
      get "/api/rooms/#{room.id}/messages"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "POST /api/rooms/:room_id/messages/preview" do
    before do
      room_member
      allow(MessageTranslator).to receive(:translate).and_return("煽り口調に変換された文章")
    end

    it "returns the AI-translated text without creating a message" do
      expect {
        post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "なんで私ばっかり家事してるの？" } }, headers: headers
      }.not_to change(Message, :count)

      expect(MessageTranslator).to have_received(:translate).with("なんで私ばっかり家事してるの？", partner_display_name: "妻", character: "yankee")
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({ "translated_body" => "煽り口調に変換された文章" })
    end

    it "character を渡すと、そのキャラで変換する" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "洗い物しておいて", character: "rude_butler" } }, headers: headers

      expect(MessageTranslator).to have_received(:translate).with("洗い物しておいて", partner_display_name: "妻", character: "rude_butler")
      expect(response).to have_http_status(:ok)
    end

    it "character を省略するとヤンキー（yankee）で変換する" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "洗い物しておいて" } }, headers: headers

      expect(MessageTranslator).to have_received(:translate).with("洗い物しておいて", partner_display_name: "妻", character: "yankee")
    end

    it "なくした「ふつう」（standard）は 422 を返し、AI を呼ばない" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "洗い物しておいて", character: "standard" } }, headers: headers

      expect(MessageTranslator).not_to have_received(:translate)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to eq([ "煽りキャラが正しくありません" ])
    end

    it "一覧にないキャラは 422 を返し、AI を呼ばない" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "洗い物しておいて", character: "unknown" } }, headers: headers

      expect(MessageTranslator).not_to have_received(:translate)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to eq([ "煽りキャラが正しくありません" ])
    end

    it "returns unprocessable_entity with a blank original_body without calling the AI" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "" } }, headers: headers

      expect(MessageTranslator).not_to have_received(:translate)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "returns bad_gateway when the AI translation fails" do
      allow(MessageTranslator).to receive(:translate).and_raise(StandardError, "boom")

      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "なんで私ばっかり家事してるの？" } }, headers: headers

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "logs the underlying exception when the AI translation fails" do
      allow(MessageTranslator).to receive(:translate).and_raise(StandardError, "boom")
      allow(Rails.logger).to receive(:error)

      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "なんで私ばっかり家事してるの？" } }, headers: headers

      expect(Rails.logger).to have_received(:error).with(/StandardError: boom/)
    end

    it "returns not_found for a room the current user is not a member of" do
      other_room = create(:room)

      post "/api/rooms/#{other_room.id}/messages/preview", params: { message: { original_body: "テスト" } }, headers: headers

      expect(response).to have_http_status(:not_found)
    end

    it "returns unauthorized without a token" do
      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "テスト" } }

      expect(response).to have_http_status(:unauthorized)
    end

    it "AI の出力が2回とも NG の言葉を含むと 502 とエラーの文を返す" do
      allow(MessageTranslator).to receive(:translate).and_call_original
      client = instance_double(OpenaiClient, chat: "天気に殺されるぞ。")
      allow(OpenaiClient).to receive(:new).and_return(client)

      post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "明日雨らしいよ" } }, headers: headers

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to eq([ "AI変換に失敗しました。もう一度お試しください。" ])
    end

    context "when the OpenAI API call itself fails" do
      around do |example|
        original_key = ENV["OPENAI_API_KEY"]
        ENV["OPENAI_API_KEY"] = "test-api-key"
        example.run
        ENV["OPENAI_API_KEY"] = original_key
      end

      before do
        allow(MessageTranslator).to receive(:translate).and_call_original
      end

      it "returns bad_gateway when the API responds with a rate limit error" do
        stub_request(:post, "https://api.openai.com/v1/chat/completions").to_return(
          status: 429,
          headers: { "Content-Type" => "application/json" },
          body: { error: { message: "Rate limit exceeded", type: "rate_limit_error" } }.to_json
        )

        post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "なんで私ばっかり家事してるの？" } }, headers: headers

        expect(response).to have_http_status(:bad_gateway)
      end

      it "returns bad_gateway when the API times out" do
        stub_request(:post, "https://api.openai.com/v1/chat/completions").to_timeout

        post "/api/rooms/#{room.id}/messages/preview", params: { message: { original_body: "なんで私ばっかり家事してるの？" } }, headers: headers

        expect(response).to have_http_status(:bad_gateway)
      end
    end
  end

  describe "POST /api/rooms/:room_id/messages" do
    before { room_member }

    it "creates a message with the given original and translated text" do
      expect {
        post "/api/rooms/#{room.id}/messages",
          params: { message: { original_body: "なんで私ばっかり家事してるの？", translated_body: "煽り口調に変換された文章" } },
          headers: headers
      }.to change(Message, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)).to eq(
        {
          "id" => Message.last.id,
          "user_id" => user.id,
          "original_body" => "なんで私ばっかり家事してるの？",
          "translated_body" => "煽り口調に変換された文章"
        }
      )
    end

    it "broadcasts the created message to the room's channel" do
      expect {
        post "/api/rooms/#{room.id}/messages",
          params: { message: { original_body: "なんで私ばっかり家事してるの？", translated_body: "煽り口調に変換された文章" } },
          headers: headers
      }.to have_broadcasted_to(room).from_channel(MessagesChannel).with { |data|
        expect(data).to eq(
          "id" => Message.last.id,
          "user_id" => user.id,
          "original_body" => "なんで私ばっかり家事してるの？",
          "translated_body" => "煽り口調に変換された文章"
        )
      }
    end

    it "returns unprocessable_entity with a blank translated_body" do
      expect {
        post "/api/rooms/#{room.id}/messages",
          params: { message: { original_body: "なんで私ばっかり家事してるの？", translated_body: "" } },
          headers: headers
      }.not_to change(Message, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "returns not_found for a room the current user is not a member of" do
      other_room = create(:room)

      post "/api/rooms/#{other_room.id}/messages",
        params: { message: { original_body: "テスト", translated_body: "テスト" } },
        headers: headers

      expect(response).to have_http_status(:not_found)
    end

    it "returns unauthorized without a token" do
      post "/api/rooms/#{room.id}/messages", params: { message: { original_body: "テスト", translated_body: "テスト" } }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
