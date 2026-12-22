/* @name SearchPosts */
SELECT id, title FROM posts WHERE title ILIKE :pattern! ORDER BY id;
