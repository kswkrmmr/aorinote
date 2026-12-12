#!/usr/bin/env node
// PostToolUse(Edit|Write) フック：編集したファイルを Prettier で整形する。
// Prettier は frontend/ に入っているので、frontend/ の中のファイルだけを、frontend/ の設定で整形する。
// Ruby（backend/）は rubocop が Docker の中でしか動かず遅いため、ここでは整形しない（合否判定の rubocop で検出する）。
// Prettier が入っていなければ何もしない（--no でダウンロードさせない）。
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import path from "node:path";

const input = JSON.parse(readFileSync(0, "utf8"));
const file = input.tool_input?.file_path;
const projectDir = process.env.CLAUDE_PROJECT_DIR || process.cwd();
const frontendDir = path.join(projectDir, "frontend");

if (
  file &&
  path.resolve(file).startsWith(frontendDir + path.sep) &&
  /\.(m?[jt]sx?|json|css|md|ya?ml)$/.test(file)
) {
  spawnSync("npx", ["--no", "prettier", "--write", "--ignore-unknown", file], {
    cwd: frontendDir,
    stdio: "ignore",
  });
}
