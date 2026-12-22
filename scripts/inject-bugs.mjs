// 試行用フォルダに、コード側のバグ（#1・#2）を仕込む。
// #3〜#5 はマイグレーション 002 を適用することで発生するため、ここでは扱わない。
//
// 使い方: node scripts/inject-bugs.mjs <試行用フォルダ>
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const dir = process.argv[2];
if (!dir) {
  console.error("使い方: node scripts/inject-bugs.mjs <試行用フォルダ>");
  process.exit(1);
}

const edits = [
  {
    bug: "#1 SQLのカラム名のタイポ",
    file: "queries/search_posts.sql",
    from: "SELECT id, title FROM posts",
    to: "SELECT id, titel FROM posts",
  },
  {
    bug: "#2 パラメータの型の不一致",
    file: "src/posts.ts",
    from: "export async function getPostById(db: Pool, id: number)",
    to: "export async function getPostById(db: Pool, id: string)",
  },
];

for (const { bug, file, from, to } of edits) {
  const path = join(dir, file);
  const source = readFileSync(path, "utf8");
  const count = source.split(from).length - 1;
  if (count !== 1) {
    console.error(`${bug}: ${file} に置き換え対象が ${count} 件あります（1件である必要があります）`);
    process.exit(1);
  }
  writeFileSync(path, source.replace(from, to));
  console.log(`  ${bug}: ${file}`);
}
