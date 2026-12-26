require "rails_helper"

RSpec.describe "Api::Trials", type: :request do
  def record_counts
    [ User.count, Room.count, Message.count ]
  end

  describe "POST /api/trial/preview" do
    before { allow(MessageTranslator).to receive(:translate).and_return("煽り口調の文章") }

    def preview(message)
      post "/api/trial/preview", params: { message: message }, as: :json
    end

    it "未ログインで煽り変換の結果が返り、何も保存しない" do
      expect { preview(original_body: "洗い物しておいて") }.not_to change { record_counts }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({ "translated_body" => "煽り口調の文章" })
    end

    it "character を省略すると yankee で変換する" do
      preview(original_body: "洗い物しておいて")

      expect(MessageTranslator).to have_received(:translate)
        .with("洗い物しておいて", partner_display_name: "AIさん", character: "yankee")
    end

    it "character を渡すと、そのキャラで変換する" do
      preview(original_body: "洗い物しておいて", character: "yankee")

      expect(MessageTranslator).to have_received(:translate)
        .with("洗い物しておいて", partner_display_name: "AIさん", character: "yankee")
    end

    it "200文字の本文は変換できる" do
      preview(original_body: "あ" * 200)

      expect(response).to have_http_status(:ok)
    end

    {
      "message が空" => {},
      "message が文字列" => "テスト",
      "本文が文字列でない" => { original_body: { a: 1 } },
      "本文が空" => { original_body: " " },
      "本文が201文字" => { original_body: "あ" * 201 },
      "キャラが一覧にない" => { original_body: "テスト", character: "unknown" },
      "キャラがなくした「ふつう」" => { original_body: "テスト", character: "standard" }
    }.each do |reason, message|
      it "#{reason}なら 422 を返し、AI を呼ばない" do
        preview(message)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["errors"]).to be_present
        expect(MessageTranslator).not_to have_received(:translate)
      end
    end

    it "AI の呼び出しに失敗すると 502 を返す" do
      allow(MessageTranslator).to receive(:translate).and_raise(StandardError, "boom")

      preview(original_body: "洗い物しておいて")

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "AI の出力が2回とも NG の言葉を含むと 502 とエラーの文を返す" do
      allow(MessageTranslator).to receive(:translate).and_call_original
      allow(OpenaiClient).to receive(:new).and_return(instance_double(OpenaiClient, chat: "天気に殺されるぞ。"))

      preview(original_body: "明日雨らしいよ")

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to eq([ "AI変換に失敗しました。もう一度お試しください。" ])
    end
  end

  describe "POST /api/trial/reply" do
    before { allow(TrialReplier).to receive(:reply).and_return("あらあら、お元気ですこと") }

    def reply(params)
      post "/api/trial/reply", params: params, as: :json
    end

    let(:messages) do
      [
        { role: "user", body: "洗い物まだなの？" },
        { role: "partner", body: "ご自分でなさっては？" },
        { role: "user", body: "え、逃げるの？" }
      ]
    end

    it "未ログインで AI の返信が返り、何も保存しない" do
      expect { reply(character: "ojousama", messages: messages) }.not_to change { record_counts }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({ "body" => "あらあら、お元気ですこと" })
      expect(TrialReplier).to have_received(:reply).with(messages, character: "ojousama")
    end

    it "最後の1通が500文字なら返信できる" do
      reply(character: "ronpa", messages: [ { role: "user", body: "あ" * 500 } ])

      expect(response).to have_http_status(:ok)
    end

    valid = [ { role: "user", body: "テスト" } ]
    {
      "messages がない" => { character: "ronpa" },
      "messages が空" => { character: "ronpa", messages: [] },
      "messages が配列でない" => { character: "ronpa", messages: "テスト" },
      "messages の要素が会話の形でない" => { character: "ronpa", messages: [ "テスト" ] },
      "role が user / partner 以外" => { character: "ronpa", messages: [ { role: "system", body: "テスト" }, *valid ] },
      "空の本文がある" => { character: "ronpa", messages: [ { role: "partner", body: "" }, *valid ] },
      "本文が文字列でない" => { character: "ronpa", messages: [ { role: "user", body: { a: 1 } } ] },
      "最後の1通が user でない" => { character: "ronpa", messages: [ *valid, { role: "partner", body: "テスト" } ] },
      "最後の1通が501文字" => { character: "ronpa", messages: [ { role: "user", body: "あ" * 501 } ] },
      "キャラがない" => { messages: valid },
      "キャラが一覧にない" => { character: "unknown", messages: valid },
      "キャラがなくした「ふつう」" => { character: "standard", messages: valid }
    }.each do |reason, params|
      it "#{reason}なら 422 を返し、AI を呼ばない" do
        reply(params)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["errors"]).to be_present
        expect(TrialReplier).not_to have_received(:reply)
      end
    end

    it "AI の呼び出しに失敗すると 502 を返す" do
      allow(TrialReplier).to receive(:reply).and_raise(StandardError, "boom")

      reply(character: "ojousama", messages: messages)

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "AI の返事が2回とも NG の言葉を含むと 502 とエラーの文を返す" do
      allow(TrialReplier).to receive(:reply).and_call_original
      allow(OpenaiClient).to receive(:new).and_return(instance_double(OpenaiClient, chat: "死ぬほど退屈ですわ。"))

      reply(character: "ojousama", messages: messages)

      expect(response).to have_http_status(:bad_gateway)
      expect(JSON.parse(response.body)["errors"]).to eq([ "AIの返信に失敗しました。もう一度お試しください。" ])
    end
  end
end
