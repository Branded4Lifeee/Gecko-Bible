-- Optional accounts (notes/ACCOUNTS_DESIGN.md). Nothing about a reader's own
-- notes is kept here: only who they are to other people, and how they sign in.

CREATE TABLE users (
  id TEXT PRIMARY KEY,          -- random, 16 characters
  name TEXT NOT NULL,           -- shown to people in the same groups
  colour INTEGER NOT NULL,      -- 0 to 7, the circle behind the initial
  created INTEGER NOT NULL,     -- milliseconds since 1970
  seen INTEGER NOT NULL         -- last sign-in or use, for the 2-year clean-up
);

CREATE TABLE passkeys (
  id TEXT PRIMARY KEY,          -- the credential id, base64url
  user TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  public_key TEXT NOT NULL,     -- COSE public key, base64url
  counter INTEGER NOT NULL,
  transports TEXT NOT NULL,     -- JSON list
  label TEXT NOT NULL,          -- "Android phone", "Chrome on Windows"
  created INTEGER NOT NULL,
  used INTEGER NOT NULL
);
CREATE INDEX passkeys_user ON passkeys(user);

CREATE TABLE sessions (
  id TEXT PRIMARY KEY,          -- random, shown in the list of devices
  hash TEXT NOT NULL UNIQUE,    -- SHA-256 of the token; the token itself is never kept
  user TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  created INTEGER NOT NULL,
  seen INTEGER NOT NULL
);
CREATE INDEX sessions_user ON sessions(user);

-- One-time challenges for passkey sign-up and sign-in, gone after 5 minutes.
CREATE TABLE challenges (
  id TEXT PRIMARY KEY,
  challenge TEXT NOT NULL,
  kind TEXT NOT NULL,           -- 'register' or 'login'
  user TEXT,                    -- set when adding a passkey to an account
  name TEXT,                    -- the name chosen at sign-up
  expires INTEGER NOT NULL
);

-- Rate limits: a count per key (an action and a hashed address) per window.
CREATE TABLE limits (
  key TEXT PRIMARY KEY,
  count INTEGER NOT NULL,
  reset INTEGER NOT NULL
);
