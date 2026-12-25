#!/usr/bin/env bash
# 会話ログから、記録ファイルの「モデル」と「権限のモード」を記入する。
# すでに記入されている項目は書き換えない。
#
# 使い方:
#   scripts/fill-meta.sh              # results/ のすべての記録ファイル
#   scripts/fill-meta.sh mapper-3     # 指定した試行だけ
set -Eeuo pipefail
trap 'echo "エラーで停止しました（${LINENO}行目）" >&2' ERR

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RESULTS="$ROOT/results"

# 会話ログの "キー":"値" を数え、「値（N件）, 値（N件）」の形にまとめる
summarize() {
  local key="$1" file="$2"
  { grep -o "\"$key\":\"[^\"]*\"" "$file" || true; } \
    | sed "s/^\"$key\":\"//; s/\"\$//" \
    | sort | uniq -c | sort -rn \
    | awk '{ printf "%s%s（%s件）", (NR > 1 ? ", " : ""), $2, $1 }'
}

# 記録ファイルの「- ラベル：」の行が空欄なら、値を書き込む
fill_line() {
  local file="$1" label="$2" value="$3" tmp
  tmp="$(mktemp)"
  awk -v label="- ${label}：" -v value="$value" '
    $0 == label { print label value; next }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

if [[ $# -gt 0 ]]; then
  NAMES=("$@")
else
  NAMES=()
  for md in "$RESULTS"/*.md; do
    [[ -f "$md" ]] || continue
    name="$(basename "$md" .md)"
    [[ "$name" == "record-template" ]] && continue
    NAMES+=("$name")
  done
fi

# macOS 標準の bash（3.2）では、空の配列を展開すると set -u でエラーになるため先に確認する
if [[ ${#NAMES[@]} -eq 0 ]]; then
  echo "記録ファイルがありません"
  exit 0
fi

for name in "${NAMES[@]}"; do
  md="$RESULTS/$name.md"
  log="$RESULTS/$name.transcript.jsonl"
  if [[ ! -f "$md" ]]; then
    echo "${name}: 記録ファイルがありません（先に record-trial.sh を実行してください）" >&2
    continue
  fi
  if [[ ! -f "$log" ]]; then
    echo "${name}: 会話ログがないため、手で記入してください"
    continue
  fi

  model="$(summarize model "$log")"
  mode="$(summarize permissionMode "$log")"
  [[ -z "$model" ]] && model="（会話ログに記録なし）"
  [[ -z "$mode" ]] && mode="（会話ログに記録なし。画面の表示で確認してください）"

  fill_line "$md" "モデル" "$model"
  fill_line "$md" "権限のモード" "$mode"
  echo "${name}: モデル ${model} ／ 権限のモード ${mode}"
done
