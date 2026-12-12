# loop-kit

Claude Code で **ループエンジニアリング** をするためのテンプレート。
AI エージェントが issue を1つずつ取り、テスト → 実装 → 検証 → レビュー → PR 作成までを繰り返す。人間は仕様の判断とマージに集中する。

散歩ルートアプリ「俺についてこい（oretsui）」の開発で育てた仕組みを、アプリに依存しない形で切り出したもの。

## 入っているもの

| ファイル                              | 役割                                                                                        |
| ------------------------------------- | ------------------------------------------------------------------------------------------- |
| `CLAUDE.md`                           | ループのルール・禁止事項・完了の定義。前半（アプリの説明・技術構成・規約）は自分で書く      |
| `.claude/skills/loop-iteration/`      | 1周分の手順。`/loop /loop-iteration` で動く                                                 |
| `.claude/agents/reviewer.md`          | 実装した本人とは別のコンテキストで判定するレビュー役                                        |
| `.claude/hooks/`                      | main への push・force push・マージ・`.env` の読み書きなどをブロック。編集後の自動整形       |
| `.claude/settings.json`               | 許可するコマンドと、フックの登録                                                            |
| `scripts/loop-guard/`                 | 見張り役。回数・時間の判定（終了条件 A〜G）、次の issue 選び、PR のマージ待ち（`watch-pr`） |
| `loop.config.json`                    | 合否判定のコマンド（既定は `npm run verify`）                                               |
| `.github/workflows/ci.yml`            | 仕組み自体のテストと、アプリの合否判定を CI で動かす                                        |
| `.github/ISSUE_TEMPLATE/loop-task.md` | ループに任せる issue のひな形（目的・仕様の決定・完了条件）                                 |
| `scripts/setup-labels.sh`             | ループで使うラベルを GitHub に作る                                                          |

必要なもの：Node.js 22 以上、[GitHub CLI](https://cli.github.com/)（`gh auth login` 済み）、Claude Code。

## 新しいアプリを始める手順

### 1. テンプレートからリポジトリを作る

```bash
gh repo create <アプリ名> --private --template kswkrmmr/loop-kit --clone
cd <アプリ名>
bash scripts/setup-labels.sh
```

### 2. アプリのひな形を作り、合否判定のコマンドを決める

`create-next-app`・`rails new` などでアプリを作り、lint・型チェック・テストを **1つのコマンド** で全部動かせるようにする。

- Node のアプリ：`package.json` に `"verify": "npm run lint && npm run typecheck && npm run test"` のような script を作る
- それ以外：`loop.config.json` の `verify` を書き換える（例：`"bin/rails test && bundle exec rubocop"`）

このコマンドが、ループにとって **唯一の合否判定** になる。ここで確かめていないことは、ループは確かめない。

### 3. `CLAUDE.md` の前半と CI を書く

- `CLAUDE.md` の `TODO` を埋める（アプリの説明、技術構成とテストの置き場所、コーディング規約）
- `.github/workflows/ci.yml` の `verify` ジョブを、アプリの技術構成に合わせる
- Prettier を使わないなら `.claude/hooks/format.mjs` を書き換える（使わないままでも害はない）

ここまでを main にコミットして push する（最初の1回だけは人間が直接 push する）。

### 4. リハーサルする

いきなり本番の issue を任せず、まず小さな issue でループが最後まで回るかを確かめる。

1. 小さな issue を作り（例：「トップページに見出しを出す」）、`rehearsal` と `loop:ready` を付ける
2. Claude Code で `/loop /loop-iteration` を実行する
3. PR ができたら中身を確認してマージする。ループは片付けをして次の issue へ進む

### 5. 本番の開発

1. やりたいことを issue に書く（ひな形「ループに任せる作業」を使う）
2. 仕様を決めて issue に書き、`loop:ready` を付ける
3. `/loop /loop-iteration` を実行し、PR ができたら確認してマージする

止まったときは、issue に判断をコメントしてから `node scripts/loop-guard/cli.mjs resume <番号>` → `/loop /loop-iteration` で再開する。

## うまく回すためのコツ（oretsui で分かったこと）

- **仕様は人間が決めてから渡す**。迷いそうな点は issue の「仕様の決定」に先に書く。ループに判断させると、止まるか、勝手な機能が増える
- **完了条件はテストで確かめられる形に**。「E2E：〜」「ユニット：〜」と書くと、レビュー役がそのテストを探して判定する
- **1 issue は小さく**。30分・差分500行を超えると止まる。大きいものは分ける
- **実際に使って気づいたことを issue にする**。使ってみた感想 → 仕様を決める → `loop:ready`、の繰り返しが一番速い
- 終了条件の値（回数・時間）は `scripts/loop-guard/core.mjs` の `LIMITS` で変えられる

## 仕組み自体のテスト

```bash
node --test scripts/loop-guard/*.test.mjs .claude/hooks/*.test.mjs
```
