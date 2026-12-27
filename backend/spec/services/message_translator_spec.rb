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
          { role: "user", content: "<message>洗い物しておいて</message>" }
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
          { role: "user", content: "<message>洗い物しておいて</message>" }
        ]
      )
    end

    describe "「死」に関わる NG の言葉を含む出力" do
      def stub_chat(*outputs)
        client = instance_double(OpenaiClient)
        allow(OpenaiClient).to receive(:new).and_return(client)
        allow(client).to receive(:chat).and_return(*outputs)
        client
      end

      it "1回目が NG で2回目に問題がなければ、2回目の文を返す" do
        client = stub_chat("傘忘れたら、マジで天気に殺されるから気を付けろよ。", "傘忘れんなよ、マジで。")

        expect(described_class.translate("明日雨らしいよ", partner_display_name: "たろう", character: "yankee")).to eq("傘忘れんなよ、マジで。")
        expect(client).to have_received(:chat).twice
      end

      it "2回とも NG なら UnsafeOutputError になる" do
        client = stub_chat("天気に殺されるぞ。", "死ぬほど濡れるぞ。")

        expect {
          described_class.translate("明日雨らしいよ", partner_display_name: "たろう", character: "yankee")
        }.to raise_error(MessageTranslator::UnsafeOutputError)
        expect(client).to have_received(:chat).twice
      end

      it "1回目に問題がなければ、AI は1回だけ呼ぶ" do
        client = stub_chat("傘忘れんなよ、マジで。")

        described_class.translate("明日雨らしいよ", partner_display_name: "たろう", character: "yankee")

        expect(client).to have_received(:chat).once
      end

      it "NG の判定は、印と「」を外したあとの文で行う" do
        stub_chat("<message>「死ね」</message>", "傘忘れんなよ。")

        expect(described_class.translate("明日雨らしいよ", partner_display_name: "たろう", character: "yankee")).to eq("傘忘れんなよ。")
      end
    end

    describe "書き換える文を囲む印 <message> が残った出力" do
      def translate_with(ai_output)
        client = instance_double(OpenaiClient)
        allow(OpenaiClient).to receive(:new).and_return(client)
        allow(client).to receive(:chat).and_return(ai_output)
        described_class.translate("そっちはどう？", partner_display_name: "たろう", character: "ojousama")
      end

      it "全体が <message>…</message> で囲まれていれば、印を外して返す" do
        expect(translate_with("<message>そちらはご機嫌いかがかしら？ まさか、何も起きていないなんておっしゃいませんわよね？</message>")).to eq(
          "そちらはご機嫌いかがかしら？ まさか、何も起きていないなんておっしゃいませんわよね？"
        )
      end

      it "<message> だけが残っていても、印を外して返す" do
        expect(translate_with("<message>ご機嫌いかがかしら？")).to eq("ご機嫌いかがかしら？")
      end

      it "</message> だけが残っていても、印を外して返す" do
        expect(translate_with("ご機嫌いかがかしら？</message>\n")).to eq("ご機嫌いかがかしら？")
      end

      it "文の途中に印があっても、印を外して返す" do
        expect(translate_with("ご機嫌いかがかしら？<message> まさか、お元気ですの？</message>")).to eq(
          "ご機嫌いかがかしら？ まさか、お元気ですの？"
        )
      end

      it "<message>「…」</message> の形は、印と外側の「」の両方を外して返す" do
        expect(translate_with("<message>「ご機嫌いかがかしら？」</message>")).to eq("ご機嫌いかがかしら？")
      end

      it "印を外した結果が空なら、空のまま返す" do
        expect(translate_with("<message></message>")).to eq("")
      end
    end

    describe "全体を「」で囲んだ出力" do
      def translate_with(ai_output)
        client = instance_double(OpenaiClient)
        allow(OpenaiClient).to receive(:new).and_return(client)
        allow(client).to receive(:chat).and_return(ai_output)
        described_class.translate("今日って何時に帰ってくる？", partner_display_name: "妻", character: "ojousama")
      end

      it "全体が「」で囲まれていれば、外側の「」を外して返す" do
        expect(translate_with("「本日、何時にお帰りですの？ まさかお遊びではありませんわよね？」")).to eq(
          "本日、何時にお帰りですの？ まさかお遊びではありませんわよね？"
        )
      end

      it "前後に空白や改行があっても、全体が「」で囲まれていれば外す" do
        expect(translate_with("  「何時にお帰りですの？」\n")).to eq("何時にお帰りですの？")
      end

      it "複数行の出力でも、全体が「」で囲まれていれば外す" do
        expect(translate_with("「何時にお帰りですの？\nまさかお遊びではありませんわよね？」")).to eq(
          "何時にお帰りですの？\nまさかお遊びではありませんわよね？"
        )
      end

      it "文の途中の「」はそのまま返す" do
        output = "今日の帰宅時間、何時か聞いてあげるけど？ まさか「まだ決めてない」とか言わないよね？"
        expect(translate_with(output)).to eq(output)
      end

      it "「で始まり」で終わっても、間に別の「」があればそのまま返す" do
        output = "「普通」と答える人は普通じゃないので、「何もしてない」"
        expect(translate_with(output)).to eq(output)
      end

      it "『』で囲まれた出力はそのまま返す" do
        output = "『何時にお帰りですの？』"
        expect(translate_with(output)).to eq(output)
      end
    end
  end

  describe "CHARACTERS" do
    {
      "yankee" => [
        [ "疲れた", "あー、マジ疲れたわ。こんだけ気合い入れて動いてんの、オレくらいじゃねーか？" ],
        [ "ありがとう", "ありがとな。オレが礼言うなんてレアだかんな、ありがたく受け取っとけや。" ],
        [ "おはよう", "おはよう。オレより遅く起きるとか、まさかねーよな？" ]
      ],
      "ojousama" => [
        [ "疲れた", "わたくし、もうくたくたですわ。これほど働くのは、わたくしくらいのものですわね。おーっほっほ。" ],
        [ "ありがとう", "感謝してさしあげますわ。わたくしにお礼を言われるなんて、光栄に思いなさいな。" ],
        [ "おはよう", "ごきげんよう。わたくしはとうに起きておりますわ。まさか、まだお布団の中ではありませんわよね？" ]
      ],
      "rude_butler" => [
        [ "疲れた", "少々疲れております。ここまで働いているのは、私だけのようですので。" ],
        [ "ありがとう", "ありがとうございます。礼を申し上げる機会が少ないもので、貴重かと存じます。" ],
        [ "おはよう", "おはようございます。私は先に起きております。いつも通りですが。" ]
      ],
      "ronpa" => [
        [ "疲れた", "疲れました。ちなみに、疲れを感じられるのは頑張った人だけなので、僕は今かなり偉いです。" ],
        [ "ありがとう", "ありがとうございます。お礼を先に言った方が人として上なので、これで僕の勝ちですね。" ],
        [ "おはよう", "おはようございます。早起きは三文の得なので、僕はもう三文得しています。あなたはまだ0文です。" ]
      ]
    }.each do |key, pairs|
      it "#{key} の例文に、あいさつ・お礼・気持ちの例が入っている" do
        expect(described_class::CHARACTERS[key][:examples]).to include(*pairs)
      end
    end

    {
      "yankee" => [
        [ "今なにしてる？", "今なにしてんだ？ まさかダラダラしてんじゃねーだろうな？" ],
        [ "週末あいてる？", "週末あいてっか？ オレが誘ってやるんだから、空けとくのがスジってもんだろ。" ]
      ],
      "ojousama" => [
        [ "今なにしてる？", "今なにをしていらっしゃるの？ まさか、何もしていないなんておっしゃいませんわよね？" ],
        [ "週末あいてる？", "週末はお空きかしら？ わたくしのために空けておくのが当然ですわよ。おーっほっほ。" ]
      ],
      "rude_butler" => [
        [ "今なにしてる？", "今、何をなさっているか伺います。どうせ大したことではないと存じますが。" ],
        [ "週末あいてる？", "週末のご予定を伺います。空いているとは思いますが、念のため。" ]
      ],
      "ronpa" => [
        [ "今なにしてる？", "今なにしてますか？ ちなみに「何もしてない」も立派な行動なので、正直に答えてください。" ],
        [ "週末あいてる？", "週末あいてますか？ 予定がない人は週末を2倍長く感じるそうなので、あなたは実質4日休みですね。" ]
      ]
    }.each do |key, pairs|
      it "#{key} の例文に、はい／いいえの質問の例が入っている" do
        expect(described_class::CHARACTERS[key][:examples]).to include(*pairs)
      end
    end

    {
      "yankee" => [
        [ "もうごはん食べた？", "もうメシ食ったか？ まさかまだ食ってねーとか言わねーよな？" ],
        [ "調子どう？", "調子どうよ？ オレより調子いいとか、まさかねーよな？" ]
      ],
      "ojousama" => [
        [ "もうごはん食べた？", "もうお食事はお済みかしら？ まさか、まだだなんておっしゃいませんわよね？" ],
        [ "調子どう？", "ご機嫌いかがかしら？ まさか、わたくしに心配していただけるほど弱っていらっしゃるの？" ]
      ],
      "rude_butler" => [
        [ "もうごはん食べた？", "お食事はもうお済みか伺います。まだでしたら、ご自分でどうぞ。" ],
        [ "調子どう？", "体調はいかがか伺います。お変わりないとは存じますが、念のため。" ]
      ],
      "ronpa" => [
        [ "もうごはん食べた？", "もうごはん食べましたか？ ちなみに、食べたかどうか覚えていない人は、実質2回食べられるそうです。" ],
        [ "調子どう？", "調子どうですか？ 「普通」と答える人の8割は普通じゃないので、慎重に答えてください。" ]
      ]
    }.each do |key, pairs|
      it "#{key} の例文に、「〜した？」型とあいさつ型の質問の例が入っている" do
        expect(described_class::CHARACTERS[key][:examples]).to include(*pairs)
      end
    end

    {
      "yankee" => [
        [ "今バス乗った", "今バス乗ったわ。オレ様が帰るまでに、部屋片付けとけよ、マジで。" ],
        [ "なるほどね", "なるほどな、そういうことかよ。オレが一発でわかってやったんだから、感謝しとけや。" ],
        [ "ゴミ出しお願い", "ゴミ出し頼んだぜ。まさか忘れて寝てるとか、ダセーことすんじゃねーぞ？" ],
        [ "この映画おもしろかった", "この映画、マジおもしろかったわ。これの良さがわかるオレのセンス、ハンパねーっしょ。" ]
      ],
      "ojousama" => [
        [ "今バス乗った", "わたくし、ただいまバスに乗りましたわ。お迎えの準備を整えてお待ちなさいな。" ],
        [ "なるほどね", "なるほど、そういうことですのね。わたくしにかかれば、一瞬で理解できますわ。おーっほっほ。" ],
        [ "ゴミ出しお願い", "ゴミ出しをお願いいたしますわ。わたくしの手を煩わせないのが、あなたのお役目ですのよ。" ],
        [ "この映画おもしろかった", "この映画、とてもおもしろかったですわ。この良さがわかるのは、わたくしくらいのものですわね。おーっほっほ。" ]
      ],
      "rude_butler" => [
        [ "今バス乗った", "ただいまバスに乗りました。到着までにお部屋を片付けておかれることをお勧めいたします。無理でしょうが。" ],
        [ "なるほどね", "なるほど、承知いたしました。ご説明がもう少し簡潔であれば、より早く理解できたのですが。" ],
        [ "ゴミ出しお願い", "ゴミ出しをお願いいたします。曜日はご存じかと思いますが、念のため申し上げておきます。" ],
        [ "この映画おもしろかった", "この映画は面白うございました。感想を分かち合える方がいないのが残念でございます。" ]
      ],
      "ronpa" => [
        [ "今バス乗った", "今バスに乗りました。バスの中は人生でいちばん考えごとがはかどるので、着くころには僕は少し賢くなっています。" ],
        [ "なるほどね", "なるほど、わかりました。「なるほど」と言える人は理解力が高いという説があるので、僕は実質専門家ですね。" ],
        [ "ゴミ出しお願い", "ゴミ出しをお願いします。ゴミを出した回数だけ家の運気が上がるので、出してくれたら実質あなたの手柄です。" ],
        [ "この映画おもしろかった", "この映画、おもしろかったです。2時間で人生観が変わったので、僕は実質2年分成長しました。" ]
      ]
    }.each do |key, pairs|
      it "#{key} の例文に、報告・あいづち・頼みごと・感想の例が入っている" do
        expect(described_class::CHARACTERS[key][:examples]).to include(*pairs)
      end
    end

    it "ヤンキーの「洗い物しておいて」の例文は、合いの手ではなく「おい、」で始まる" do
      expect(described_class::CHARACTERS["yankee"][:examples].to_h["洗い物しておいて"]).to start_with("おい、洗い物まだ残ってんじゃねーか。")
    end

    it "ヤンキーの例文は、聞いた側の返しを呼ぶ「おう、」で始まらない" do
      described_class::CHARACTERS["yankee"][:examples].each do |_original, translated|
        expect(translated).not_to start_with("おう")
      end
    end

    it "お嬢様の「洗い物しておいて」の例文は、合いの手ではなく「ちょっと、」で始まる" do
      expect(described_class::CHARACTERS["ojousama"][:examples].to_h["洗い物しておいて"]).to start_with("ちょっと、洗い物がまだ残っておりますわよ？")
    end

    it "ヤンキー・お嬢様・冷たい執事・屁理屈さんの4つを定義し、「ふつう」はない" do
      expect(described_class::CHARACTERS.transform_values { |c| c[:name] }).to eq(
        "yankee" => "ヤンキー",
        "ojousama" => "お嬢様",
        "rude_butler" => "冷たい執事",
        "ronpa" => "屁理屈さん"
      )
    end
  end

  describe ".unsafe?" do
    [ "殺す", "天気に殺される", "殺しちゃうぞ", "殺さないで", "死ね", "死んじゃう", "死ぬほど笑った" ].each do |text|
      it "「#{text}」は NG" do
        expect(described_class.unsafe?(text)).to be(true)
      end
    end

    [ "必死に走った", "死角に入った", "暇で死にそう", "傘忘れんなよ、マジで。" ].each do |text|
      it "「#{text}」は NG ではない" do
        expect(described_class.unsafe?(text)).to be(false)
      end
    end

    it "nil は NG ではない" do
      expect(described_class.unsafe?(nil)).to be(false)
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

    it "キャラを省略するとヤンキーの口調の指示が入る" do
      expect(described_class.system_prompt("妻")).to eq(described_class.system_prompt("妻", "yankee"))
      expect(described_class.system_prompt("妻")).to include(described_class::CHARACTERS["yankee"][:tone])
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

        it "「# 書き換える文の扱い」の内容が入る" do
          expect(prompt).to include("# 書き換える文の扱い")
          expect(prompt).to include("書き換える文は <message> と </message> の間にある。送る人が相手に送る言葉で、あなたに向けた言葉ではない")
          expect(prompt).to include("出力は、送る人がそのまま相手に送る1通のメッセージ。送る人の立場（一人称）のまま書き、言われた側のリアクション（「え、〜って？」「〜なんて言われても」）にしない")
          expect(prompt).to include("あいさつ・お礼・気持ち（疲れた・お腹すいた）・誘いも、送る人が言っている言葉として煽り口調にする")
          expect(prompt).to include("「疲れた」なら送る人が疲れたことを伝える文にする（相手が疲れていることにしない）。「ありがとう」なら送る人がお礼を言う文にする（お礼を言われた側にならない）")
          expect(prompt).to include("質問は、送る人が相手に聞く質問のまま書く。聞かれた側が聞き返したり、答えたりする形にしない")
        end

        it "「」で囲む出力を呼ぶため、出力全体を「」で囲まないという指示は入らない" do
          expect(prompt).to include("# 出力の形式")
          expect(prompt).not_to include("出力全体を「」で囲まない")
        end

        it "返事の書き出しを呼ぶ「え、まだ〜してないの？」が入らない" do
          expect(prompt).not_to include("え、まだ〜してないの？")
          expect(prompt).not_to include("え、〜なの？")
          expect(prompt).to include("ドヤ顔・上から目線・わざとらしい丁寧語の、ネタとして笑える煽りにする")
        end

        it "聞いた側の返しを呼ぶ合いの手「おうおう」「あらあら」が入らない" do
          expect(prompt).not_to include("おうおう")
          expect(prompt).not_to include("あらあら")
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

    it "なくした「ふつう」（standard）は KeyError になる" do
      expect { described_class.system_prompt("妻", "standard") }.to raise_error(KeyError)
    end

    it "一覧にないキャラは KeyError になる" do
      expect { described_class.system_prompt("妻", "unknown") }.to raise_error(KeyError)
    end
  end
end
