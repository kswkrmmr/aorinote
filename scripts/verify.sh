#!/usr/bin/env bash
# 合否判定（loop.config.json の verify）。ローカルでも CI でも同じこれを動かす。
#   フロントエンド：ホストの Node で lint → 整形チェック → テスト → ビルド
#   バックエンド　：Docker（compose）で rubocop → brakeman → rspec
# 1つでも失敗したら止まり、終了コードが 0 以外になる。
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== frontend"
(
  cd frontend
  # package-lock.json が変わったら入れ直す（node_modules の中の控えと比べる）
  if ! cmp -s package-lock.json node_modules/.package-lock.json 2>/dev/null; then
    npm ci
  fi
  npm run lint
  npm run format:check
  npm test
  npm run build
)

echo "== backend"
docker compose run --rm -T -e RAILS_ENV=test backend bash -c '
  set -e
  bundle check >/dev/null || bundle install
  bin/rails db:prepare >/dev/null
  bin/rubocop
  # bin/brakeman は「最新版でなければ失敗」になり、ネットワークと時期で結果が変わるので使わない
  bundle exec brakeman --no-pager --quiet
  bundle exec rspec
'
