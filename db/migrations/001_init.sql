CREATE TABLE users (
  id   serial PRIMARY KEY,
  name text   NOT NULL,
  bio  text   NOT NULL DEFAULT ''
);

CREATE TABLE posts (
  id        serial  PRIMARY KEY,
  author_id integer NOT NULL REFERENCES users (id),
  title     text    NOT NULL,
  price     integer NOT NULL DEFAULT 0
);
