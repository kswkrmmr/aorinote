#!/usr/bin/env node
// PostToolUse(Edit|Write) フック：編集したファイルを Prettier で整形する。
// Prettier が入っていないプロジェクトでは何もしない（--no でダウンロードさせない）。
// 別の整形ツール（rubocop -a、ruff format など）を使うなら、ここを書き換える。
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";

const input = JSON.parse(readFileSync(0, "utf8"));
const file = input.tool_input?.file_path;
if (file && /\.(m?[jt]sx?|json|css|md|ya?ml)$/.test(file)) {
  spawnSync("npx", ["--no", "prettier", "--write", "--ignore-unknown", file], {
    stdio: "ignore",
  });
}
