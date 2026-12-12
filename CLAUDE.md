# あおりのて（aorinote）

2人用のチャットアプリ。送る言葉を AI がちょっとイラッとする「煽り口調」に変えて相手に届ける。
とげのある言葉を優しく言い換える姉妹アプリ「あいのて」（`../ainote`）の逆をいくオマージュ。仲の良い2人がネタとして笑い合うためのもの。

ループエンジニアリング（AI エージェントの自律ループ）で開発している。

## 技術構成

- `frontend/`：React 19 + Vite + JavaScript（TypeScript ではない）+ Tailwind CSS v4 + shadcn/ui。lint は oxlint、整形は Prettier
- `backend/`：Rails 8.1（API モード）+ PostgreSQL。認証は JWT（`Authorization: Bearer`）、リアルタイム表示は Action Cable（`MessagesChannel`）
- AI：OpenAI API（gpt-4o-mini）。呼び出しは `backend/app/services/openai_client.rb` に集める
- 開発環境：Docker Compose（`db` / `backend` / `frontend`）。手元の Ruby は使わず、Rails のコマンドは `docker compose run --rm backend ...` で動かす
- テストの置き場所（レビュー役もここを見て判定する）
  - フロントエンド：Vitest + Testing Library。`frontend/src/**/*.test.{js,jsx}`（テスト対象の隣に置く）。API は `fetch` をモックする
  - バックエンド：RSpec。`backend/spec/{models,requests,services,channels}/`。OpenAI は `allow(...).to receive` か WebMock でモックする
- 主なデータ：`users` / `rooms`（2人で1組）/ `room_members`（`partner_display_name`＝自分から見た相手の呼び名）/ `invitations` / `messages`（`original_body` 原文・`translated_body` 煽り変換後）

### 煽り変換の安全ライン（仕様）

- ネタとして笑える煽りに限る。容姿・属性・家族などへのからかい、脅し・暴力・性的表現・差別語・本気の罵倒は出さない
- この方針はプロンプト（`backend/app/services/message_translator.rb`）に書き、spec で文言を確かめている。プロンプトを変えるときもこのルールは外さない

## コマンド

| コマンド                                                                               | 内容                                                                                                                                  |
| -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `bash scripts/verify.sh`                                                               | フロント（oxlint・Prettier・Vitest・build）→ バック（rubocop・brakeman・RSpec）。**唯一の合否判定**（`loop.config.json` の `verify`） |
| `node scripts/loop-guard/cli.mjs <cmd>`                                                | ループの見張り役（回数・時間の判定）                                                                                                  |
| `node --test scripts/loop-guard/*.test.mjs .claude/hooks/*.test.mjs`                   | 見張り役とフック自体のテスト                                                                                                          |
| `docker compose up -d`                                                                 | 開発サーバー起動（画面 http://localhost:5173 、API http://localhost:3000 ）                                                           |
| `docker compose run --rm backend bin/rails g migration ...`                            | Rails のコマンドはコンテナで動かす                                                                                                    |
| `docker compose run --rm -e RAILS_ENV=test backend bundle exec rspec spec/xxx_spec.rb` | バックエンドのテストを一部だけ動かす                                                                                                  |
| `cd frontend && npm test`                                                              | フロントエンドのテスト（ホストの Node で動く）                                                                                        |

## 開発ループ

`/loop /loop-iteration` で、issue を1つずつ自律的に進める。手順は `.claude/skills/loop-iteration/SKILL.md`。

### 処理順（ラベルで決める）

人間が仕様を確認して `loop:ready` ラベルを付けた issue だけに着手する。次の issue は `node scripts/loop-guard/cli.mjs next` で決める。

1. `rehearsal`（ループのリハーサル用）
2. `priority:high`（先にやってほしいもの）
3. それ以外

同じ順位の中では番号の小さい順。順番を変えたいときは `priority:high` を付け外しする（CLAUDE.md の変更や PR は要らない）。
リハーサルで止まった issue は本番のループを止めない。

### ラベル

`loop:ready` → `loop:in-progress` → `loop:review` →（人間がマージ）→ close
止まったら `loop:stopped`。人間が判断をコメントし、`node scripts/loop-guard/cli.mjs resume <番号>` → `/loop /loop-iteration` で再開する。
人間が担当する issue は `human-task`

### ルール

- **1周で扱う issue は1つだけ**。PR を作ったら、人間がマージするまで次へ進まない
- **自律範囲は issue の中だけ**。仕様に判断が必要なら、issue に質問を書いて停止する
- issue に書かれていない機能を足さない。気づいた改善点は PR の本文に「提案」として書く
- 完了条件ごとに、先にテストを書く
- 外部 API はテストでモックする。テストが実 API や API キーに依存しないこと
- 回数・時間の判定は `loop-guard` に任せる。自分で数えない

### 完了の定義

1. `loop-guard verify` が CONTINUE（= 合否判定のコマンドが全通過）
2. `reviewer` サブエージェントが `VERDICT: PASS`
3. PR を作成し（`Closes #番号`）、CI が通過

### 終了条件（失敗で止める）

`scripts/loop-guard/core.mjs` の `LIMITS` で機械的に判定する。

|     | 条件                                                                 |
| --- | -------------------------------------------------------------------- |
| A   | 同じエラーが2回連続                                                  |
| B   | 1 issue で検証失敗が合計5回                                          |
| C   | 1 issue に30分以上                                                   |
| D   | レビュー役 FAIL が2回連続                                            |
| E   | コードで直せない失敗（API キー不足・クォータ・ネットワーク）→ 即停止 |
| F   | CI 失敗が2回                                                         |
| G   | 差分が500行超（ロックファイルを除く）                                |

### 禁止事項

- テストの削除・skip・期待値の緩和で検証を通すこと
- issue と無関係に lint / 型チェック / テストの設定、`loop.config.json`、`.claude/`、`scripts/loop-guard/`、`.github/` を変更すること
- 型エラーや lint エラーを、無効化のコメントや `any` などで黙らせること
- `.env*`（`.env.example` 以外）を読む・書くこと。API キーをコードに書くこと
- main への直接 push、force push、PR のマージ、issue のクローズ（hooks でもブロックしている）

## コーディング規約

- コメント・テスト名・UI の文言は日本語
- ブランチ名は `issue-<番号>-<英語の短い説明>`（`main` という単語を含めない）

- API は `backend/app/controllers/api/` に置き、JSON を返す。エラーは `{ errors: [...] }` の形で返す
- ビジネスロジックや AI 呼び出しはサービスクラス（`backend/app/services/`）に分ける。AI の失敗は `AiErrorHandling` で 502/503 にする
- DB の変更はマイグレーションで行い、`backend/db/schema.rb` もコミットする
- フロントの API 呼び出しは `frontend/src/lib/api.js` の `useApi` / `apiFetch` を使う。純粋なロジックは `frontend/src/lib/` に置く
- 相手に関わる変化（新しいメッセージなど）をリアルタイムで見せるときは、Action Cable で配信する
