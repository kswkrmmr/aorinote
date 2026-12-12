#!/usr/bin/env bash
# 開発ループで使うラベルを GitHub に作る（すでにあれば色と説明を上書き）。
# 使い方: bash scripts/setup-labels.sh   （gh にログインし、リポジトリのフォルダで実行）
set -euo pipefail

label() { gh label create "$1" --color "$2" --description "$3" --force; }

label "loop:ready"       "0E8A16" "ループが着手してよい"
label "loop:in-progress" "FBCA04" "ループが作業中"
label "loop:review"      "1D76DB" "PR作成済み・人間の確認待ち"
label "loop:stopped"     "B60205" "ループが終了条件に当たって停止した。人間の対応待ち"
label "rehearsal"        "BFD4F2" "ループのリハーサル用。処理順より優先して着手"
label "priority:high"    "B60205" "ループが優先して着手する（loop:ready と一緒に付ける）"
label "human-task"       "D93F0B" "人間が担当する作業（ループは着手しない）"
