"""
Database Helper for Side-Effect Lookups
Author: Onur Ak (231701041)
"""

import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "sider.db"


def get_side_effects(drug_name: str, db_path: Path = DB_PATH) -> list[dict]:
    """Returns a list of known side effects and frequencies for the given drug."""
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cur = conn.cursor()

    query = """
        SELECT
            s.side_effect_name,
            s.frequency_desc,
            s.freq_lower,
            s.freq_upper
        FROM drugs d
        JOIN side_effects s ON d.stitch_id = s.stitch_id
        WHERE LOWER(d.drug_name) = LOWER(?)
        ORDER BY
            (s.frequency_desc IS NULL),
            (s.freq_upper IS NULL),
            s.freq_upper DESC,
            s.side_effect_name ASC
    """

    rows = cur.execute(query, (drug_name.strip(),)).fetchall()
    conn.close()

    return [
        {
            "side_effect": row["side_effect_name"],
            "frequency": row["frequency_desc"] or "unknown",
            "freq_lower": row["freq_lower"],
            "freq_upper": row["freq_upper"],
        }
        for row in rows
    ]


if __name__ == "__main__":
    drug = input("Enter drug name (e.g., aspirin): ").strip()
    results = get_side_effects(drug)

    if not results:
        print(f"No records found for '{drug}'.")
    else:
        print(f"\nFound {len(results)} side effects for '{drug}' (showing first 20):\n")
        for item in results[:20]:
            print(f"- {item['side_effect']} (frequency: {item['frequency']})")