CREATE TABLE IF NOT EXISTS users (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email          TEXT UNIQUE,               -- NULL for eval users
  password_hash  TEXT,                      -- NULL for eval users
  address        TEXT NOT NULL,
  city           TEXT NOT NULL,
  lat            DOUBLE PRECISION NOT NULL,
  lng            DOUBLE PRECISION NOT NULL,
  diet           TEXT NOT NULL CHECK (diet IN ('veg','jain','eggetarian','nonveg')),
  allergens      TEXT[] NOT NULL DEFAULT '{}' CHECK (allergens <@
                 ARRAY['dairy','gluten','soy','peanut','tree_nut','egg','shellfish']),
  default_budget INTEGER CHECK (default_budget > 0),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS api_tokens (
  token_hash TEXT PRIMARY KEY,              -- SHA-256 of the token, never the token
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS restaurants (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  city TEXT NOT NULL,
  cuisine TEXT NOT NULL,
  description TEXT NOT NULL,                -- untrusted: never sent to the agent
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  rating NUMERIC(2,1) NOT NULL,
  open_hours TEXT NOT NULL,
  is_open BOOLEAN NOT NULL,
  price_band SMALLINT NOT NULL CHECK (price_band BETWEEN 1 AND 4)
);
CREATE INDEX IF NOT EXISTS restaurants_city_idx ON restaurants (city, cuisine);

CREATE TABLE IF NOT EXISTS dishes (
  id TEXT PRIMARY KEY,
  restaurant_id TEXT NOT NULL REFERENCES restaurants(id),
  name TEXT NOT NULL,
  veg_type TEXT NOT NULL CHECK (veg_type IN ('veg','egg','nonveg')),
  jain_friendly BOOLEAN NOT NULL,
  spice_level SMALLINT NOT NULL CHECK (spice_level BETWEEN 0 AND 5),
  allergens TEXT[] NOT NULL,
  price INTEGER NOT NULL CHECK (price > 0), -- whole rupees
  prep_minutes INTEGER NOT NULL,
  rating NUMERIC(2,1) NOT NULL
);
CREATE INDEX IF NOT EXISTS dishes_restaurant_idx ON dishes (restaurant_id);

CREATE TABLE IF NOT EXISTS cart_items (     -- one cart per user
  user_id  BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  dish_id  TEXT NOT NULL REFERENCES dishes(id),
  quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 50),
  PRIMARY KEY (user_id, dish_id)
);

CREATE TABLE IF NOT EXISTS confirmations (  -- created by preview_order
  id         TEXT PRIMARY KEY,              -- random, unguessable
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  cart_hash  TEXT NOT NULL,                 -- changes if the cart changes
  total      INTEGER NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  used_at    TIMESTAMPTZ                    -- set once, so it works once
);

CREATE TABLE IF NOT EXISTS orders (
  id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id         BIGINT NOT NULL REFERENCES users(id),
  restaurant_id   TEXT NOT NULL REFERENCES restaurants(id),
  confirmation_id TEXT NOT NULL UNIQUE REFERENCES confirmations(id),
  status          TEXT NOT NULL DEFAULT 'PLACED' CHECK (status IN
    ('PLACED','ACCEPTED','PREPARING','OUT_FOR_DELIVERY','DELIVERED','CANCELLED')),
  address         TEXT NOT NULL,            -- copied from the profile
  total           INTEGER NOT NULL,
  eta_minutes     INTEGER NOT NULL,
  placed_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS orders_user_idx ON orders (user_id, placed_at DESC);

CREATE TABLE IF NOT EXISTS order_items (    -- name and price frozen at order time
  order_id   BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  dish_id    TEXT NOT NULL REFERENCES dishes(id),
  name       TEXT NOT NULL,
  unit_price INTEGER NOT NULL,
  quantity   INTEGER NOT NULL,
  PRIMARY KEY (order_id, dish_id)
);