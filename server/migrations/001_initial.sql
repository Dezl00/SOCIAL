CREATE TABLE IF NOT EXISTS spaces (
  id TEXT PRIMARY KEY,
  payload TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS users (
  phone TEXT PRIMARY KEY,
  name TEXT
);

CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  phone TEXT,
  expires BIGINT
);

CREATE TABLE IF NOT EXISTS meta_flows (
  state_hash TEXT PRIMARY KEY,
  phone TEXT,
  session_id TEXT,
  space_id TEXT,
  platform TEXT,
  expires BIGINT,
  candidates TEXT
);

CREATE TABLE IF NOT EXISTS social_credentials (
  space_id TEXT,
  platform TEXT,
  account_id TEXT,
  cipher TEXT,
  expires BIGINT,
  PRIMARY KEY (space_id, platform, account_id)
);
