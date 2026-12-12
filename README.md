# あおりのて

送る言葉を AI が「ちょっとイラッとする煽り口調」に変えて相手に届ける、2人用のチャットアプリ。
とげのある言葉を優しく言い換える「あいのて」の逆をいくオマージュです。仲の良い2人がネタとして笑い合うためのもので、
容姿・属性へのからかい、脅し、差別的な表現などは AI に出させないようにしています。

## 主な機能

- メールアドレス・パスワードでの登録・ログイン
- ルーム作成と招待URL（ルームは2人まで）
- AI による煽り変換。変換結果は送信前に編集できる
- メッセージのリアルタイム表示
- ルームごとの相手の呼び名、プロフィール編集、退会

これから追加する予定の機能（issue で管理）：煽りキャラ選択、イライラボタン

## 技術構成

| カテゴリ       | 技術                                                        |
| -------------- | ----------------------------------------------------------- |
| フロントエンド | React 19 + Vite + Tailwind CSS v4 + shadcn/ui（JavaScript） |
| バックエンド   | Rails 8.1（API モード）+ PostgreSQL + Action Cable          |
| AI             | OpenAI API（gpt-4o-mini）                                   |
| 開発環境       | Docker Compose                                              |
| テスト         | Vitest + Testing Library / RSpec                            |

## ローカルでの動かし方

必要なもの：Docker、Node.js 22 以上

```bash
cp backend/.env.example backend/.env   # OPENAI_API_KEY を書く
docker compose up -d
docker compose run --rm backend bin/rails db:prepare
```

ブラウザで http://localhost:5173 を開く（API は http://localhost:3000 ）。

## 合否判定（テスト・lint）

```bash
bash scripts/verify.sh
```

フロントエンド（oxlint・Prettier・Vitest・ビルド）とバックエンド（rubocop・brakeman・RSpec）をまとめて動かします。CI も同じスクリプトを使います。

## 開発の進め方（ループエンジニアリング）

テンプレート [loop-kit](https://github.com/kswkrmmr/loop-kit) を使い、AI エージェントが issue を1つずつ「テスト → 実装 → 検証 → レビュー → PR 作成」まで進めます。人間は仕様の判断とマージを担当します。

1. やりたいことを issue に書く（ひな形「ループに任せる作業」を使う）
2. 仕様を決めて issue に書き、`loop:ready` ラベルを付ける
3. Claude Code で `/loop /loop-iteration` を実行する
4. PR ができたら確認してマージする

ルール・終了条件・禁止事項は [CLAUDE.md](CLAUDE.md) にあります。止まったときは、issue に判断をコメントしてから `node scripts/loop-guard/cli.mjs resume <番号>` → `/loop /loop-iteration` で再開します。

### うまく回すためのコツ

- **仕様は人間が決めてから渡す**。迷いそうな点は issue の「仕様の決定」に先に書く
- **完了条件はテストで確かめられる形に**。「ユニット：〜」「RSpec：〜」と書くと、レビュー役がそのテストを探して判定する
- **1 issue は小さく**。30分・差分500行を超えると止まる。大きいものは分ける
