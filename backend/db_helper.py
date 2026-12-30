"""
Database Helper for Side-Effect Lookups (SIDER 4.1 + OnSIDES v3.1.1 + TR Brand Equivalents)
Author: Onur Ak (231701041)
"""

import difflib
from functools import lru_cache
import json
import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "sider.db"
EQUIVALENTS_PATH = Path(__file__).resolve().parent / "tr_equivalents.json"


def _norm_key(text: str) -> str:
    """Normalizes Turkish/English casing safely (handles dotted/dotless İ/I/ı)."""
    return (
        text.strip()
        .replace("İ", "i")
        .replace("I", "i")
        .replace("ı", "i")
        .lower()
        .replace("\u0307", "")
    )


@lru_cache(maxsize=1)
def _load_tr_equivalents() -> dict:
    """Loads optional Turkish brand & alias mappings from tr_equivalents.json."""
    if not EQUIVALENTS_PATH.exists():
        return {"metadata": {}, "ingredient_aliases": {}, "brands": []}
    with EQUIVALENTS_PATH.open("r", encoding="utf-8") as fh:
        data = json.load(fh)
    return {
        "metadata": data.get("metadata", {}),
        "ingredient_aliases": {
            _norm_key(k): v.strip().lower()
            for k, v in data.get("ingredient_aliases", {}).items()
        },
        "brands": data.get("brands", []),
    }


def _find_brand_entry(query: str, allow_fuzzy: bool = False) -> tuple[dict | None, bool]:
    """Finds a brand entry in tr_equivalents.json by exact or optional fuzzy match."""
    key = _norm_key(query)
    if not key:
        return None, False

    eq_data = _load_tr_equivalents()
    norm_map = {_norm_key(item["brand"]): item for item in eq_data["brands"]}

    if key in norm_map:
        return norm_map[key], False

    if allow_fuzzy:
        close = difflib.get_close_matches(key, norm_map.keys(), n=1, cutoff=0.80)
        if close:
            return norm_map[close[0]], True

    return None, False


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


def _exact_db_drug(cur: sqlite3.Cursor, name: str) -> str | None:
    row = cur.execute(
        "SELECT drug_name FROM drugs WHERE LOWER(drug_name) = LOWER(?) LIMIT 1",
        (name.strip(),),
    ).fetchone()
    return row["drug_name"] if row else None


def search_drugs(query: str = "", limit: int = 20, db_path: Path = DB_PATH) -> list[str]:
    """Returns real drug names from SIDER + OnSIDES (also recognizes TR brand/alias queries)."""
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
        results = [row["drug_name"] for row in rows]

        # If the user typed a TR brand or alias (e.g., 'parol', 'nurofen', 'paracetamol'),
        # surface its mapped active ingredient from the database as well.
        norm_q = _norm_key(cleaned)
        eq_data = _load_tr_equivalents()
        extra_ingredients: list[str] = []

        if norm_q in eq_data["ingredient_aliases"]:
            extra_ingredients.append(eq_data["ingredient_aliases"][norm_q])

        for item in eq_data["brands"]:
            if norm_q in _norm_key(item["brand"]):
                extra_ingredients.append(item["primary_ingredient"])

        existing_lower = {r.lower() for r in results}
        for ing in extra_ingredients:
            if len(results) >= limit:
                break
            db_name = _exact_db_drug(cur, ing)
            if db_name and db_name.lower() not in existing_lower:
                results.append(db_name)
                existing_lower.add(db_name.lower())
    else:
        rows = cur.execute(
            "SELECT DISTINCT drug_name FROM drugs ORDER BY drug_name ASC LIMIT ?",
            (limit,),
        ).fetchall()
        results = [row["drug_name"] for row in rows]

    conn.close()
    return results


def resolve_drug_name(query: str, db_path: Path = DB_PATH) -> tuple[str | None, bool]:
    """
    Matches a drug name case-insensitively, resolves TR brands/aliases, and handles typos.
    Returns: (matched_drug_name, was_typo_corrected)
    """
    cleaned = query.strip()
    if not cleaned:
        return None, False

    conn = get_connection(db_path)
    cur = conn.cursor()

    # 1. Exact case-insensitive match in SQLite
    exact = _exact_db_drug(cur, cleaned)
    if exact:
        conn.close()
        return exact, False

    # 2. Exact TR alias or brand-name mapping (e.g., 'Parol' -> 'acetaminophen')
    eq_data = _load_tr_equivalents()
    norm_q = _norm_key(cleaned)

    aliased = eq_data["ingredient_aliases"].get(norm_q)
    if aliased:
        db_match = _exact_db_drug(cur, aliased)
        if db_match:
            conn.close()
            return db_match, False

    brand_entry, _ = _find_brand_entry(cleaned, allow_fuzzy=False)
    if brand_entry:
        db_match = _exact_db_drug(cur, brand_entry["primary_ingredient"])
        if db_match:
            conn.close()
            return db_match, False

    # 3. Fuzzy match against database drug names (e.g., 'ASPRIN' -> 'aspirin')
    all_drugs = cur.execute("SELECT DISTINCT drug_name FROM drugs").fetchall()
    lower_to_original = {row["drug_name"].lower(): row["drug_name"] for row in all_drugs}
    matches = difflib.get_close_matches(
        norm_q,
        lower_to_original.keys(),
        n=1,
        cutoff=0.75,
    )
    if matches:
        conn.close()
        return lower_to_original[matches[0]], True

    # 4. Fuzzy match against TR brand names (e.g., 'Nurofn' -> 'Nurofen' -> 'ibuprofen')
    fuzzy_brand, was_fuzzy = _find_brand_entry(cleaned, allow_fuzzy=True)
    if fuzzy_brand:
        db_match = _exact_db_drug(cur, fuzzy_brand["primary_ingredient"])
        conn.close()
        if db_match:
            return db_match, was_fuzzy

    conn.close()
    return None, False


def resolve_drug_details(query: str, db_path: Path = DB_PATH) -> dict:
    """
    Resolves a drug or TR brand query into its active ingredient(s) and metadata.
    Used by pre-check safety verification and equivalent lookup endpoints.
    """
    cleaned = query.strip()
    if not cleaned:
        return {
            "query": query,
            "found": False,
            "matched_brand": None,
            "resolved_ingredient": None,
            "ingredients": [],
            "is_combination": False,
            "category": None,
            "typo_corrected": False,
        }

    # Check exact TR brand first so combination drugs keep all their active ingredients
    brand_entry, brand_typo = _find_brand_entry(cleaned, allow_fuzzy=False)
    if brand_entry:
        matched_db, _ = resolve_drug_name(brand_entry["primary_ingredient"], db_path)
        primary = matched_db or brand_entry["primary_ingredient"]
        return {
            "query": cleaned,
            "found": True,
            "matched_brand": brand_entry["brand"],
            "resolved_ingredient": primary,
            "ingredients": list(brand_entry["ingredients"]),
            "is_combination": bool(brand_entry["is_combination"]),
            "category": brand_entry.get("category"),
            "typo_corrected": brand_typo,
        }

    # Otherwise resolve against DB + aliases + fuzzy matching
    matched_db, typo_corrected = resolve_drug_name(cleaned, db_path)
    if matched_db:
        # Check if fuzzy brand matched
        fuzzy_brand, _ = _find_brand_entry(cleaned, allow_fuzzy=True)
        if typo_corrected and fuzzy_brand and fuzzy_brand["primary_ingredient"].lower() == matched_db.lower():
            return {
                "query": cleaned,
                "found": True,
                "matched_brand": fuzzy_brand["brand"],
                "resolved_ingredient": matched_db,
                "ingredients": list(fuzzy_brand["ingredients"]),
                "is_combination": bool(fuzzy_brand["is_combination"]),
                "category": fuzzy_brand.get("category"),
                "typo_corrected": True,
            }
        return {
            "query": cleaned,
            "found": True,
            "matched_brand": None,
            "resolved_ingredient": matched_db,
            "ingredients": [matched_db.lower()],
            "is_combination": False,
            "category": None,
            "typo_corrected": typo_corrected,
        }

    return {
        "query": cleaned,
        "found": False,
        "matched_brand": None,
        "resolved_ingredient": None,
        "ingredients": [],
        "is_combination": False,
        "category": None,
        "typo_corrected": False,
    }


def get_drug_equivalents(drug_name: str, db_path: Path = DB_PATH) -> dict:
    """
    Finds Turkish brand equivalents sharing the exact same active ingredient(s),
    plus related drugs sharing the primary ingredient (e.g., single vs. combination).
    """
    details = resolve_drug_details(drug_name, db_path)
    if not details["found"]:
        return {
            "query": drug_name,
            "found": False,
            "matched_brand": None,
            "primary_ingredient": None,
            "ingredients": [],
            "is_combination": False,
            "exact_equivalents": [],
            "shared_ingredient_brands": [],
            "combination_warning": None,
            "disclaimer": _load_tr_equivalents()["metadata"].get("disclaimer", ""),
        }

    eq_data = _load_tr_equivalents()
    target_ingredients = sorted(i.lower() for i in details["ingredients"])
    primary_lower = (details["resolved_ingredient"] or "").lower()
    matched_brand_key = _norm_key(details["matched_brand"]) if details["matched_brand"] else None

    exact_equivalents = []
    shared_ingredient_brands = []

    for item in eq_data["brands"]:
        if matched_brand_key and _norm_key(item["brand"]) == matched_brand_key:
            continue
        item_ings = sorted(i.lower() for i in item["ingredients"])
        entry_out = {
            "brand": item["brand"],
            "ingredients": item["ingredients"],
            "is_combination": bool(item["is_combination"]),
            "category": item.get("category"),
        }
        if item_ings == target_ingredients:
            exact_equivalents.append(entry_out)
        elif primary_lower and primary_lower in item_ings:
            shared_ingredient_brands.append(entry_out)

    combination_warning = None
    if details["is_combination"]:
        combination_warning = (
            f"{details['matched_brand'] or drug_name} is a combination medicine "
            f"({', '.join(details['ingredients'])}). Single-ingredient medicines listed under "
            "'shared_ingredient_brands' are NOT exact substitutes — consult a pharmacist or doctor."
        )
    elif shared_ingredient_brands:
        combination_warning = (
            "Medicines under 'shared_ingredient_brands' contain additional active ingredients "
            "and are NOT exact substitutes without medical advice."
        )

    return {
        "query": drug_name,
        "found": True,
        "matched_brand": details["matched_brand"],
        "primary_ingredient": details["resolved_ingredient"],
        "ingredients": details["ingredients"],
        "is_combination": details["is_combination"],
        "typo_corrected": details["typo_corrected"],
        "exact_equivalents": exact_equivalents,
        "shared_ingredient_brands": shared_ingredient_brands,
        "combination_warning": combination_warning,
        "disclaimer": eq_data["metadata"].get(
            "disclaimer",
            "Educational reference only. Always consult a doctor or pharmacist before switching medicines.",
        ),
    }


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
