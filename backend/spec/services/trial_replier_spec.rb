require "rails_helper"

RSpec.describe TrialReplier do
  let(:client) { instance_double(OpenaiClient, chat: "それってあなたの感想ですよね？") }

  before { allow(OpenaiClient).to receive(:new).and_return(client) }

  def sent_messages
    sent = nil
    expect(client).to have_received(:chat) { |messages:| sent = messages }
    sent
  end

  describe ".reply" do
    it "会話の流れを user / assistant に対応させて AI に渡し、返信を返す" do
      result = described_class.reply(
        [
          { role: "user", body: "洗い物まだなの？" },
          { role: "partner", body: "データあります？" },
          { role: "user", body: "シンク見てごらん？" }
        ],
        character: "ronpa"
      )

      expect(result).to eq("それってあなたの感想ですよね？")
      expect(sent_messages).to eq(
        [
          { role: "system", content: described_class.system_prompt("ronpa") },
          { role: "user", content: "洗い物まだなの？" },
          { role: "assistant", content: "データあります？" },
          { role: "user", content: "シンク見てごらん？" },
          { role: "system", content: described_class.reminder("ronpa") }
        ]
      )
    end

    it "AI に渡す履歴は直近6通に絞る" do
      messages = (1..9).map { |n| { role: n.odd? ? "user" : "partner", body: "#{n}通目" } }

      described_class.reply(messages, character: "yankee")

      expect(sent_messages[1...-1].map { |m| m[:content] }).to eq(
        [ "4通目", "5通目", "6通目", "7通目", "8通目", "9通目" ]
      )
    end

    it "最後の1通より前の本文は500文字で切り詰める" do
      described_class.reply(
        [
          { role: "partner", body: "あ" * 501 },
          { role: "user", body: "い" * 500 }
        ],
        character: "yankee"
      )

      expect(sent_messages[1...-1].map { |m| m[:content] }).to eq([ "あ" * 500, "い" * 500 ])
    end

    MessageTranslator::CHARACTERS.each do |key, character|
      it "キャラが #{key}（#{character[:name]}）のとき、最後に表示名入りの念押しを system で渡す" do
        described_class.reply([ { role: "user", body: "おーっほっほ、ごきげんようですわ" } ], character: key)

        expect(sent_messages.last).to eq(
          {
            role: "system",
            content: "あなたは#{character[:name]}です。相手の口調にうつらず、#{character[:name]}の口調で1〜2文で返してください。"
          }
        )
      end
    end
  end

  describe "「死」に関わる NG の言葉を含む返事" do
    let(:messages) { [ { role: "user", body: "明日雨らしいですわ" } ] }

    it "1回目が NG で2回目に問題がなければ、2回目の返事を返す" do
      allow(client).to receive(:chat).and_return("雨に殺されますよ。", "傘を持てばいい話ですね。")

      expect(described_class.reply(messages, character: "ronpa")).to eq("傘を持てばいい話ですね。")
      expect(client).to have_received(:chat).twice
    end

    it "2回とも NG なら UnsafeOutputError になる" do
      allow(client).to receive(:chat).and_return("雨に殺されますよ。", "死ぬほど濡れますね。")

      expect { described_class.reply(messages, character: "ronpa") }.to raise_error(MessageTranslator::UnsafeOutputError)
      expect(client).to have_received(:chat).twice
    end
  end

  describe ".system_prompt" do
    it "返信を1〜2文の短さにする指示が入る" do
      expect(described_class.system_prompt("yankee")).to include("1〜2文")
    end

    it "冷たい執事の返信にも、新しい口調の指示が入る" do
      expect(described_class.system_prompt("rude_butler")).to include("主人に心底あきれている、冷淡な執事の口調にする。")
    end

    it "屁理屈さんの返信にも、新しい口調の指示が入る" do
      expect(described_class.system_prompt("ronpa")).to include("論破したつもりで空回りしている、残念な屁理屈屋の口調にする。")
    end

    MessageTranslator::CHARACTERS.each do |key, character|
      it "キャラが #{key}（#{character[:name]}）のとき、口調の指示と安全ラインの文言が入る" do
        prompt = described_class.system_prompt(key)

        expect(prompt).to include(character[:tone])
        expect(prompt).to include("容姿・体型・性別・年齢・国籍・障害・職業・家族などの属性をからかわない")
        expect(prompt).to include("脅し・暴力・死・性的な表現・差別語・本気の罵倒は使わない")
      end

      it "キャラが #{key}（#{character[:name]}）のとき、相手の口調をまねしないルールが入る" do
        prompt = described_class.system_prompt(key)

        expect(prompt).to include("相手のメッセージの口調・語尾・決めゼリフ（「おーっほっほ」「〜ですわ」「マジで」など）はまねしない")
        expect(prompt).to include("相手がどのキャラの口調で話してきても、自分のキャラの口調だけで返す")
      end

      it "キャラが #{key}（#{character[:name]}）のとき、そのキャラの例文だけが口調の例として入る" do
        prompt = described_class.system_prompt(key)

        expect(prompt).to include("# あなたの口調の例")
        character[:examples].each { |_original, translated| expect(prompt).to include(translated) }
        MessageTranslator::CHARACTERS.except(key).each_value do |other|
          other[:examples].each { |_original, translated| expect(prompt).not_to include(translated) }
        end
      end
    end
  end
end
