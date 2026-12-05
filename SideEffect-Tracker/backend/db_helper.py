"""
Database Helper for Side-Effect Lookups (Case & Typo Tolerant)
Author: Onur Ak (231701041)
"""

import difflib
import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "sider.db"


def get_connection(db_path: Path = DB_PATH) -> sqlite3.Connection:
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    return conn


def resolve_drug_name(query: str, db_path: Path = DB_PATH) -> tuple[str | None, bool]:
    """
    Matches a drug name case-insensitively and handles small spelling mistakes.
    Returns: (matched_drug_name, was_typo_corrected)
    """
    cleaned = query.strip()
    if not cleaned:
        return None, False

    conn = get_connection(db_path)
    cur = conn.cursor()

    # 1. Exact case-insensitive match
    exact = cur.execute(
        "SELECT drug_name FROM drugs WHERE LOWER(drug_name) = LOWER(?) LIMIT 1",
        (cleaned,),
    ).fetchone()

    if exact:
        conn.close()
        return exact["drug_name"], False

    # 2. Fuzzy match for small spelling mistakes (e.g., 'asprin' -> 'aspirin')
    all_drugs = cur.execute("SELECT DISTINCT drug_name FROM drugs").fetchall()
    conn.close()

    lower_to_original = {row["drug_name"].lower(): row["drug_name"] for row in all_drugs}
    matches = difflib.get_close_matches(
        cleaned.lower(),
        lower_to_original.keys(),
        n=1,
        cutoff=0.75,
    )

    if matches:
        return lower_to_original[matches[0]], True

    return None, False


def get_side_effects(drug_name: str, db_path: Path = DB_PATH) -> dict:
    """Returns matched drug info and its known side effects with frequencies."""
    matched_drug, typo_corrected = resolve_drug_name(drug_name, db_path)

    if not matched_drug:
        return {
            "query": drug_name,
            "matched_drug": None,
            "typo_corrected": False,
            "count": 0,
            "side_effects": [],
        }

    conn = get_connection(db_path)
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

    rows = cur.execute(query, (matched_drug,)).fetchall()
    conn.close()

    # Deduplicate if a drug name maps to multiple STITCH IDs
    unique_effects = {}
    for row in rows:
        name = row["side_effect_name"]
        if name not in unique_effects:
            unique_effects[name] = {
                "side_effect": name,
                "frequency": row["frequency_desc"] or "unknown",
                "freq_lower": row["freq_lower"],
                "freq_upper": row["freq_upper"],
            }

    results = list(unique_effects.values())

    return {
        "query": drug_name,
        "matched_drug": matched_drug,
        "typo_corrected": typo_corrected,
        "count": len(results),
        "side_effects": results,
    }


def get_all_side_effect_terms(db_path: Path = DB_PATH) -> list[str]:
    """Returns all unique standardized side-effect names (useful for Student 2's rapidfuzz matching)."""
    conn = get_connection(db_path)
    rows = conn.execute(
        "SELECT DISTINCT side_effect_name FROM side_effects ORDER BY side_effect_name ASC"
    ).fetchall()
    conn.close()
    return [row["side_effect_name"] for row in rows]


if __name__ == "__main__":
    drug = input("Enter drug name (e.g., aspirin or asprin): ").strip()
    data = get_side_effects(drug)

    if not data["matched_drug"]:
        print(f"No records found for '{drug}'.")
    else:
        if data["typo_corrected"]:
            print(f"Typo detected: '{drug}' -> matched '{data['matched_drug']}'")
        print(f"\nFound {data['count']} side effects for '{data['matched_drug']}' (showing first 20):\n")
        for item in data["side_effects"][:20]:
            print(f"- {item['side_effect']} (frequency: {item['frequency']})")
