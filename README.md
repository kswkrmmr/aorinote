# あおりのて

## 本番環境URL

https://aorinote-frontend.onrender.com

送る言葉を AI が「ちょっとイラッとする煽り口調」に変えて相手に届ける、2人用のチャットアプリ。
とげのある言葉を優しく言い換える「あいのて」の逆をいくオマージュです。仲の良い2人がネタとして笑い合うためのもので、
容姿・属性へのからかい、脅し、差別的な表現などは AI に出させないようにしています。

## 主な機能

- ログイン ID・パスワードでの登録・ログイン
- ルーム作成と招待URL（ルームは2人まで）
- AI による煽り変換。変換結果は送信前に編集できる
- 煽りキャラの選択：ヤンキー・お嬢様・冷たい執事・屁理屈さん
- イライラボタン：相手の言葉にイラッとした回数を記録し、相手にも見える
- ログインせずに試せるお試しルーム（AI さんと10往復まで。会話は保存しない）
- メッセージのリアルタイム表示
- ルームごとの相手の呼び名、プロフィール編集、退会
- SNS で共有したときの OGP 画像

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

## 本番環境

[Render](https://render.com)（アプリ）と [Neon](https://neon.tech)（PostgreSQL）で動かします。姉妹アプリ「あいのて」と同じ構成です。

- 公開中の URL：フロント https://aorinote-frontend.onrender.com 、バックエンド https://aorinote-backend.onrender.com
- Neon のリージョンはシンガポール（Render とそろえている）。接続文字列は pooled ではない方（ホスト名に `-pooler` が付かない方）を使う。起動時のマイグレーションが失敗することがあるため
- OpenAI の API キーは姉妹アプリ「あいのて」と共有している。利用上限は2つのアプリの合計にかかる
- 無料プランなので、しばらく使わないと止まる。次に開くときは、起動に数十秒かかる

> [!IMPORTANT]
> **公開する前に、OpenAI の管理画面で利用上限を設定してください。** ログインなしのお試し画面の回数制限（10往復）は画面側で数えているだけなので、API を直接呼ばれると料金に歯止めがかかりません。

| サービス            | 種類                  | 中身                                                                                       |
| ------------------- | --------------------- | ------------------------------------------------------------------------------------------ |
| `aorinote-backend`  | Web Service（Docker） | Rails API と Action Cable。`backend/Dockerfile` でビルドし、起動時にマイグレーションも行う |
| `aorinote-frontend` | Static Site           | React のビルド結果。どのパスでも `index.html` を返す                                       |

設定はリポジトリ直下の `render.yaml`（Blueprint）にまとめてあります。

### 環境変数

| サービス | 名前                | 入れるもの                                    | 手に入れる場所                          |
| -------- | ------------------- | --------------------------------------------- | --------------------------------------- |
| backend  | `DATABASE_URL`      | PostgreSQL の接続文字列（`postgresql://...`） | Neon のプロジェクトの画面               |
| backend  | `OPENAI_API_KEY`    | OpenAI の API キー                            | OpenAI の管理画面（あおりのて用に作る） |
| backend  | `SECRET_KEY_BASE`   | Rails の秘密鍵                                | Render が自動で作る（入力不要）         |
| backend  | `FRONTEND_ORIGIN`   | フロントエンドの URL（末尾の `/` なし）       | Render の `aorinote-frontend` の画面    |
| backend  | `HTTP_PORT`         | `10000`                                       | `render.yaml` に書いてある（入力不要）  |
| frontend | `VITE_API_BASE_URL` | バックエンドの URL（末尾の `/` なし）         | Render の `aorinote-backend` の画面     |

- `SECRET_KEY_BASE` はログインのトークンにも使っています。**変えると、ログイン中の人が全員ログアウトされます。**
- `VITE_API_BASE_URL` はビルドのときに埋め込まれます。変えたらフロントエンドを再デプロイしてください。
- リアルタイム配信（Action Cable）は、サーバー1台の中で配る設定です。サーバーを2台以上にするときは `backend/config/cable.yml` を変えてください。

### 初回の公開手順

1. OpenAI の管理画面で利用上限を設定し、あおりのて用の API キーを作る
2. Neon でデータベースを作り、接続文字列をコピーする
3. Render の「New」→「Blueprint」でこのリポジトリを選び、上の表の値を入れる
4. 両方のサービスができたら、実際の URL で `FRONTEND_ORIGIN` と `VITE_API_BASE_URL` を確かめ、違っていれば直して再デプロイする

以後は、`main` に push すると自動でデプロイされます。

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
- **作業フォルダに関係ないファイルを置かない**。差分の行数には、コミットしていないファイル（画像など）も数えられる。素材の画像などは、リポジトリの外に置くか、別の PR でコミットする
- **AI の出力を確かめる issue では、実際の AI での確認を完了条件に入れる**。プロンプトは、ルールの言い回しや例文をそのまままねることがある。「〜しない」と書いた言い回しがかえって出やすくなることもあるので、変えたら実際に変換して数える
