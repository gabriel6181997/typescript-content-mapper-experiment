-- 表示名として使うため、name を display_name に変更
ALTER TABLE users RENAME COLUMN name TO display_name;

-- 自己紹介は未設定を許可する
ALTER TABLE users ALTER COLUMN bio DROP DEFAULT;
ALTER TABLE users ALTER COLUMN bio DROP NOT NULL;

-- 価格に小数を使えるようにする
ALTER TABLE posts ALTER COLUMN price TYPE numeric(10, 2);
