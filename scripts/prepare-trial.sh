#!/usr/bin/env bash
# 1回分の試行用フォルダを作り、バグを仕込んだ初期状態にする。
#
# 使い方:
#   scripts/prepare-trial.sh <generated|mapper> [試行名]
#
# 試行用フォルダは、このリポジトリの外（既定: ../content-mapper-trials）に作る。
# Claude Code がこのリポジトリの README（バグの答え）を読めないようにするため。
set -Eeuo pipefail

COND="${1:-}"
if [[ "$COND" != "generated" && "$COND" != "mapper" ]]; then
  echo "使い方: scripts/prepare-trial.sh <generated|mapper> [試行名]" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TRIALS_DIR="${TRIALS_DIR:-$ROOT/../content-mapper-trials}"
NAME="${2:-$COND-$(date +%Y%m%d-%H%M%S)}"
SRC="$ROOT/conditions/$COND"
mkdir -p "$TRIALS_DIR"
DEST="$(cd "$TRIALS_DIR" && pwd)/$NAME"
DB="exp_$COND"

psql_run() {
  docker compose -f "$ROOT/docker-compose.yml" exec -T db \
    psql -U postgres -v ON_ERROR_STOP=1 -q "$@"
}

if [[ -e "$DEST" ]]; then
  echo "すでに存在します: $DEST" >&2
  exit 1
fi

echo "[1/7] 試行用フォルダを作成: ${DEST}"
cp -R "$SRC" "$DEST"
# 途中で失敗したら、作りかけの試行用フォルダを消して、同じ試行名でやり直せるようにする
trap 'echo "失敗したため、作りかけのフォルダを削除しました: ${DEST}" >&2; rm -rf "$DEST"' ERR
rm -rf "$DEST/node_modules"
mkdir -p "$DEST/db/migrations"
cp "$ROOT/db/migrations/001_init.sql" "$DEST/db/migrations/"

echo "[2/7] DB（${DB}）を作り直し、マイグレーション 001 とシードを適用"
psql_run -d postgres \
  -c "DROP DATABASE IF EXISTS $DB WITH (FORCE);" \
  -c "CREATE DATABASE $DB;"
psql_run -d "$DB" < "$ROOT/db/migrations/001_init.sql"
psql_run -d "$DB" < "$ROOT/db/seeds/seed.sql"

echo "[3/7] npm install"
(cd "$DEST" && npm install --no-audit --no-fund --loglevel=error)

if [[ "$COND" == "generated" ]]; then
  echo "[4/7] PgTyped で型ファイルを生成（マイグレーション 002 の前のスキーマで）"
  (cd "$DEST" && npm run --silent generate)
else
  echo "[4/7] （Content Mapper 方式は型ファイルの生成なし）"
fi

echo "[5/7] バグを仕込む前に、型チェックが通ることを確認"
(cd "$DEST" && npm run --silent typecheck)

echo "[6/7] バグを仕込む（#1・#2 はコード、#3〜#5 はマイグレーション 002）"
node "$ROOT/scripts/inject-bugs.mjs" "$DEST"
cp "$ROOT/db/migrations/002_update_schema.sql" "$DEST/db/migrations/"
psql_run -d "$DB" < "$ROOT/db/migrations/002_update_schema.sql"
psql_run -d "$DB" < "$ROOT/db/seeds/seed_after_002.sql"

echo "[7/7] git で初期状態を記録"
trap - ERR
(
  cd "$DEST"
  git init -q
  git add -A
  git -c user.name=experiment -c user.email=experiment@example.com \
    commit -q -m "trial start"
)

cat <<EOF

準備ができました: $DEST

次の手順:
  cd "$DEST"
  claude

指示文（README の「Claude Code への指示」をそのまま貼り付け）を入力してください。
終わったら、記録用に差分を保存できます:
  git -C "$DEST" diff > "$ROOT/results/$NAME.diff"
EOF
