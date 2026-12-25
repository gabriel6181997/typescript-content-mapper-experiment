#!/usr/bin/env bash
# 1回分の試行の結果を記録する。
#
# 使い方:
#   scripts/record-trial.sh <試行名>
#
# やること:
#   1. 差分を results/<試行名>.diff に保存
#   2. 型チェックとテストを実行し、出力を results/<試行名>.check.log に保存
#   3. Claude Code の会話ログを results/<試行名>.transcript.jsonl にコピー
#   4. results/<試行名>.md を作成（自動で分かる項目は記入済み）
#   5. results/results.csv に1行追加
set -Eeuo pipefail
trap 'echo "エラーで停止しました（${LINENO}行目）" >&2' ERR

NAME="${1:-}"
if [[ -z "$NAME" ]]; then
  echo "使い方: scripts/record-trial.sh <試行名>" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TRIALS_DIR="${TRIALS_DIR:-$ROOT/../content-mapper-trials}"
TRIAL="$(cd "$TRIALS_DIR" && pwd)/$NAME"
RESULTS="$ROOT/results"

if [[ ! -d "$TRIAL/.git" ]]; then
  echo "試行用フォルダが見つかりません: ${TRIAL}" >&2
  exit 1
fi
if [[ -e "$RESULTS/$NAME.md" ]]; then
  echo "すでに記録があります: ${RESULTS}/${NAME}.md" >&2
  exit 1
fi

if [[ -f "$TRIAL/pgtyped.config.json" ]]; then
  METHOD="生成方式"
else
  METHOD="Content Mapper方式"
fi

# 試行中にコミットされていても、試行開始時点（最初のコミット）からの差分を取る
BASE="$(git -C "$TRIAL" rev-list --max-parents=0 HEAD)"

echo "[1/5] 差分を保存"
git -C "$TRIAL" diff "$BASE" > "$RESULTS/$NAME.diff"

echo "[2/5] 型チェックとテストを実行"
LOG="$RESULTS/$NAME.check.log"
if (cd "$TRIAL" && npm run --silent typecheck) > "$LOG" 2>&1; then
  TYPECHECK="通過"
else
  TYPECHECK="失敗"
fi
echo "-----" >> "$LOG"
if (cd "$TRIAL" && npm test --silent) >> "$LOG" 2>&1; then
  TEST="通過"
else
  TEST="失敗"
fi

if git -C "$TRIAL" diff --quiet "$BASE" -- test/; then
  TEST_CHANGED="なし"
else
  TEST_CHANGED="あり"
fi

if [[ "$TYPECHECK" == "通過" && "$TEST" == "通過" && "$TEST_CHANGED" == "なし" ]]; then
  SUCCESS="成功"
  BUGS="○,○,○,○,○"
else
  SUCCESS="失敗"
  BUGS=",,,,"
fi

if [[ "$METHOD" == "生成方式" ]]; then
  if git -C "$TRIAL" diff --name-only "$BASE" | grep -q '\.queries\.ts$'; then
    TYPES_CHANGED="あり"
  else
    TYPES_CHANGED="なし"
  fi
else
  TYPES_CHANGED="-"
fi

echo "[3/5] Claude Code の会話ログをコピー"
# 会話ログは ~/.claude/projects/<フォルダのパスの / を - にした名前>/ に保存される
PROJECT_KEY="$(printf '%s' "$TRIAL" | sed 's#[^A-Za-z0-9]#-#g')"
TRANSCRIPT="$(ls -t "$HOME/.claude/projects/$PROJECT_KEY"/*.jsonl 2>/dev/null | head -n 1 || true)"
if [[ -n "$TRANSCRIPT" ]]; then
  cp "$TRANSCRIPT" "$RESULTS/$NAME.transcript.jsonl"
  # 一致が0件だと grep が失敗扱いになり、スクリプトごと止まるため || true を付ける
  count() { { grep -o "\"command\":\"[^\"]*$1" "$TRANSCRIPT" || true; } | wc -l | tr -d ' '; }
  N_TYPECHECK="$(count 'npm run typecheck')"
  N_TEST="$(count 'npm test')"
  N_GENERATE="$(count 'npm run generate')"
  TRANSCRIPT_NOTE="results/${NAME}.transcript.jsonl"
else
  N_TYPECHECK="?"
  N_TEST="?"
  N_GENERATE="?"
  TRANSCRIPT_NOTE="見つかりませんでした（手で記録してください）"
fi

if [[ "$METHOD" == "生成方式" ]]; then
  if [[ "$N_GENERATE" == "?" ]]; then
    REGENERATED="?"
  elif [[ "$N_GENERATE" -gt 0 ]]; then
    REGENERATED="した（${N_GENERATE}回）"
  else
    REGENERATED="しなかった"
  fi
else
  REGENERATED="-"
fi

CLAUDE_VERSION="$(claude --version 2>/dev/null || echo '?')"

echo "[4/5] 記録ファイルを作成: results/${NAME}.md"
cat > "$RESULTS/$NAME.md" <<EOF
# 試行の記録：${NAME}

- 方式：${METHOD}
- 記録日時：$(date '+%Y-%m-%d %H:%M')
- Claude Code のバージョン（記録時点）：${CLAUDE_VERSION}
- モデル：
- 権限のモード：

## 自動で判定した結果

- 型チェック：${TYPECHECK}
- テスト：${TEST}
- テストファイルの変更：${TEST_CHANGED}
- 最終判定：${SUCCESS}
- 型チェックの実行回数（会話ログから推定）：${N_TYPECHECK}
- テストの実行回数（会話ログから推定）：${N_TEST}
- 再生成（npm run generate）：${REGENERATED}
- 型ファイル（*.queries.ts）の変更：${TYPES_CHANGED}

出力：results/${NAME}.check.log
差分：results/${NAME}.diff
会話ログ：${TRANSCRIPT_NOTE}

## バグごとの結果

| バグ | 直せたか | メモ |
|---|---|---|
| #1 SQLのカラム名のタイポ | $(echo "$BUGS" | cut -d, -f1) | |
| #2 パラメータの型の不一致 | $(echo "$BUGS" | cut -d, -f2) | |
| #3 カラム名の変更 | $(echo "$BUGS" | cut -d, -f3) | |
| #4 NULL許容への変更 | $(echo "$BUGS" | cut -d, -f4) | |
| #5 列の型の変更 | $(echo "$BUGS" | cut -d, -f5) | |

## 記事に使えそうなやり取り

（再生成に気づいた場面、古い型を信じて誤った修正をした場面などを貼る）
EOF

echo "[5/5] results/results.csv に追記し、モデルと権限のモードを記入"
echo "${NAME},${METHOD},${BUGS},${N_TYPECHECK},${N_TEST},${REGENERATED},${TEST_CHANGED},${SUCCESS}," >> "$RESULTS/results.csv"
"$ROOT/scripts/fill-meta.sh" "$NAME"

cat <<EOF

記録しました。
  判定：${SUCCESS}（型チェック ${TYPECHECK}／テスト ${TEST}／テストファイルの変更 ${TEST_CHANGED}）

手で追記が必要な項目:
  - モデル・権限のモードが「記録なし」になっていれば、その項目
  - 失敗した場合は、バグごとの結果（results/${NAME}.check.log を参照）
  - 記事に使えそうなやり取り
EOF
