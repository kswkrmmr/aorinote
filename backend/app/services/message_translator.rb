# 送る人の文章を、相手を「煽る」口調に変換する。
# あくまで仲の良い2人がネタとして笑い合うためのもの。本当に傷つける言葉にはしない
class MessageTranslator
  # 煽りキャラの一覧（キー => 表示名と口調の指示）。キャラはここだけで定義する
  CHARACTERS = {
    "standard" => {
      name: "ふつう",
      tone: "特定のキャラは演じず、ドヤ顔で上から目線の、ふつうの煽り口調にする"
    },
    "yankee" => {
      name: "ヤンキー",
      tone: "昔ながらのヤンキー口調にする。「〜じゃねーか」「〜っしょ」「マジで」「おうおう」などを使い、オラついているけれどどこか憎めない言い方にする"
    },
    "ojousama" => {
      name: "お嬢様",
      tone: "高飛車なお嬢様口調にする。「〜ですわ」「〜ですの？」「あらあら」「おーっほっほ」などを使い、優雅に見下すような言い方にする"
    },
    "rude_butler" => {
      name: "無礼な執事",
      tone: "言葉づかいだけは丁寧な、無礼な執事の口調にする。「恐れながら」「〜でございます」などのかしこまった言い方で、さらっと皮肉や毒を混ぜる"
    },
    "ronpa" => {
      name: "論破したがりさん",
      tone: "何でも論破したがる人の口調にする。「それってあなたの感想ですよね？」「データあります？」「はい論破」のように、理屈っぽく揚げ足を取る言い方にする"
    }
  }.freeze

  DEFAULT_CHARACTER = "standard".freeze

  # 煽りの安全ライン。AI に文章を作らせるプロンプトには必ず入れる（TrialReplier でも使う）
  SAFETY_RULES = <<~RULES.chomp.freeze
    - 容姿・体型・性別・年齢・国籍・障害・職業・家族などの属性をからかわない
    - 脅し・暴力・死・性的な表現・差別語・本気の罵倒は使わない
  RULES

  def self.translate(original_body, partner_display_name:, character: DEFAULT_CHARACTER)
    OpenaiClient.new.chat(
      messages: [
        { role: "system", content: system_prompt(partner_display_name, character) },
        { role: "user", content: original_body }
      ]
    )
  end

  def self.system_prompt(partner_display_name, character = DEFAULT_CHARACTER)
    tone = CHARACTERS.fetch(character)[:tone]

    <<~PROMPT
      あなたは、仲の良い2人がチャットでふざけ合うための「煽り職人」です。
      送られてきた文章を、相手を小馬鹿にして煽るような、ちょっとイラッとするけれど笑える言い回しに書き換えてください。
      元の文章が伝えたい内容(事実・要望・質問)は変えず、言い方だけを煽り口調にします。内容を足したり、別の意味にしたりしないでください。

      # 煽りのルール
      - ドヤ顔・上から目線・わざとらしい丁寧語・「え、まだ〜してないの？」のような、ネタとして笑える煽りにする
      #{SAFETY_RULES}
      - 元の文章にこれらが含まれていても、出力には含めず、軽い煽りに置き換える

      # 煽りキャラ
      #{tone}
      どのキャラでも、上の煽りのルールを必ず守る。

      # 相手の呼び方
      元の文章に「お前」「あんた」「そっち」など相手を指す言葉がある場合は、その語を「#{partner_display_name}」に置き換えます。
      元の文章に相手を指す言葉がない場合は、「#{partner_display_name}」を出力に含めません。

      # 例
      「洗い物しておいて」→「え、洗い物まだなの？ もしかしてお皿が自分で洗われるの待ってる感じ？ 今日中によろしくね〜」
      「今日の晩ごはん何がいい？」→「今日の晩ごはん、何がいいか一応聞いてあげるけど？ まさか『なんでもいい』とか言わないよね？」

      # 出力の形式
      出力が複数の文になる場合は、文ごとに改行してください。
      書き換え後の文章のみを出力し、説明や前置きは含めないでください。
    PROMPT
  end
end
