require "rails_helper"

RSpec.describe MessageTranslator do
  describe ".translate" do
    it "sends the system prompt with the partner's display name and the original text, returning the AI response" do
      client = instance_double(OpenaiClient)
      allow(OpenaiClient).to receive(:new).and_return(client)
      allow(client).to receive(:chat).and_return("え、洗い物まだなの？")

      result = described_class.translate("洗い物しておいて", partner_display_name: "妻")

      expect(result).to eq("え、洗い物まだなの？")
      expect(client).to have_received(:chat).with(
        messages: [
          { role: "system", content: MessageTranslator.system_prompt("妻") },
          { role: "user", content: "洗い物しておいて" }
        ]
      )
    end

    it "選んだキャラの口調の指示が入ったシステムプロンプトを送る" do
      client = instance_double(OpenaiClient)
      allow(OpenaiClient).to receive(:new).and_return(client)
      allow(client).to receive(:chat).and_return("洗い物まだかよ")

      described_class.translate("洗い物しておいて", partner_display_name: "妻", character: "yankee")

      expect(client).to have_received(:chat).with(
        messages: [
          { role: "system", content: MessageTranslator.system_prompt("妻", "yankee") },
          { role: "user", content: "洗い物しておいて" }
        ]
      )
    end
  end

  describe "CHARACTERS" do
    it "ふつう・ヤンキー・お嬢様・冷たい執事・屁理屈さんの5つを定義している" do
      expect(described_class::CHARACTERS.transform_values { |c| c[:name] }).to eq(
        "standard" => "ふつう",
        "yankee" => "ヤンキー",
        "ojousama" => "お嬢様",
        "rude_butler" => "冷たい執事",
        "ronpa" => "屁理屈さん"
      )
    end
  end

  describe ".system_prompt" do
    it "embeds the given partner display name" do
      expect(described_class.system_prompt("妻")).to include("「妻」に置き換えます")
    end

    it "instructs not to add the display name when the original has no word for the partner" do
      expect(described_class.system_prompt("妻")).to include("「妻」を出力に含めません")
    end

    it "forbids attacks on personal attributes and threats so the teasing stays a joke" do
      prompt = described_class.system_prompt("妻")

      expect(prompt).to include("容姿・体型・性別・年齢・国籍・障害・職業・家族などの属性をからかわない")
      expect(prompt).to include("脅し・暴力・死・性的な表現・差別語・本気の罵倒は使わない")
    end

    it "キャラを省略すると「ふつう」の口調の指示が入る" do
      expect(described_class.system_prompt("妻")).to eq(described_class.system_prompt("妻", "standard"))
      expect(described_class.system_prompt("妻")).to include(described_class::CHARACTERS["standard"][:tone])
    end

    MessageTranslator::CHARACTERS.each do |key, character|
      context "キャラが #{key}（#{character[:name]}）のとき" do
        let(:prompt) { described_class.system_prompt("妻", key) }

        it "そのキャラの口調の指示が入る" do
          expect(prompt).to include(character[:tone])
        end

        it "ほかのキャラの口調の指示は入らない" do
          described_class::CHARACTERS.except(key).each_value do |other|
            expect(prompt).not_to include(other[:tone])
          end
        end

        it "「# 例」にそのキャラの例文がすべて入り、ほかのキャラの変換後の例文は入らない" do
          examples = prompt[/# 例\n(.*?)\n\n#/m, 1]

          character[:examples].each do |original, translated|
            expect(examples).to include("「#{original}」→「#{translated}」")
          end
          described_class::CHARACTERS.except(key).each_value do |other|
            other[:examples].each { |_original, translated| expect(prompt).not_to include(translated) }
          end
        end

        it "主語を取り違えないようにする指示が入る" do
          expect(prompt).to include("元の文章は、送る人が相手に伝えたい言葉です。あなたへの話しかけではないので、返事や受け答えにしないでください。")
          expect(prompt).to include("主語を取り違えないでください。「遅くなる」「忘れた」「ごめん」のように主語のない報告や謝罪は、送る人自身のことです。")
        end

        it "安全ラインの文言が入っている" do
          expect(prompt).to include("容姿・体型・性別・年齢・国籍・障害・職業・家族などの属性をからかわない")
          expect(prompt).to include("脅し・暴力・死・性的な表現・差別語・本気の罵倒は使わない")
          expect(prompt).to include("どのキャラでも、上の煽りのルールを必ず守る")
        end
      end
    end

    it "どのキャラにも例文がある" do
      expect(described_class::CHARACTERS.values).to all(include(examples: be_present))
    end

    it "冷たい執事は、感情を込めず淡々と突き放す口調の指示になる" do
      expect(described_class.system_prompt("妻", "rude_butler")).to include(
        "主人に心底あきれている、冷淡な執事の口調にする。敬語は完璧だが、感情を込めず、淡々と短く言い切る。相手のだめなところを、事実を報告するように静かに突き放す。感嘆符・絵文字・「〜」は使わず、はしゃいだ言い方やおどけた言い方をしない"
      )
    end

    it "屁理屈さんは、ずれた理屈で空回りする口調の指示になる" do
      expect(described_class.system_prompt("妻", "ronpa")).to include(
        "論破したつもりで空回りしている、残念な屁理屈屋の口調にする。「ですます」で、大げさな理屈・怪しい統計・無理のあるたとえのどれか1つを自信満々に持ち出すが、どこかずれていて笑える。相手を見下しながら、自分の理屈の穴には気づかない。「統計的に」「僕調べ」などの決まり文句に頼らず、理屈の種類を毎回変える。短くまとめる"
      )
    end

    it "一覧にないキャラは KeyError になる" do
      expect { described_class.system_prompt("妻", "unknown") }.to raise_error(KeyError)
    end
  end
end
