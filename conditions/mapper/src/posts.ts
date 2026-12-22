import type { Pool } from "pg";
import listPostPrices from "../queries/list_post_prices.sql";
import searchPosts from "../queries/search_posts.sql";
import getPost from "../queries/get_post.sql";

export type Post = {
  id: number;
  title: string;
  authorId: number;
};

// 著者の投稿の価格を合計する
export async function getAuthorRevenue(db: Pool, authorId: number): Promise<number> {
  const rows = await listPostPrices.run(db, { authorId });
  return rows.reduce((sum, row) => sum + row.price, 0);
}

export async function searchPostTitles(db: Pool, keyword: string): Promise<string[]> {
  const rows = await searchPosts.run(db, { pattern: `%${keyword}%` });
  return rows.map((row) => row.title);
}

export async function getPostById(db: Pool, id: number): Promise<Post | null> {
  const row = await getPost.run(db, { id });
  if (!row) return null;
  return { id: row.id, title: row.title, authorId: row.author_id };
}
