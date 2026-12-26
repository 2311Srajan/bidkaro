CREATE TABLE IF NOT EXISTS users (
  id            SERIAL PRIMARY KEY,
  name          TEXT NOT NULL,
  email         TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL
);

-- The database keeps only a hash of each login token, so a leaked table cannot be used to log in.
CREATE TABLE IF NOT EXISTS sessions (
  token_hash TEXT PRIMARY KEY,
  user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at TIMESTAMPTZ NOT NULL
);

-- Prices are whole rupees stored as integers, never floating point.
CREATE TABLE IF NOT EXISTS items (
  id                SERIAL PRIMARY KEY,
  seller_id         INTEGER NOT NULL REFERENCES users(id),
  title             TEXT NOT NULL,
  description       TEXT NOT NULL DEFAULT '',
  category          TEXT NOT NULL,
  start_price       INTEGER NOT NULL CHECK (start_price > 0),
  min_step          INTEGER NOT NULL CHECK (min_step > 0),
  current_price     INTEGER,
  highest_bidder_id INTEGER REFERENCES users(id),
  bid_count         INTEGER NOT NULL DEFAULT 0,
  ends_at           TIMESTAMPTZ NOT NULL,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS items_ends_at ON items (ends_at);

CREATE TABLE IF NOT EXISTS bids (
  id         SERIAL PRIMARY KEY,
  item_id    INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
  bidder_id  INTEGER NOT NULL REFERENCES users(id),
  amount     INTEGER NOT NULL CHECK (amount > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
  -- Safety net: even if the code had a bug, two bids on one item can never share an amount.
  UNIQUE (item_id, amount)
);
CREATE INDEX IF NOT EXISTS bids_bidder ON bids (bidder_id, item_id);
