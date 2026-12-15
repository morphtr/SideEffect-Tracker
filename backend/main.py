"""
SideEffect Tracker REST API (FastAPI)
Author: Onur Ak (231701041)
"""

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
        get_side_effects,
        match_symptoms_for_medicines,
        search_drugs,
    )
    from backend.openfda_helper import get_adverse_event_count
except ImportError:
    from db_helper import (
        get_all_side_effect_terms,
        get_side_effects,
        match_symptoms_for_medicines,
        search_drugs,
    )
    from openfda_helper import get_adverse_event_count

from llm.gemini_demo import ExtractionError, extract_symptoms
from llm.sider_match import match_symptoms

app = FastAPI(
    title="SideEffect Tracker API",
    description=(
        "REST API for looking up known drug side effects from SIDER 4.1, "
        "extracting symptoms from daily diary notes with Gemini + RapidFuzz, "
        "and fetching real-world adverse-event counts from openFDA."
    ),
    version="1.2.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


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


@app.get("/")
def root():
    return {
        "message": "SideEffect Tracker API is running.",
        "docs_url": "/docs",
        "endpoints": [
            "GET /drugs",
            "GET /drugs/{drug_name}/side-effects",
            "GET /side-effects/terms",
            "POST /check-side-effects",
            "POST /analyze-note",
        ],
    }


@app.get("/drugs")
def list_or_search_drugs(
    q: str = Query(default="", description="Optional search text (e.g., 'asp')"),
    limit: int = Query(default=20, ge=1, le=200, description="Max number of drugs to return"),
):
    """Returns real drug names from SIDER (used by Student 3's Medicine List screen)."""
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
        description="If true, attaches openFDA adverse-event counts (recommended with a small limit).",
    ),
):
    """Returns known side effects for a drug (handles upper/lower case and small typos)."""
    data = get_side_effects(drug_name)

    if not data["matched_drug"]:
        raise HTTPException(
            status_code=404,
            detail=f"Drug '{drug_name}' not found in SIDER database.",
        )

    if limit is not None:
        data["side_effects"] = data["side_effects"][:limit]

    if include_fda:
        for item in data["side_effects"]:
            item["openfda_reports"] = get_adverse_event_count(
                data["matched_drug"],
                item["side_effect"],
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
    side effects along with SIDER frequency and openFDA adverse-event counts.
    """
    result = match_symptoms_for_medicines(payload.medicines, payload.symptoms)

    for match in result["matches"]:
        match["openfda_reports"] = get_adverse_event_count(
            match["medicine"],
            match["side_effect"],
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
    them against the user's medicines (SIDER 4.1 + openFDA).
    """
    try:
        extracted_symptoms = extract_symptoms(payload.note)
    except ExtractionError as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Symptom extraction failed: {exc}",
        ) from exc

    # Skip DB and openFDA calls when no symptoms are detected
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

    for match in result["matches"]:
        match["openfda_reports"] = get_adverse_event_count(
            match["medicine"],
            match["side_effect"],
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