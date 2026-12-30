"""
openFDA Adverse-Event & Drug Label Safety Helper
Author: Onur Ak (231701041)
"""

from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import re
import threading
import requests

OPENFDA_URL = "https://api.fda.gov/drug/event.json"
OPENFDA_LABEL_URL = "https://api.fda.gov/drug/label.json"

_thread_local = threading.local()

_TR_TRANS = str.maketrans({
    "İ": "i", "I": "i", "ı": "i",
    "Ğ": "g", "ğ": "g",
    "Ü": "u", "ü": "u",
    "Ş": "s", "ş": "s",
    "Ö": "o", "ö": "o",
    "Ç": "c", "ç": "c",
})


def _get_session() -> requests.Session:
    """Returns a thread-local requests.Session to reuse HTTPS connections safely across workers."""
    session = getattr(_thread_local, "session", None)
    if session is None:
        session = requests.Session()
        _thread_local.session = session
    return session


def _norm_text(text: str) -> str:
    """Normalizes Turkish/English casing and diacritics consistently."""
    return re.sub(
        r"\s+",
        " ",
        text.strip().translate(_TR_TRANS).lower().replace("\u0307", ""),
    )


def _strip_allergy_noise(text_norm: str) -> str:
    """Strips filler phrases like 'allergy', 'alerjisi', 'allergic to' from an allergy string."""
    cleaned = re.sub(
        r"\b(allergic to|allergy|allergic|intolerance|sensitivity|alerjim var|alerjisi|alerjim|alerji|duyarliligi|duyarlilik)\b",
        " ",
        text_norm,
    )
    cleaned = re.sub(r"[^a-z0-9\s-]", " ", cleaned)
    return re.sub(r"\s+", " ", cleaned).strip()


# Maps common TR/EN chronic condition inputs to FDA label search terms
_RAW_CONDITION_SYNONYMS: dict[str, list[str]] = {
    "asthma": ["asthma", "bronchospasm"],
    "astım": ["asthma", "bronchospasm"],
    "ulcer": ["ulcer", "gastrointestinal bleeding", "stomach bleeding", "gi bleeding"],
    "mide ülseri": ["ulcer", "gastrointestinal bleeding", "stomach bleeding", "gi bleeding"],
    "ülser": ["ulcer", "gastrointestinal bleeding", "stomach bleeding", "gi bleeding"],
    "gastritis": ["stomach bleeding", "gastrointestinal", "ulcer"],
    "gastrit": ["stomach bleeding", "gastrointestinal", "ulcer"],
    "kidney": ["kidney", "renal", "nephro"],
    "kidney disease": ["kidney", "renal"],
    "böbrek": ["kidney", "renal"],
    "böbrek yetmezliği": ["kidney", "renal"],
    "liver": ["liver", "hepatic"],
    "liver disease": ["liver", "hepatic"],
    "karaciğer": ["liver", "hepatic"],
    "hypertension": ["high blood pressure", "hypertension"],
    "high blood pressure": ["high blood pressure", "hypertension"],
    "tansiyon": ["high blood pressure", "hypertension"],
    "yüksek tansiyon": ["high blood pressure", "hypertension"],
    "heart failure": ["heart failure", "cardiovascular", "heart disease"],
    "heart disease": ["heart disease", "cardiovascular", "heart failure"],
    "kalp": ["heart disease", "heart failure", "cardiovascular"],
    "kalp yetmezliği": ["heart failure", "cardiovascular"],
    "diabetes": ["diabetes", "blood sugar", "hypoglycemia", "hyperglycemia"],
    "diyabet": ["diabetes", "blood sugar", "hypoglycemia"],
    "şeker": ["diabetes", "blood sugar", "hypoglycemia"],
    "pregnancy": ["pregnant", "pregnancy"],
    "pregnant": ["pregnant", "pregnancy"],
    "hamile": ["pregnant", "pregnancy"],
    "hamilelik": ["pregnant", "pregnancy"],
    "gebelik": ["pregnant", "pregnancy"],
    "bleeding disorder": ["bleeding", "hemorrhage", "coagulation"],
    "kanama bozukluğu": ["bleeding", "hemorrhage", "coagulation"],
    "glaucoma": ["glaucoma"],
    "glokom": ["glaucoma"],
    "epilepsy": ["seizure", "epilepsy", "convulsion"],
    "epilepsi": ["seizure", "epilepsy", "convulsion"],
}
CONDITION_SYNONYMS: dict[str, list[str]] = {
    _norm_text(k): v for k, v in _RAW_CONDITION_SYNONYMS.items()
}

# Drug class memberships for allergy cross-reactivity & FDA interaction matching
DRUG_CLASSES: dict[str, set[str]] = {
    "nsaid": {"ibuprofen", "aspirin", "naproxen", "flurbiprofen", "diclofenac", "etodolac", "ketoprofen", "meloxicam"},
    "penicillin": {"amoxicillin", "ampicillin", "penicillin"},
    "anticoagulant": {"warfarin", "rivaroxaban", "apixaban", "heparin"},
    "antiplatelet": {"aspirin", "clopidogrel"},
    "ssri": {"sertraline", "fluoxetine", "escitalopram", "citalopram", "paroxetine"},
    "corticosteroid": {"prednisolone", "methylprednisolone", "dexamethasone"},
    "macrolide": {"azithromycin", "clarithromycin", "erythromycin"},
    "fluoroquinolone": {"ciprofloxacin", "levofloxacin", "moxifloxacin"},
}

# Only clinically cross-reactive classes trigger class-based allergy warnings
CROSS_REACTIVE_ALLERGY_CLASSES: set[str] = {
    "nsaid",
    "penicillin",
    "corticosteroid",
    "macrolide",
    "fluoroquinolone",
}

_RAW_ALLERGY_CLASS_ALIASES: dict[str, str] = {
    "penisilin": "penicillin",
    "penicillin": "penicillin",
    "amoksisilin": "penicillin",
    "augmentin": "penicillin",
    "klamoks": "penicillin",
    "amoklavin": "penicillin",
    "largopen": "penicillin",
    "nsaid": "nsaid",
    "nsaids": "nsaid",
    "nonsteroidal": "nsaid",
    "ağrı kesici": "nsaid",
    "asetilsalisilik": "nsaid",
    "acetylsalicylic": "nsaid",
    "nurofen": "nsaid",
    "advil": "nsaid",
    "dolven": "nsaid",
    "brufen": "nsaid",
    "ibufen": "nsaid",
    "ibucold": "nsaid",
    "coraspin": "nsaid",
    "ecopirin": "nsaid",
    "majezik": "nsaid",
    "apranax": "nsaid",
    "naproksen": "nsaid",
    "voltaren": "nsaid",
    "diklofenak": "nsaid",
    "dikloron": "nsaid",
    "etol": "nsaid",
    "steroid": "corticosteroid",
    "kortizon": "corticosteroid",
    "prednol": "corticosteroid",
    "makrolid": "macrolide",
    "macrolide": "macrolide",
    "kinolon": "fluoroquinolone",
    "fluoroquinolone": "fluoroquinolone",
    "cipro": "fluoroquinolone",
}
ALLERGY_CLASS_ALIASES: dict[str, str] = {
    _norm_text(k): v for k, v in _RAW_ALLERGY_CLASS_ALIASES.items()
}

CLASS_INTERACTION_KEYWORDS: dict[str, list[str]] = {
    "nsaid": ["nsaid", "nonsteroidal anti-inflammatory"],
    "anticoagulant": ["anticoagulant", "blood thinner", "warfarin"],
    "antiplatelet": ["antiplatelet", "blood thinner", "aspirin"],
    "ssri": ["ssri", "selective serotonin reuptake"],
    "corticosteroid": ["corticosteroid", "steroid"],
}

# Offline fallback rules for well-known high-risk interactions if openFDA is unreachable
KNOWN_HIGH_RISK_CLASS_PAIRS: dict[frozenset[str], str] = {
    frozenset({"nsaid", "anticoagulant"}): "Combining an NSAID with a blood thinner (anticoagulant) increases the risk of serious bleeding.",
    frozenset({"nsaid", "antiplatelet"}): "Combining an NSAID with an antiplatelet drug increases gastrointestinal bleeding risk and may reduce aspirin's heart-protective effect.",
    frozenset({"nsaid", "corticosteroid"}): "Combining an NSAID with a corticosteroid increases the risk of stomach ulcer and GI bleeding.",
    frozenset({"nsaid", "ssri"}): "Combining an NSAID with an SSRI antidepressant increases the risk of gastrointestinal bleeding.",
    frozenset({"anticoagulant", "antiplatelet"}): "Combining an anticoagulant with an antiplatelet medicine significantly increases bleeding risk.",
}


@lru_cache(maxsize=512)
def get_adverse_event_count(drug_name: str, side_effect: str, timeout: int = 5) -> int | None:
    """
    Returns the total number of adverse-event reports in openFDA
    for a given (drug_name, side_effect) pair.
    Returns 0 if no reports exist, or None if the external API is unreachable.
    """
    drug = drug_name.strip().replace('"', "")
    reaction = side_effect.strip().replace('"', "")
    if not drug or not reaction:
        return 0

    search_query = (
        f'patient.drug.medicinalproduct:"{drug}" '
        f'AND patient.reaction.reactionmeddrapt:"{reaction}"'
    )

    try:
        response = _get_session().get(
            OPENFDA_URL,
            params={"search": search_query, "limit": 1},
            timeout=timeout,
        )
        if response.status_code == 404:
            return 0
        response.raise_for_status()
        data = response.json()
        return int(data.get("meta", {}).get("results", {}).get("total", 0))
    except (requests.RequestException, ValueError, TypeError):
        return None


def _join_label_fields(record: dict, keys: list[str]) -> str:
    parts = []
    for key in keys:
        val = record.get(key)
        if isinstance(val, list):
            parts.extend(str(item).strip() for item in val if item)
        elif isinstance(val, str) and val.strip():
            parts.append(val.strip())
    return " ".join(parts)


@lru_cache(maxsize=256)
def _fetch_label_cached(drug_lower: str, timeout: int = 6) -> tuple | None:
    """
    Fetches official FDA drug label safety sections (contraindications, warnings,
    drug_interactions, boxed_warning) for a drug name.
    Returns a hashable tuple for safe caching, or None on network error.
    """
    cleaned = drug_lower.strip().replace('"', "")
    if not cleaned:
        return None

    queries = [
        f'openfda.generic_name:"{cleaned}"',
        f'openfda.substance_name:"{cleaned}" OR openfda.brand_name:"{cleaned}"',
    ]

    session = _get_session()
    for query in queries:
        try:
            response = session.get(
                OPENFDA_LABEL_URL,
                params={"search": query, "limit": 1},
                timeout=timeout,
            )
            if response.status_code == 404:
                continue
            response.raise_for_status()
            results = response.json().get("results", [])
            if not results:
                continue
            rec = results[0]
            boxed = _join_label_fields(rec, ["boxed_warning"])
            contraindications = _join_label_fields(rec, ["contraindications", "do_not_use"])
            warnings = _join_label_fields(rec, ["warnings", "warnings_and_cautions", "ask_doctor"])
            interactions = _join_label_fields(rec, ["drug_interactions", "ask_doctor_or_pharmacist"])
            return (True, boxed, contraindications, warnings, interactions)
        except (requests.RequestException, ValueError, TypeError):
            return None

    return (False, "", "", "", "")


def get_drug_label_safety(drug_name: str, timeout: int = 6) -> dict | None:
    """Returns official openFDA drug label safety text sections, or None if unreachable."""
    cached = _fetch_label_cached(drug_name.strip().lower(), timeout)
    if cached is None:
        return None
    found, boxed, contraindications, warnings, interactions = cached
    return {
        "found": found,
        "boxed_warning": boxed,
        "contraindications": contraindications,
        "warnings": warnings,
        "drug_interactions": interactions,
    }


def _extract_snippet(text: str, keyword: str, window: int = 120) -> str:
    """Extracts a clean short excerpt around the first occurrence of keyword."""
    match = re.search(re.escape(keyword), text, flags=re.IGNORECASE)
    if not match:
        return ""
    start = max(0, match.start() - window)
    end = min(len(text), match.end() + window)
    snippet = re.sub(r"\s+", " ", text[start:end]).strip()
    if start > 0:
        snippet = "..." + snippet
    if end < len(text):
        snippet = snippet + "..."
    return snippet


def _get_drug_classes(ingredient: str) -> set[str]:
    low = _norm_text(ingredient)
    return {cls for cls, members in DRUG_CLASSES.items() if low in members}


def _resolve_allergy_ingredients(allergy_raw: str, allergy_core: str) -> set[str]:
    """
    Resolves an allergy string (e.g., 'Parol', 'Paracetamol', 'Parol alerjisi')
    into canonical active ingredient(s) using exact DB/brand/alias lookup only
    (fuzzy matches are ignored to avoid false positives on food/pollen allergies).
    """
    try:
        from backend.db_helper import resolve_drug_details
    except ImportError:
        try:
            from db_helper import resolve_drug_details
        except ImportError:
            return set()

    resolved: set[str] = set()
    candidates = [
        c for c in dict.fromkeys([allergy_raw.strip(), allergy_core.strip()])
        if len(c) >= 3
    ]
    for cand in candidates:
        try:
            details = resolve_drug_details(cand)
        except Exception:
            continue
        if details.get("found") and not details.get("typo_corrected"):
            for ing in details.get("ingredients", []):
                norm_ing = _norm_text(ing)
                if norm_ing:
                    resolved.add(norm_ing)
            primary = details.get("resolved_ingredient")
            if primary:
                resolved.add(_norm_text(primary))
    return resolved


def _extract_allergy_classes(allergy_norm: str, resolved_ingredients: set[str]) -> set[str]:
    """
    Infers cross-reactive drug classes from an allergy phrase or its resolved
    active ingredient(s) (e.g., 'Aspirin', 'penicillin allergy', 'ağrı kesici').
    """
    matched_classes: set[str] = set()

    for alias, cls in ALLERGY_CLASS_ALIASES.items():
        if cls in CROSS_REACTIVE_ALLERGY_CLASSES and re.search(rf"\b{re.escape(alias)}\b", allergy_norm):
            matched_classes.add(cls)

    for cls in CROSS_REACTIVE_ALLERGY_CLASSES:
        for member in DRUG_CLASSES.get(cls, set()):
            if re.search(rf"\b{re.escape(member)}\b", allergy_norm):
                matched_classes.add(cls)
                break

    for r_ing in resolved_ingredients:
        matched_classes |= (_get_drug_classes(r_ing) & CROSS_REACTIVE_ALLERGY_CLASSES)

    return matched_classes


def check_drug_safety_before_taking(
    candidate_ingredients: list[str],
    current_medicines: list[dict],
    allergies: list[str],
    chronic_conditions: list[str],
    timeout: int = 6,
) -> dict:
    """
    Checks a candidate drug (one or more active ingredients) against the user's
    allergies, chronic conditions, and current medicines using openFDA drug labels
    plus local class-level safety rules.
    """
    allergy_warnings: list[dict] = []
    condition_warnings: list[dict] = []
    interaction_warnings: list[dict] = []
    label_available = False

    clean_allergies = [a.strip() for a in allergies if a and a.strip()]
    clean_conditions = [c.strip() for c in chronic_conditions if c and c.strip()]
    unique_ingredients = list(dict.fromkeys(ing.strip() for ing in candidate_ingredients if ing and ing.strip()))

    # Pre-resolve user allergies once (supports TR brands/aliases like Parol & Paracetamol)
    parsed_allergies = []
    for allergy in clean_allergies:
        al_norm = _norm_text(allergy)
        al_core = _strip_allergy_noise(al_norm)
        al_resolved = _resolve_allergy_ingredients(allergy, al_core)
        al_classes = _extract_allergy_classes(al_norm, al_resolved)
        parsed_allergies.append((allergy, al_norm, al_core, al_resolved, al_classes))

    # Fetch FDA labels concurrently when checking multi-ingredient combination drugs
    labels_by_ing: dict[str, dict | None] = {}
    if len(unique_ingredients) == 1:
        ing0 = unique_ingredients[0].lower()
        labels_by_ing[ing0] = get_drug_label_safety(ing0, timeout=timeout)
    elif len(unique_ingredients) > 1:
        with ThreadPoolExecutor(max_workers=min(4, len(unique_ingredients))) as executor:
            futures = {
                executor.submit(get_drug_label_safety, ing.lower(), timeout): ing.lower()
                for ing in unique_ingredients
            }
            for fut, ing_key in futures.items():
                labels_by_ing[ing_key] = fut.result()

    for ingredient in unique_ingredients:
        ing_lower = _norm_text(ingredient)
        ing_classes = _get_drug_classes(ing_lower)
        ing_cross_classes = ing_classes & CROSS_REACTIVE_ALLERGY_CLASSES

        # 1. Allergy check (direct text + resolved brand/alias ingredient + class cross-reactivity)
        for allergy, al_norm, al_core, al_resolved, al_classes in parsed_allergies:
            direct_match = (
                ing_lower in al_resolved
                or bool(re.search(rf"\b{re.escape(ing_lower)}\b", al_norm))
                or (len(al_core) >= 3 and (al_core == ing_lower or al_core in ing_lower))
            )

            if direct_match:
                allergy_warnings.append({
                    "severity": "high",
                    "ingredient": ingredient,
                    "allergy": allergy,
                    "message": f"Your profile lists an allergy ('{allergy}') that matches active ingredient '{ingredient}'.",
                    "source": "Profile Safety Rule",
                })
                continue

            shared_classes = al_classes & ing_cross_classes
            if shared_classes:
                cls_label = ", ".join(sorted(c.upper() for c in shared_classes))
                allergy_warnings.append({
                    "severity": "high",
                    "ingredient": ingredient,
                    "allergy": allergy,
                    "message": (
                        f"Your listed allergy ('{allergy}') is linked to the {cls_label} drug class, "
                        f"which includes '{ingredient}' (risk of cross-reactivity)."
                    ),
                    "source": "Profile Safety Rule",
                })

        label = labels_by_ing.get(ingredient.lower())
        if label and label["found"]:
            label_available = True

        # 2. Chronic condition check against FDA Contraindications / Warnings
        if label and label["found"]:
            for condition in clean_conditions:
                cond_lower = _norm_text(condition)
                keywords = CONDITION_SYNONYMS.get(cond_lower, [cond_lower])

                matched_section = None
                matched_kw = None
                matched_text = ""

                high_text = f"{label['boxed_warning']} {label['contraindications']}".strip()
                for kw in keywords:
                    if re.search(rf"\b{re.escape(kw)}", high_text, flags=re.IGNORECASE):
                        matched_section = "contraindications"
                        matched_kw = kw
                        matched_text = high_text
                        break

                if not matched_section and label["warnings"]:
                    for kw in keywords:
                        if re.search(rf"\b{re.escape(kw)}", label["warnings"], flags=re.IGNORECASE):
                            matched_section = "warnings"
                            matched_kw = kw
                            matched_text = label["warnings"]
                            break

                if matched_section and matched_kw:
                    condition_warnings.append({
                        "severity": "high" if matched_section == "contraindications" else "moderate",
                        "ingredient": ingredient,
                        "condition": condition,
                        "section": matched_section,
                        "excerpt": _extract_snippet(matched_text, matched_kw),
                        "message": (
                            f"Official FDA label lists a {matched_section[:-1]} involving '{condition}' for {ingredient}."
                        ),
                        "source": "openFDA Drug Label",
                    })

        # 3. Drug-drug interaction check (current medicines vs candidate)
        for cur in current_medicines:
            cur_input = cur["query"]
            cur_ing = _norm_text(cur.get("resolved_ingredient") or cur_input)
            if not cur_ing:
                continue

            if cur_ing == ing_lower:
                interaction_warnings.append({
                    "severity": "high",
                    "ingredient": ingredient,
                    "other_medicine": cur_input,
                    "excerpt": "",
                    "message": f"Duplicate active ingredient: both medicines contain '{ingredient}'. Taking both may cause an overdose.",
                    "source": "Duplicate Ingredient Rule",
                })
                continue

            cur_classes = _get_drug_classes(cur_ing)
            matched_via_label = False

            if label and label["found"]:
                inter_text = f"{label['drug_interactions']} {label['contraindications']} {label['warnings']}".strip()
                search_terms = [cur_ing]
                for cls in cur_classes:
                    search_terms.extend(CLASS_INTERACTION_KEYWORDS.get(cls, []))

                for term in search_terms:
                    if re.search(rf"\b{re.escape(term)}\b", inter_text, flags=re.IGNORECASE):
                        interaction_warnings.append({
                            "severity": "high" if term in (cur_ing, "warfarin", "anticoagulant", "blood thinner") else "moderate",
                            "ingredient": ingredient,
                            "other_medicine": cur_input,
                            "excerpt": _extract_snippet(inter_text, term),
                            "message": f"Potential interaction noted in FDA label between {ingredient} and {cur_input}.",
                            "source": "openFDA Drug Label",
                        })
                        matched_via_label = True
                        break

            if not matched_via_label:
                for c1 in ing_classes:
                    for c2 in cur_classes:
                        if c1 == c2 and c1 == "nsaid":
                            interaction_warnings.append({
                                "severity": "high",
                                "ingredient": ingredient,
                                "other_medicine": cur_input,
                                "excerpt": "",
                                "message": f"Both {ingredient} and {cur_input} are NSAIDs. Taking multiple NSAIDs together increases stomach bleeding and kidney risk.",
                                "source": "Clinical Class Safety Rule",
                            })
                            matched_via_label = True
                            break
                        pair_msg = KNOWN_HIGH_RISK_CLASS_PAIRS.get(frozenset({c1, c2}))
                        if pair_msg:
                            interaction_warnings.append({
                                "severity": "high",
                                "ingredient": ingredient,
                                "other_medicine": cur_input,
                                "excerpt": "",
                                "message": pair_msg,
                                "source": "Clinical Class Safety Rule",
                            })
                            matched_via_label = True
                            break
                    if matched_via_label:
                        break

    all_warnings = allergy_warnings + condition_warnings + interaction_warnings
    if any(w["severity"] == "high" for w in all_warnings):
        risk_level = "high"
        advice = "High-priority warning detected. Do NOT take this medicine before consulting your doctor or pharmacist."
    elif all_warnings:
        risk_level = "moderate"
        advice = "Caution advised. Ask your doctor or pharmacist before taking this medicine."
    elif label_available:
        risk_level = "low"
        advice = "No conflicts found against your listed allergies, conditions, or medicines in the checked FDA label. Always read the leaflet and consult a healthcare professional if unsure."
    else:
        risk_level = "unknown"
        advice = "Official FDA label data could not be reached for this medicine. Check with your doctor or pharmacist before taking it."

    return {
        "risk_level": risk_level,
        "advice": advice,
        "fda_label_checked": label_available,
        "allergy_warnings": allergy_warnings,
        "condition_warnings": condition_warnings,
        "interaction_warnings": interaction_warnings,
        "total_warnings": len(all_warnings),
        "disclaimer": "Educational prototype only — not medical advice. Always consult a doctor or pharmacist before starting or stopping any medication.",
    }
