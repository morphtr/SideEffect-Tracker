"""
OnSIDES v3.1.1 Loader (Merges into existing SIDER 4.1 SQLite DB)
Author: Onur Ak (231701041)
"""

import csv
import sqlite3
from collections import defaultdict
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
ONSIDES_CSV_DIR = BASE_DIR / "data" / "onsides" / "csv"
DB_PATH = BASE_DIR / "sider.db"

# Keep Adverse Reactions (AR) and Boxed Warnings (BW)
ALLOWED_SECTIONS = {"AR", "BW"}


def ensure_source_columns(cur: sqlite3.Cursor):
    """Add 'source' column to drugs and side_effects tables if missing."""
    drugs_cols = {row[1] for row in cur.execute("PRAGMA table_info(drugs)")}
    if "source" not in drugs_cols:
        cur.execute("ALTER TABLE drugs ADD COLUMN source TEXT DEFAULT 'SIDER'")

    se_cols = {row[1] for row in cur.execute("PRAGMA table_info(side_effects)")}
    if "source" not in se_cols:
        cur.execute("ALTER TABLE side_effects ADD COLUMN source TEXT DEFAULT 'SIDER'")


def reset_previous_onsides(cur: sqlite3.Cursor):
    """Make script safely re-runnable without duplicating OnSIDES rows."""
    cur.execute("DELETE FROM side_effects WHERE source = 'OnSIDES'")
    cur.execute("UPDATE side_effects SET source = 'SIDER' WHERE source = 'SIDER+OnSIDES'")
    cur.execute("DELETE FROM drugs WHERE source = 'OnSIDES'")


def load_csv_mappings():
    """Load vocabulary and label->ingredient mappings into memory."""
    print("1/4 Loading OnSIDES vocabularies...")

    # meddra_id -> meddra_name
    meddra_map = {}
    with open(ONSIDES_CSV_DIR / "vocab_meddra_adverse_effect.csv", encoding="utf-8", errors="replace", newline="") as f:
        for row in csv.DictReader(f):
            mid = row["meddra_id"].strip()
            name = row["meddra_name"].strip()
            if mid and name:
                meddra_map[mid] = name

    # rxnorm ingredient_id -> ingredient_name
    ingredient_map = {}
    with open(ONSIDES_CSV_DIR / "vocab_rxnorm_ingredient.csv", encoding="utf-8", errors="replace", newline="") as f:
        for row in csv.DictReader(f):
            rid = row["rxnorm_id"].strip()
            name = row["rxnorm_name"].strip()
            if rid and name:
                ingredient_map[rid] = name

    # product_id -> set of ingredient_ids
    product_to_ingredients = defaultdict(set)
    with open(ONSIDES_CSV_DIR / "vocab_rxnorm_ingredient_to_product.csv", encoding="utf-8", errors="replace", newline="") as f:
        for row in csv.DictReader(f):
            pid = row["product_id"].strip()
            iid = row["ingredient_id"].strip()
            if pid and iid in ingredient_map:
                product_to_ingredients[pid].add(iid)

    # label_id -> set of ingredient_ids
    label_to_ingredients = defaultdict(set)
    with open(ONSIDES_CSV_DIR / "product_to_rxnorm.csv", encoding="utf-8", errors="replace", newline="") as f:
        for row in csv.DictReader(f):
            lid = row["label_id"].strip()
            rpid = row["rxnorm_product_id"].strip()
            if lid and rpid in product_to_ingredients:
                label_to_ingredients[lid].update(product_to_ingredients[rpid])

    # Keep only single-ingredient labels to avoid combo-drug false attributions
    single_ing_labels = {
        lid: next(iter(ings))
        for lid, ings in label_to_ingredients.items()
        if len(ings) == 1
    }

    print(f"    - MedDRA terms: {len(meddra_map)}")
    print(f"    - RxNorm ingredients: {len(ingredient_map)}")
    print(f"    - Single-ingredient labels: {len(single_ing_labels)}")

    return meddra_map, ingredient_map, single_ing_labels


def extract_onsides_pairs(meddra_map, ingredient_map, single_ing_labels):
    """Extract unique (ingredient_id, meddra_id) pairs from OnSIDES CSVs."""
    pairs = set()

    print("2/4 Reading high_confidence.csv...")
    hc_path = ONSIDES_CSV_DIR / "high_confidence.csv"
    if hc_path.exists():
        with open(hc_path, encoding="utf-8", errors="replace", newline="") as f:
            for row in csv.DictReader(f):
                iid = row["ingredient_id"].strip()
                mid = row["effect_meddra_id"].strip()
                if iid in ingredient_map and mid in meddra_map:
                    pairs.add((iid, mid))

    print("3/4 Streaming product_adverse_effect.csv (this takes ~10-20 seconds)...")
    pae_path = ONSIDES_CSV_DIR / "product_adverse_effect.csv"
    with open(pae_path, encoding="utf-8", errors="replace", newline="") as f:
        reader = csv.reader(f)
        header = next(reader)
        idx_label = header.index("product_label_id")
        idx_section = header.index("label_section")
        idx_meddra = header.index("effect_meddra_id")

        for row in reader:
            if len(row) <= idx_meddra:
                continue
            if row[idx_section] not in ALLOWED_SECTIONS:
                continue
            iid = single_ing_labels.get(row[idx_label])
            if not iid:
                continue
            mid = row[idx_meddra]
            if mid in meddra_map:
                pairs.add((iid, mid))

    print(f"    - Unique OnSIDES (ingredient, side_effect) pairs: {len(pairs)}")
    return pairs


def merge_into_sider_db():
    if not DB_PATH.exists():
        raise FileNotFoundError(f"sider.db not found at {DB_PATH}. Run load_sider.py first.")

    meddra_map, ingredient_map, single_ing_labels = load_csv_mappings()
    onsides_pairs = extract_onsides_pairs(meddra_map, ingredient_map, single_ing_labels)

    print("4/4 Merging OnSIDES data into sider.db...")
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    ensure_source_columns(cur)
    reset_previous_onsides(cur)

    # Map existing SIDER drug names (lowercase) -> stitch_id
    name_to_stitch = {}
    for stitch_id, drug_name in cur.execute("SELECT stitch_id, drug_name FROM drugs"):
        name_to_stitch[drug_name.strip().lower()] = stitch_id

    # Map existing SIDER (stitch_id, lower(side_effect_name)) -> row id
    existing_se = {}
    for row_id, stitch_id, se_name in cur.execute("SELECT id, stitch_id, side_effect_name FROM side_effects"):
        existing_se[(stitch_id, se_name.strip().lower())] = row_id

    new_drugs = {}
    new_se_rows = []
    overlap_se_ids = set()
    added_se_keys = set()

    for iid, mid in onsides_pairs:
        drug_name = ingredient_map[iid]
        se_name = meddra_map[mid]
        drug_key = drug_name.lower()

        if drug_key in name_to_stitch:
            stitch_id = name_to_stitch[drug_key]
        else:
            stitch_id = f"RXNORM:{iid}"
            name_to_stitch[drug_key] = stitch_id
            new_drugs[stitch_id] = drug_name

        se_key = (stitch_id, se_name.lower())
        if se_key in existing_se:
            overlap_se_ids.add(existing_se[se_key])
        elif se_key not in added_se_keys:
            added_se_keys.add(se_key)
            new_se_rows.append((stitch_id, f"MEDDRA:{mid}", se_name, None, None, None, "OnSIDES"))

    cur.executemany(
        "INSERT OR IGNORE INTO drugs (stitch_id, drug_name, source) VALUES (?, ?, 'OnSIDES')",
        list(new_drugs.items()),
    )

    cur.executemany(
        """
        INSERT INTO side_effects
        (stitch_id, umls_cui, side_effect_name, frequency_desc, freq_lower, freq_upper, source)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        """,
        new_se_rows,
    )

    cur.executemany(
        "UPDATE side_effects SET source = 'SIDER+OnSIDES' WHERE id = ?",
        [(row_id,) for row_id in overlap_se_ids],
    )

    cur.execute("CREATE INDEX IF NOT EXISTS idx_se_source ON side_effects (source)")
    conn.commit()

    # Summary
    total_drugs = cur.execute("SELECT COUNT(*) FROM drugs").fetchone()[0]
    sider_drugs = cur.execute("SELECT COUNT(*) FROM drugs WHERE source = 'SIDER'").fetchone()[0]
    onsides_drugs = cur.execute("SELECT COUNT(*) FROM drugs WHERE source = 'OnSIDES'").fetchone()[0]
    se_stats = cur.execute("SELECT source, COUNT(*) FROM side_effects GROUP BY source").fetchall()
    conn.close()

    print("\nMerge completed successfully!")
    print(f"- Total drugs: {total_drugs} (SIDER: {sider_drugs}, New from OnSIDES: {onsides_drugs})")
    print("- Side effect records by source:")
    for src, cnt in se_stats:
        print(f"    * {src}: {cnt}")


if __name__ == "__main__":
    merge_into_sider_db()
