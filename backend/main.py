"""
SideEffect Tracker REST API (FastAPI)
Author: Onur Ak (231701041)
"""

from concurrent.futures import ThreadPoolExecutor
import sys
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

ROOT_DIR = Path(__file__).resolve().parent.parent
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

try:
    from dotenv import load_dotenv

    load_dotenv(ROOT_DIR / ".env")
except ImportError:
    pass

try:
    from backend.db_helper import (
        get_all_side_effect_terms,
        get_drug_equivalents,
        get_side_effects,
        match_symptoms_for_medicines,
        resolve_drug_details,
        search_drugs,
    )
    from backend.openfda_helper import (
        check_drug_safety_before_taking,
        get_adverse_event_count,
    )
except ImportError:
    from db_helper import (
        get_all_side_effect_terms,
        get_drug_equivalents,
        get_side_effects,
        match_symptoms_for_medicines,
        resolve_drug_details,
        search_drugs,
    )
    from openfda_helper import (
        check_drug_safety_before_taking,
        get_adverse_event_count,
    )

from llm.gemini_demo import ExtractionError, extract_symptoms
from llm.sider_match import match_symptoms

app = FastAPI(
    title="SideEffect Tracker API",
    description=(
        "REST API for looking up known drug side effects from SIDER 4.1 + OnSIDES v3.1.1, "
        "checking pre-take safety (allergies, chronic conditions, drug interactions via openFDA labels), "
        "finding Turkish brand equivalents, extracting symptoms with Gemini + RapidFuzz, "
        "and fetching real-world adverse-event counts from openFDA."
    ),
    version="1.3.1",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def _attach_openfda_counts(items: list[dict], get_pair) -> None:
    """Fetches openFDA adverse-event counts concurrently and deduplicates identical pairs."""
    if not items:
        return
    unique_pairs = list(dict.fromkeys(get_pair(item) for item in items))
    if len(unique_pairs) == 1:
        drug, se = unique_pairs[0]
        counts = {(drug, se): get_adverse_event_count(drug, se)}
    else:
        max_workers = min(8, len(unique_pairs))
        with ThreadPoolExecutor(max_workers=max_workers) as executor:
            future_map = {
                executor.submit(get_adverse_event_count, drug, se): (drug, se)
                for drug, se in unique_pairs
            }
            counts = {pair: fut.result() for fut, pair in future_map.items()}

    for item in items:
        item["openfda_reports"] = counts[get_pair(item)]


class SideEffectCheckRequest(BaseModel):
    medicines: list[str] = Field(
        ...,
        min_length=1,
        description="List of medicines the user is taking.",
    )
    symptoms: list[str] = Field(
        ...,
        min_length=1,
        description="List of symptoms extracted from the user's diary note.",
    )

    model_config = {
        "json_schema_extra": {
            "example": {
                "medicines": ["aspirin", "ibuprofen"],
                "symptoms": ["Nausea", "Dizziness", "Headache"],
            }
        }
    }


class AnalyzeNoteRequest(BaseModel):
    medicines: list[str] = Field(
        ...,
        min_length=1,
        description="List of medicines the user is taking.",
    )
    note: str = Field(
        ...,
        description="Free-text daily diary note written by the user.",
    )

    model_config = {
        "json_schema_extra": {
            "example": {
                "medicines": ["ibuprofen", "aspirin"],
                "note": "I felt dizzy after lunch and my skin was itchy.",
            }
        }
    }


class PreCheckDrugRequest(BaseModel):
    candidate_drug: str = Field(
        ...,
        min_length=1,
        description="Drug or Turkish brand name the user plans to take (e.g., 'Nurofen', 'ibuprofen').",
    )
    current_medicines: list[str] = Field(
        default_factory=list,
        description="Medicines the user is currently taking (generic or TR brand names).",
    )
    allergies: list[str] = Field(
        default_factory=list,
        description="User's known allergies from My Profile.",
    )
    chronic_conditions: list[str] = Field(
        default_factory=list,
        description="User's chronic conditions from My Profile (TR or EN).",
    )

    model_config = {
        "json_schema_extra": {
            "example": {
                "candidate_drug": "Nurofen",
                "current_medicines": ["Coumadin", "Parol"],
                "allergies": ["penicillin allergy"],
                "chronic_conditions": ["astım", "mide ülseri"],
            }
        }
    }


@app.get("/")
def root():
    return {
        "message": "SideEffect Tracker API is running.",
        "docs_url": "/docs",
        "endpoints": [
            "GET /drugs",
            "GET /drugs/{drug_name}/side-effects",
            "GET /drugs/{drug_name}/equivalents",
            "GET /side-effects/terms",
            "POST /check-side-effects",
            "POST /analyze-note",
            "POST /pre-check-drug",
        ],
    }


@app.get("/drugs")
def list_or_search_drugs(
    q: str = Query(default="", description="Optional search text (e.g., 'asp', 'parol', 'nurofen')"),
    limit: int = Query(default=20, ge=1, le=200, description="Max number of drugs to return"),
):
    """Returns real drug names from SIDER + OnSIDES (also recognizes TR brand/alias queries)."""
    drugs = search_drugs(query=q, limit=limit)
    return {
        "query": q,
        "count": len(drugs),
        "drugs": drugs,
    }


@app.get("/drugs/{drug_name}/side-effects")
def read_drug_side_effects(
    drug_name: str,
    limit: int | None = Query(default=None, ge=1, description="Optional max number of results"),
    include_fda: bool = Query(
        default=False,
        description="If true, attaches openFDA adverse-event counts concurrently (recommended with a small limit).",
    ),
):
    """Returns known side effects for a drug (handles TR brands, upper/lower case, and small typos)."""
    data = get_side_effects(drug_name)

    if not data["matched_drug"]:
        raise HTTPException(
            status_code=404,
            detail=f"Drug '{drug_name}' not found in SIDER/OnSIDES database.",
        )

    if limit is not None:
        data["side_effects"] = data["side_effects"][:limit]

    if include_fda:
        matched_drug = data["matched_drug"]
        _attach_openfda_counts(
            data["side_effects"],
            lambda item: (matched_drug, item["side_effect"]),
        )

    return data


@app.get("/drugs/{drug_name}/equivalents")
def read_drug_equivalents(drug_name: str):
    """
    Returns Turkish brand equivalents sharing the exact same active ingredient(s),
    plus related combination/single-ingredient brands sharing the primary ingredient.
    """
    data = get_drug_equivalents(drug_name)
    if not data["found"]:
        raise HTTPException(
            status_code=404,
            detail=f"Drug or brand '{drug_name}' not found in database.",
        )
    return data


@app.get("/side-effects/terms")
def read_side_effect_terms():
    """Returns all unique MedDRA side-effect terms for NLP / rapidfuzz matching (Student 2)."""
    terms = get_all_side_effect_terms()
    return {
        "count": len(terms),
        "terms": terms,
    }


@app.post("/check-side-effects")
def check_side_effects(payload: SideEffectCheckRequest):
    """
    Takes a list of medicines and symptoms, returns which symptoms are known
    side effects along with SIDER/OnSIDES frequency, source, and concurrent openFDA counts.
    """
    result = match_symptoms_for_medicines(payload.medicines, payload.symptoms)

    _attach_openfda_counts(
        result["matches"],
        lambda match: (match["medicine"], match["side_effect"]),
    )

    return {
        "medicines_checked": result["medicines_checked"],
        "matched_count": len(result["matches"]),
        "matches": result["matches"],
        "unmatched_symptoms": result["unmatched_symptoms"],
    }


@app.post("/analyze-note")
def analyze_diary_note(payload: AnalyzeNoteRequest):
    """
    End-to-end endpoint: extracts symptoms from a free-text diary note (Gemini),
    maps them to standardized MedDRA terms (RapidFuzz + aliases), and checks
    them against the user's medicines (SIDER 4.1 + OnSIDES v3.1.1 + concurrent openFDA).
    """
    try:
        extracted_symptoms = extract_symptoms(payload.note)
    except ExtractionError as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Symptom extraction failed: {exc}",
        ) from exc

    if not extracted_symptoms:
        return {
            "note": payload.note,
            "extracted_symptoms": [],
            "symptom_mappings": [],
            "medicines_checked": [],
            "matched_count": 0,
            "matches": [],
            "unmatched_symptoms": [],
        }

    meddra_terms = get_all_side_effect_terms()
    symptom_mappings = match_symptoms(extracted_symptoms, meddra_terms)

    standardized_terms = list(
        dict.fromkeys(
            item["term"] for item in symptom_mappings if item["term"] is not None
        )
    )
    unmapped_symptoms = [
        item["symptom"] for item in symptom_mappings if item["term"] is None
    ]

    if not standardized_terms:
        return {
            "note": payload.note,
            "extracted_symptoms": extracted_symptoms,
            "symptom_mappings": symptom_mappings,
            "medicines_checked": [],
            "matched_count": 0,
            "matches": [],
            "unmatched_symptoms": unmapped_symptoms,
        }

    result = match_symptoms_for_medicines(payload.medicines, standardized_terms)

    _attach_openfda_counts(
        result["matches"],
        lambda match: (match["medicine"], match["side_effect"]),
    )

    unmatched_all = list(
        dict.fromkeys(unmapped_symptoms + result["unmatched_symptoms"])
    )

    return {
        "note": payload.note,
        "extracted_symptoms": extracted_symptoms,
        "symptom_mappings": symptom_mappings,
        "medicines_checked": result["medicines_checked"],
        "matched_count": len(result["matches"]),
        "matches": result["matches"],
        "unmatched_symptoms": unmatched_all,
    }


@app.post("/pre-check-drug")
def pre_check_drug(payload: PreCheckDrugRequest):
    """
    Pre-intake safety check: resolves a candidate drug (generic or TR brand) and
    checks it against the user's allergies, chronic conditions, and current medicines
    using official openFDA drug labels plus clinical class safety rules.
    """
    candidate_clean = payload.candidate_drug.strip()
    if not candidate_clean:
        raise HTTPException(status_code=422, detail="candidate_drug must not be empty.")

    candidate_details = resolve_drug_details(candidate_clean)
    if not candidate_details["found"]:
        raise HTTPException(
            status_code=404,
            detail=f"Drug or brand '{payload.candidate_drug}' not found in database.",
        )

    resolved_current: list[dict] = []
    for med in payload.current_medicines:
        med_clean = med.strip()
        if not med_clean:
            continue
        med_info = resolve_drug_details(med_clean)
        if med_info["found"] and med_info["ingredients"]:
            for ing in med_info["ingredients"]:
                resolved_current.append({
                    "query": med_clean,
                    "resolved_ingredient": ing,
                })
        else:
            resolved_current.append({
                "query": med_clean,
                "resolved_ingredient": med_clean.lower(),
            })

    safety = check_drug_safety_before_taking(
        candidate_ingredients=candidate_details["ingredients"],
        current_medicines=resolved_current,
        allergies=payload.allergies,
        chronic_conditions=payload.chronic_conditions,
    )

    return {
        "candidate_drug": payload.candidate_drug,
        "matched_brand": candidate_details["matched_brand"],
        "resolved_ingredient": candidate_details["resolved_ingredient"],
        "ingredients": candidate_details["ingredients"],
        "is_combination": candidate_details["is_combination"],
        "typo_corrected": candidate_details["typo_corrected"],
        **safety,
    }
