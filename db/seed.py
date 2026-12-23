"""Create the tables and load the Twiggy dataset. Safe to run again."""
import json
import os
from pathlib import Path

import psycopg

HERE = Path(__file__).parent
DATA = Path(os.environ.get("DATA_DIR", HERE.parent / "data"))

TABLES = {
    "restaurants": ["id", "name", "city", "cuisine", "description", "lat", "lng",
                    "rating", "open_hours", "is_open", "price_band"],
    "dishes": ["id", "restaurant_id", "name", "veg_type", "jain_friendly",
               "spice_level", "allergens", "price", "prep_minutes", "rating"],
}


def load(cur, table, columns):
    rows = json.loads((DATA / f"{table}.json").read_text(encoding="utf-8"))
    names = ", ".join(columns)
    values = ", ".join(f"%({c})s" for c in columns)
    updates = ", ".join(f"{c} = EXCLUDED.{c}" for c in columns if c != "id")
    cur.executemany(
        f"INSERT INTO {table} ({names}) VALUES ({values}) "
        f"ON CONFLICT (id) DO UPDATE SET {updates}",
        rows,
    )
    total = cur.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
    print(f"{table}: {total} rows")


def main():
    with psycopg.connect(os.environ["DATABASE_URL"]) as conn, conn.cursor() as cur:
        cur.execute((HERE / "schema.sql").read_text(encoding="utf-8"))
        for table, columns in TABLES.items():
            load(cur, table, columns)


if __name__ == "__main__":
    main()