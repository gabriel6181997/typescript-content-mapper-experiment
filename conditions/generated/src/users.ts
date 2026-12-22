import type { Pool } from "pg";
import { getUser } from "../queries/get_user.queries.ts";
import { getUserBio } from "../queries/get_user_bio.queries.ts";

export type UserProfile = {
  id: number;
  displayName: string;
  bio: string | null;
};

export async function getUserProfile(db: Pool, id: number): Promise<UserProfile | null> {
  const [row] = await getUser.run({ id }, db);
  if (!row) return null;
  return { id: row.id, displayName: row.name, bio: row.bio };
}

// 自己紹介の先頭20文字を返す。未設定なら空文字を返す。
export async function getBioPreview(db: Pool, id: number): Promise<string> {
  const [row] = await getUserBio.run({ id }, db);
  if (!row) return "";
  return row.bio.slice(0, 20);
}
