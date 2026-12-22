import type { Pool } from "pg";
import { listPostPrices } from "../queries/list_post_prices.queries.ts";
import { searchPosts } from "../queries/search_posts.queries.ts";
import { getPost } from "../queries/get_post.queries.ts";

export type Post = {
  id: number;
  title: string;
  authorId: number;
};

// 著者の投稿の価格を合計する
export async function getAuthorRevenue(db: Pool, authorId: number): Promise<number> {
  const rows = await listPostPrices.run({ authorId }, db);
  return rows.reduce((sum, row) => sum + row.price, 0);
}

export async function searchPostTitles(db: Pool, keyword: string): Promise<string[]> {
  const rows = await searchPosts.run({ pattern: `%${keyword}%` }, db);
  return rows.map((row) => row.title);
}

export async function getPostById(db: Pool, id: number): Promise<Post | null> {
  const [row] = await getPost.run({ id }, db);
  if (!row) return null;
  return { id: row.id, title: row.title, authorId: row.author_id };
}
