import { after, describe, it } from "node:test";
import assert from "node:assert/strict";
import pg from "pg";
import { getBioPreview, getUserProfile } from "../src/users.ts";

const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
after(() => db.end());

const ALICE_BIO = "TypeScriptとSQLが好きなバックエンドエンジニアです。";

describe("users", () => {
  it("getUserProfile はユーザーのプロフィールを返す", async () => {
    assert.deepEqual(await getUserProfile(db, 1), {
      id: 1,
      displayName: "Alice",
      bio: ALICE_BIO,
    });
  });

  it("getUserProfile は存在しないユーザーに null を返す", async () => {
    assert.equal(await getUserProfile(db, 999), null);
  });

  it("getBioPreview は自己紹介の先頭20文字を返す", async () => {
    assert.equal(await getBioPreview(db, 1), ALICE_BIO.slice(0, 20));
  });

  it("getBioPreview は自己紹介が未設定なら空文字を返す", async () => {
    assert.equal(await getBioPreview(db, 2), "");
  });
});
