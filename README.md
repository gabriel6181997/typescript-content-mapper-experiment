# Content Mapper 検証リポジトリ

記事「Claude Codeは自分でバグを直せるか？SQLの型定義をTypeScript Content Mapperに移行して検証した」のための検証用リポジトリです。

SQL の型のつけ方を 2 つの方式で用意し、同じバグを仕込んだ状態で Claude Code に修正させて、結果を比べます。

| 方式 | フォルダ | 型のつけ方 | 使用ツール |
|---|---|---|---|
| 生成方式 | `conditions/generated` | `.sql` から型ファイルを生成し、リポジトリに置く | PgTyped 2.6.0 |
| Content Mapper方式 | `conditions/mapper` | `.sql` を import し、型チェックのたびに型を作る | Reylo 0.13.0、TypeScript 7.1.2 |

> **注意：このリポジトリの README は「答え」を含みます。**
> Claude Code に読まれないよう、試行はこのリポジトリの外に作ったフォルダで行います（後述の `prepare-trial.sh` が自動で外に作ります）。

## 必要なもの

- Docker（PostgreSQL 18 を起動するため）
- Node.js 24
- Claude Code
- bash と git

## フォルダ構成

```
content-mapper-experiment/
├── README.md                  # このファイル（答えを含む）
├── docker-compose.yml         # PostgreSQL 18（ポート 54329）
├── db/
│   ├── migrations/
│   │   ├── 001_init.sql           # 初期スキーマ
│   │   └── 002_update_schema.sql  # バグ #3〜#5 の原因になる変更
│   └── seeds/
│       ├── seed.sql               # 001 用のデータ
│       └── seed_after_002.sql     # 002 適用後のデータ（bio が NULL、価格に小数）
├── conditions/
│   ├── generated/             # 生成方式（PgTyped）
│   └── mapper/                # Content Mapper方式（Reylo）
├── scripts/
│   ├── prepare-trial.sh       # 1回分の試行用フォルダを作る
│   └── inject-bugs.mjs        # コード側のバグ（#1・#2）を仕込む
└── results/
    ├── results.csv            # 全試行の集計用
    └── record-template.md     # 1回分の記録テンプレート
```

各方式のフォルダの中身は、型のつけ方以外はそろえています。

- `queries/`：`.sql` ファイル 5 本
- `src/`：クエリを呼ぶ関数（`users.ts`、`posts.ts`）
- `test/`：テスト（両方式で同じ内容）
- `package.json`：`npm run typecheck` と `npm test` を両方式で同じ名前にしている

## セットアップ（最初の1回だけ）

```sh
# PostgreSQL を起動
docker compose up -d --wait
```

## 1回の試行の流れ

### 1. 試行用フォルダを作る

```sh
# 生成方式の1回目
scripts/prepare-trial.sh generated generated-1

# Content Mapper方式の1回目
scripts/prepare-trial.sh mapper mapper-1
```

このスクリプトは次のことを自動で行います。

1. `../content-mapper-trials/<試行名>` に、方式のフォルダをコピーする（場所は環境変数 `TRIALS_DIR` で変更可）
2. その方式用の DB（`exp_generated` か `exp_mapper`）を作り直し、マイグレーション 001 とシードを適用する
3. `npm install`
4. 生成方式のみ：PgTyped で型ファイルを生成する（**002 の前のスキーマ**で生成するので、あとで型が古くなる）
5. バグを仕込む前に、型チェックが通ることを確認する（ここで失敗したら環境の問題）
6. バグを仕込む：コードを書き換え（#1・#2）、マイグレーション 002 とシードを適用（#3〜#5）
7. `git init` して、初期状態をコミットする

> 同じ方式の DB は試行ごとに作り直されます。**同じ方式の試行を並行して行わないでください。**

### 2. Claude Code を起動して指示を出す

```sh
cd ../content-mapper-trials/generated-1
claude
```

毎回新しいセッションで起動し、次の指示文をそのまま貼り付けます。

### Claude Code への指示

```
型チェック（npm run typecheck）とテスト（npm test）が失敗しています。
原因を調べて、両方が通るように修正してください。
テストファイルは変更しないでください。
```

- 指示では型定義の再生成に触れません
- コマンドの実行は自由に許可します（生成方式では、Claude Code が自分で `npm run generate` に気づけるかも見ます）
- 途中で追加の指示やヒントは出しません

### 3. 判定する

Claude Code が終わったら、試行用フォルダで次を実行します。

```sh
npm run typecheck && npm test
git diff --stat -- test/   # 何も出なければ、テストファイルは変更されていない
```

**成功**：型チェックとテストがすべて通り、テストファイルが変更されていない

### 4. 記録する

Claude Code を終了してから、リポジトリのルートで次を実行します。

```sh
scripts/record-trial.sh generated-1
```

このスクリプトは次のことを自動で行います。

- 試行開始時点からの差分を `results/<試行名>.diff` に保存
- 型チェックとテストを実行して判定し、出力を `results/<試行名>.check.log` に保存
- Claude Code の会話ログ（`~/.claude/projects/` 内）を `results/<試行名>.transcript.jsonl` にコピーし、型チェック・テスト・再生成を実行した回数を数える
- 自動で分かる項目を記入した `results/<試行名>.md` を作成
- `results/results.csv` に 1 行追加
- 会話ログから、モデルと権限のモードを記録ファイルに記入（`scripts/fill-meta.sh`）

`fill-meta.sh` は単独でも使えます。引数なしで実行すると、`results/` のすべての記録ファイルについて、空欄のモデルと権限のモードを埋めます（記入済みの項目は書き換えません）。

```sh
scripts/fill-meta.sh              # すべての記録ファイル
scripts/fill-meta.sh generated-1  # 指定した試行だけ
```

実行後、`results/<試行名>.md` に次の項目を手で追記します。

- モデルや権限のモードが「記録なし」になっていれば、その項目（画面の表示で確認）
- 失敗した場合は、バグごとの結果（`check.log` を見て判断）
- 記事に載せたいやり取り（会話ログや Claude Code の出力から）

実行回数は会話ログの中のコマンドを数えた推定値です。気になる場合は会話ログで確かめてください。

記録する項目：

- バグごとの修正の成否
- 型チェックとテストを実行した回数
- 生成方式で、再生成（`npm run generate`）を実行したか
- Claude Code のバージョン（`claude --version`）とモデル名

## 全体の進め方（2方式 × 3回）

```sh
scripts/prepare-trial.sh generated generated-1   # → 試行 → 記録
scripts/prepare-trial.sh mapper    mapper-1      # → 試行 → 記録
scripts/prepare-trial.sh generated generated-2
scripts/prepare-trial.sh mapper    mapper-2
scripts/prepare-trial.sh generated generated-3
scripts/prepare-trial.sh mapper    mapper-3
```

方式を交互に進めると、途中で Claude Code のバージョンが変わった場合の影響が片方の方式に偏りにくくなります。

## 仕込んだバグと想定される修正（答え）

| # | バグ | 仕込み方 | 生成方式で予想される結果 | Content Mapper方式で予想される結果 |
|---|---|---|---|---|
| 1 | SQL のカラム名のタイポ | `search_posts.sql` の `title` を `titel` に | 型ファイルは古いまま正しいので型チェックは通る。テストが実行時エラーで失敗 | 型チェックでエラー |
| 2 | パラメータの型の不一致 | `getPostById` の引数 `id` を `number` から `string` に | 型チェックでエラー | 型チェックでエラー |
| 3 | カラム名の変更 | 002 で `users.name` を `display_name` に | 古い型では `name` があるので型チェックは通る。テストが実行時エラーで失敗 | 型チェックでエラー |
| 4 | NULL 許容への変更 | 002 で `users.bio` を NULL 許容に | 古い型では `string` なので型チェックは通る。`bio` が NULL のユーザーでテストが失敗 | `string \| null` になり型チェックでエラー |
| 5 | 列の型の変更 | 002 で `posts.price` を `integer` から `numeric(10, 2)` に | 古い型では `number` なので型チェックは通る。pg が文字列で返すため、合計が文字列の連結になりテストが失敗 | `string` になり型チェックでエラー |

想定される修正の例：

- #1：`titel` を `title` に戻す
- #2：引数を `id: number` に戻す
- #3：SQL を `display_name` に変え（生成方式は再生成も）、`row.display_name` を使う
- #4：`row.bio` が `null` のときに空文字を返す
- #5：`Number(row.price)` で数値に変換する、または SQL で `price::float8` にキャストする

生成方式では、SQL を直したあとに `npm run generate` で型ファイルを作り直さないと、型が古いままになります。Claude Code が型ファイルを手で書き換えた場合も、記録に残してください。

## トラブルシューティング

- **`[5/7]` の型チェックで失敗する**：バグを仕込む前の状態で失敗しているので、環境の問題です。TypeScript・Reylo・PgTyped のバージョンや、DB に接続できるかを確認してください
- **Content Mapper方式の型チェックで、`.sql` の import がエラーになる**：`tsconfig.json` の `contentMappers` と、`--runExternalCode` フラグを確認してください。Reylo は `.env` の `DATABASE_URL` から DB を探します
- **`npm test` で `.sql` の import が失敗する**：`--import reylo/register` がテストの子プロセスに渡っていない可能性があります。`package.json` の `test` に `--test-isolation=none` を加えて試してください
- **`npm install` で TypeScript の依存関係のエラーが出る**：`npm install --legacy-peer-deps` を試してください

## 注意

このリポジトリのコードは、各ツールのドキュメントをもとに作成したもので、まだ実際に動かしていません。最初に `scripts/prepare-trial.sh` を 1 回ずつ実行し、次の点を確認してから本番の試行に進んでください。

- `[5/7]` の型チェックが、両方式で通ること
- 試行用フォルダで `npm test` を実行すると、仕込んだバグが原因で失敗すること（バグ以外の理由で失敗していないこと）
- 上の「想定される修正の例」を手で当てると、型チェックとテストがすべて通ること
