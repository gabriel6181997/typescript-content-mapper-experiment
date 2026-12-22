import { after, describe, it } from "node:test";
import assert from "node:assert/strict";
import pg from "pg";
import { getAuthorRevenue, getPostById, searchPostTitles } from "../src/posts.ts";

const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
after(() => db.end());

describe("posts", () => {
  it("getAuthorRevenue は著者の投稿の価格を合計する", async () => {
    assert.equal(await getAuthorRevenue(db, 1), 1500.5);
  });

  it("getAuthorRevenue は無料の投稿だけなら 0 を返す", async () => {
    assert.equal(await getAuthorRevenue(db, 2), 0);
  });

  it("searchPostTitles はタイトルにキーワードを含む投稿を返す", async () => {
    assert.deepEqual(await searchPostTitles(db, "Mapper"), ["Content Mapper入門"]);
  });

  it("getPostById は投稿を返す", async () => {
    assert.deepEqual(await getPostById(db, 1), {
      id: 1,
      title: "Content Mapper入門",
      authorId: 1,
    });
  });

  it("getPostById は存在しない投稿に null を返す", async () => {
    assert.equal(await getPostById(db, 999), null);
  });
});
