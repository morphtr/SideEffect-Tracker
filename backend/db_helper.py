"""
Database Helper for Side-Effect Lookups (SIDER 4.1 + OnSIDES v3.1.1)
Author: Onur Ak (231701041)
"""

import difflib
import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "sider.db"


def get_connection(db_path: Path = DB_PATH) -> sqlite3.Connection:
    if not db_path.exists():
        raise FileNotFoundError(
            f"SQLite database not found at '{db_path}'. "
            "Run 'python backend/load_sider.py' first to build sider.db."
        )
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    return conn


def _has_source_column(conn: sqlite3.Connection) -> bool:
    cols = {row["name"] for row in conn.execute("PRAGMA table_info(side_effects)")}
    return "source" in cols


def _merge_sources(src1: str, src2: str) -> str:
    if src1 == src2:
        return src1
    if "SIDER+OnSIDES" in (src1, src2) or {src1, src2} == {"SIDER", "OnSIDES"}:
        return "SIDER+OnSIDES"
    return src1


def search_drugs(query: str = "", limit: int = 20, db_path: Path = DB_PATH) -> list[str]:
    """Returns real drug names from SIDER + OnSIDES (supports prefix/substring search for the mobile app)."""
    cleaned = query.strip()
    conn = get_connection(db_path)
    cur = conn.cursor()

    if cleaned:
        rows = cur.execute(
            """
            SELECT DISTINCT drug_name
            FROM drugs
            WHERE LOWER(drug_name) LIKE LOWER(?)
            ORDER BY
                CASE WHEN LOWER(drug_name) LIKE LOWER(?) THEN 0 ELSE 1 END,
                drug_name ASC
            LIMIT ?
            """,
            (f"%{cleaned}%", f"{cleaned}%", limit),
        ).fetchall()
    else:
        rows = cur.execute(
            "SELECT DISTINCT drug_name FROM drugs ORDER BY drug_name ASC LIMIT ?",
            (limit,),
        ).fetchall()

    conn.close()
    return [row["drug_name"] for row in rows]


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
    """Returns matched drug info and its known side effects with frequencies and source."""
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
    source_expr = "COALESCE(s.source, 'SIDER')" if _has_source_column(conn) else "'SIDER'"

    query = f"""
        SELECT
            s.side_effect_name,
            s.frequency_desc,
            s.freq_lower,
            s.freq_upper,
            {source_expr} AS source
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

    # Deduplicate case-insensitively if a drug maps to multiple IDs
    unique_effects = {}
    for row in rows:
        name = row["side_effect_name"]
        key = name.lower()
        src = row["source"] or "SIDER"
        if key not in unique_effects:
            unique_effects[key] = {
                "side_effect": name,
                "frequency": row["frequency_desc"] or "unknown",
                "freq_lower": row["freq_lower"],
                "freq_upper": row["freq_upper"],
                "source": src,
            }
        else:
            unique_effects[key]["source"] = _merge_sources(unique_effects[key]["source"], src)

    results = list(unique_effects.values())

    return {
        "query": drug_name,
        "matched_drug": matched_drug,
        "typo_corrected": typo_corrected,
        "count": len(results),
        "side_effects": results,
    }


def match_symptoms_for_medicines(
    medicines: list[str],
    symptoms: list[str],
    db_path: Path = DB_PATH,
) -> dict:
    """
    Checks a list of symptoms against the known side effects of one or more medicines.
    Returns matched drug-side effect pairs (with frequency and data source) and unmatched symptoms.
    """
    cleaned_symptoms = [s.strip() for s in symptoms if s and s.strip()]
    medicines_checked = []
    matches = []
    matched_input_symptoms = set()

    for med in medicines:
        med_clean = med.strip()
        if not med_clean:
            continue

        drug_data = get_side_effects(med_clean, db_path)
        if not drug_data["matched_drug"]:
            medicines_checked.append({
                "query": med_clean,
                "matched_drug": None,
                "found": False,
                "typo_corrected": False,
            })
            continue

        matched_drug = drug_data["matched_drug"]
        medicines_checked.append({
            "query": med_clean,
            "matched_drug": matched_drug,
            "found": True,
            "typo_corrected": drug_data["typo_corrected"],
        })

        # Map lowercase side effect name -> full record
        se_lookup = {
            item["side_effect"].lower(): item
            for item in drug_data["side_effects"]
        }
        se_keys = list(se_lookup.keys())

        for symptom in cleaned_symptoms:
            sym_lower = symptom.lower()
            matched_record = se_lookup.get(sym_lower)

            # Fallback to close match for slight phrasing/spelling differences
            if matched_record is None:
                close = difflib.get_close_matches(sym_lower, se_keys, n=1, cutoff=0.82)
                if close:
                    matched_record = se_lookup[close[0]]

            if matched_record:
                matched_input_symptoms.add(symptom)
                matches.append({
                    "medicine": matched_drug,
                    "input_symptom": symptom,
                    "side_effect": matched_record["side_effect"],
                    "frequency": matched_record["frequency"],
                    "freq_lower": matched_record["freq_lower"],
                    "freq_upper": matched_record["freq_upper"],
                    "source": matched_record["source"],
                })

    unmatched = [s for s in cleaned_symptoms if s not in matched_input_symptoms]

    return {
        "medicines_checked": medicines_checked,
        "matches": matches,
        "unmatched_symptoms": unmatched,
    }


def get_all_side_effect_terms(db_path: Path = DB_PATH) -> list[str]:
    """Returns all unique standardized side-effect names (useful for Student 2's rapidfuzz matching)."""
    conn = get_connection(db_path)
    rows = conn.execute(
        """
        SELECT MIN(side_effect_name) AS side_effect_name
        FROM side_effects
        GROUP BY LOWER(side_effect_name)
        ORDER BY LOWER(side_effect_name) ASC
        """
    ).fetchall()
    conn.close()
    return [row["side_effect_name"] for row in rows]
