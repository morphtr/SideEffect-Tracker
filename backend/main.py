"""
SideEffect Tracker REST API (FastAPI)
Author: Onur Ak (231701041)
"""

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

try:
    from backend.db_helper import get_all_side_effect_terms, get_side_effects
except ImportError:
    from db_helper import get_all_side_effect_terms, get_side_effects

app = FastAPI(
    title="SideEffect Tracker API",
    description="REST API for looking up known drug side effects and frequencies from SIDER 4.1.",
    version="1.0.0",
)

# Allow mobile/web clients to connect without CORS errors
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def root():
    return {
        "message": "SideEffect Tracker API is running.",
        "docs_url": "/docs",
        "example": "/drugs/aspirin/side-effects",
    }


@app.get("/drugs/{drug_name}/side-effects")
def read_drug_side_effects(
    drug_name: str,
    limit: int | None = Query(default=None, ge=1, description="Optional max number of results"),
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

    return data


@app.get("/side-effects/terms")
def read_side_effect_terms():
    """Returns all unique MedDRA side-effect terms for NLP / rapidfuzz matching (Student 2)."""
    terms = get_all_side_effect_terms()
    return {
        "count": len(terms),
        "terms": terms,
    }