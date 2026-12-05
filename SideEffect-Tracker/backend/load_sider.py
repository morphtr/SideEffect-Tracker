"""
SIDER 4.1 SQLite Database Builder
Author: Onur Ak (231701041)
"""

import csv
import gzip
import sqlite3
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
DATA_DIR = BASE_DIR / "data"
DB_PATH = BASE_DIR / "sider.db"


def open_tsv(filename: str):
    """Automatically opens either a compressed .tsv.gz or an extracted .tsv file."""
    gz_path = DATA_DIR / filename
    plain_path = DATA_DIR / filename.replace(".gz", "")

    if gz_path.exists() and gz_path.suffix == ".gz":
        return gzip.open(gz_path, mode="rt", encoding="utf-8", errors="replace", newline="")
    if plain_path.exists():
        return open(plain_path, mode="r", encoding="utf-8", errors="replace", newline="")
    raise FileNotFoundError(f"File not found: {gz_path} or {plain_path}")


def to_float(value: str):
    try:
        return float(value)
    except (ValueError, TypeError):
        return None


def build_database():
    if DB_PATH.exists():
        DB_PATH.unlink()  # Rebuild cleanly if re-run

    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    # 1. Create tables
    cur.execute("""
        CREATE TABLE drugs (
            stitch_id TEXT PRIMARY KEY,
            drug_name TEXT NOT NULL
        )
    """)

    cur.execute("""
        CREATE TABLE side_effects (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            stitch_id TEXT NOT NULL,
            umls_cui TEXT NOT NULL,
            side_effect_name TEXT NOT NULL,
            frequency_desc TEXT,
            freq_lower REAL,
            freq_upper REAL,
            FOREIGN KEY (stitch_id) REFERENCES drugs (stitch_id)
        )
    """)

    # 2. Load drug_names.tsv
    drugs_rows = []
    with open_tsv("drug_names.tsv") as f:
        reader = csv.reader(f, delimiter="\t")
        for row in reader:
            if len(row) >= 2:
                drugs_rows.append((row[0].strip(), row[1].strip()))

    cur.executemany(
        "INSERT OR IGNORE INTO drugs (stitch_id, drug_name) VALUES (?, ?)",
        drugs_rows,
    )

    # 3. Load frequency data from meddra_freq.tsv.gz (exclude placebo, keep PT only)
    freq_map = {}
    with open_tsv("meddra_freq.tsv.gz") as f:
        reader = csv.reader(f, delimiter="\t")
        for row in reader:
            if len(row) < 10:
                continue
            stitch_id = row[0].strip()
            placebo = row[3].strip().lower()
            freq_desc = row[4].strip() or None
            freq_lower = to_float(row[5].strip())
            freq_upper = to_float(row[6].strip())
            meddra_type = row[7].strip()
            umls_cui = row[8].strip()

            if placebo == "placebo" or meddra_type != "PT":
                continue

            key = (stitch_id, umls_cui)
            # Keep the highest upper-bound frequency if multiple entries exist
            if key not in freq_map:
                freq_map[key] = (freq_desc, freq_lower, freq_upper)
            else:
                prev_upper = freq_map[key][2]
                if freq_upper is not None and (prev_upper is None or freq_upper > prev_upper):
                    freq_map[key] = (freq_desc, freq_lower, freq_upper)

    # 4. Load meddra_all_se.tsv.gz merged with frequencies (PT only, deduplicated)
    seen = set()
    se_rows = []
    with open_tsv("meddra_all_se.tsv.gz") as f:
        reader = csv.reader(f, delimiter="\t")
        for row in reader:
            if len(row) < 6:
                continue
            stitch_id = row[0].strip()
            meddra_type = row[3].strip()
            umls_cui = row[4].strip()
            se_name = row[5].strip()

            if meddra_type != "PT":
                continue

            key = (stitch_id, umls_cui)
            if key in seen:
                continue
            seen.add(key)

            freq_desc, freq_lower, freq_upper = freq_map.get(key, (None, None, None))
            se_rows.append((stitch_id, umls_cui, se_name, freq_desc, freq_lower, freq_upper))

    cur.executemany(
        """
        INSERT INTO side_effects
        (stitch_id, umls_cui, side_effect_name, frequency_desc, freq_lower, freq_upper)
        VALUES (?, ?, ?, ?, ?, ?)
        """,
        se_rows,
    )

    # 5. Create indexes for fast lookups
    cur.execute("CREATE INDEX idx_drugs_name ON drugs (LOWER(drug_name))")
    cur.execute("CREATE INDEX idx_se_stitch ON side_effects (stitch_id)")

    conn.commit()

    # Print summary statistics
    drug_count = cur.execute("SELECT COUNT(*) FROM drugs").fetchone()[0]
    se_count = cur.execute("SELECT COUNT(*) FROM side_effects").fetchone()[0]
    freq_count = cur.execute(
        "SELECT COUNT(*) FROM side_effects WHERE frequency_desc IS NOT NULL"
    ).fetchone()[0]
    conn.close()

    print(f"Database created successfully: {DB_PATH}")
    print(f"- Total drugs: {drug_count}")
    print(f"- Total drug-side effect records: {se_count}")
    print(f"- Records with frequency data: {freq_count}")


if __name__ == "__main__":
    build_database()
