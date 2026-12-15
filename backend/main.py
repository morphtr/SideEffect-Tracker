"""
Unit Tests for SideEffect Tracker API
Author: Onur Ak (231701041)
Run with: python -m pytest backend/test_api.py -v
"""

from unittest.mock import patch
from fastapi.testclient import TestClient

from backend.main import app

client = TestClient(app)


def test_root_endpoint():
    response = client.get("/")
    assert response.status_code == 200
    body = response.json()
    assert "message" in body
    assert body["docs_url"] == "/docs"


def test_search_drugs():
    response = client.get("/drugs?q=asp&limit=10")
    assert response.status_code == 200
    body = response.json()
    assert body["count"] > 0
    assert any("aspirin" in drug.lower() for drug in body["drugs"])


def test_get_side_effects_exact():
    response = client.get("/drugs/aspirin/side-effects?limit=5")
    assert response.status_code == 200
    body = response.json()
    assert body["matched_drug"].lower() == "aspirin"
    assert body["typo_corrected"] is False
    assert len(body["side_effects"]) == 5


def test_get_side_effects_case_and_typo():
    response = client.get("/drugs/ASPRIN/side-effects?limit=3")
    assert response.status_code == 200
    body = response.json()
    assert body["matched_drug"].lower() == "aspirin"
    assert body["typo_corrected"] is True
    assert len(body["side_effects"]) == 3


def test_get_side_effects_not_found():
    response = client.get("/drugs/definitelynotadrug999/side-effects")
    assert response.status_code == 404


def test_get_side_effects_with_openfda():
    with patch("backend.main.get_adverse_event_count", return_value=12450):
        response = client.get("/drugs/ibuprofen/side-effects?limit=2&include_fda=true")
    assert response.status_code == 200
    body = response.json()
    assert len(body["side_effects"]) == 2
    assert body["side_effects"][0]["openfda_reports"] == 12450


def test_get_side_effect_terms():
    response = client.get("/side-effects/terms")
    assert response.status_code == 200
    body = response.json()
    assert body["count"] > 1000
    assert isinstance(body["terms"], list)


def test_check_side_effects_matches_and_unmatched():
    payload = {
        "medicines": ["aspirin", "ibuprofn"],
        "symptoms": ["Nausea", "Dizziness", "NotARealSymptomXYZ"],
    }
    with patch("backend.main.get_adverse_event_count", return_value=8300):
        response = client.post("/check-side-effects", json=payload)

    assert response.status_code == 200
    body = response.json()
    assert body["matched_count"] > 0
    assert "NotARealSymptomXYZ" in body["unmatched_symptoms"]

    first_match = body["matches"][0]
    assert "medicine" in first_match
    assert "side_effect" in first_match
    assert "frequency" in first_match
    assert first_match["openfda_reports"] == 8300


def test_check_side_effects_validation_error():
    response = client.post("/check-side-effects", json={"medicines": [], "symptoms": []})
    assert response.status_code == 422
