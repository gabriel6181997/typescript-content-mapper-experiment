-- 002 のマイグレーション後に、新しいスキーマならではのデータを用意する
UPDATE users SET bio = NULL WHERE id = 2;
UPDATE posts SET price = 500.50 WHERE id = 2;
