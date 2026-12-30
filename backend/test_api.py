"""
Unit Tests for SideEffect Tracker API
Author: Onur Ak (231701041)
Run with: python -m pytest backend/test_api.py -v
"""

from unittest.mock import patch
from fastapi.testclient import TestClient

from backend.main import app
from llm.gemini_demo import ExtractionError

client = TestClient(app)


def test_root_endpoint():
    response = client.get("/")
    assert response.status_code == 200
    body = response.json()
    assert "message" in body
    assert body["docs_url"] == "/docs"
    assert "POST /analyze-note" in body["endpoints"]
    assert "POST /pre-check-drug" in body["endpoints"]
    assert "GET /drugs/{drug_name}/equivalents" in body["endpoints"]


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


def test_analyze_note_full_flow():
    payload = {
        "medicines": ["ibuprofen"],
        "note": "I felt dizzy after lunch and my skin was itchy.",
    }
    with (
        patch("backend.main.extract_symptoms", return_value=["dizziness", "itchy skin"]),
        patch("backend.main.get_adverse_event_count", return_value=9108),
    ):
        response = client.post("/analyze-note", json=payload)

    assert response.status_code == 200
    body = response.json()
    assert body["extracted_symptoms"] == ["dizziness", "itchy skin"]
    mapped_terms = {item["term"] for item in body["symptom_mappings"]}
    assert "Dizziness" in mapped_terms
    assert "Pruritus" in mapped_terms
    assert body["matched_count"] > 0
    assert body["matches"][0]["openfda_reports"] == 9108


def test_analyze_note_no_symptoms():
    payload = {
        "medicines": ["aspirin"],
        "note": "I took my tablet after breakfast and felt completely fine.",
    }
    with patch("backend.main.extract_symptoms", return_value=[]):
        response = client.post("/analyze-note", json=payload)

    assert response.status_code == 200
    body = response.json()
    assert body["extracted_symptoms"] == []
    assert body["matched_count"] == 0
    assert body["matches"] == []


def test_analyze_note_extraction_error():
    payload = {
        "medicines": ["aspirin"],
        "note": "I have a bad headache.",
    }
    with patch("backend.main.extract_symptoms", side_effect=ExtractionError("API timeout")):
        response = client.post("/analyze-note", json=payload)

    assert response.status_code == 502


def test_get_side_effects_tr_brand_resolution():
    res_nurofen = client.get("/drugs/Nurofen/side-effects?limit=3")
    assert res_nurofen.status_code == 200
    body_n = res_nurofen.json()
    assert body_n["matched_drug"].lower() == "ibuprofen"
    assert body_n["typo_corrected"] is False
    assert len(body_n["side_effects"]) == 3

    res_parol = client.get("/drugs/Parol/side-effects?limit=3")
    assert res_parol.status_code == 200
    assert res_parol.json()["matched_drug"].lower() == "acetaminophen"


def test_get_drug_equivalents_single_and_combination():
    res_single = client.get("/drugs/Nurofen/equivalents")
    assert res_single.status_code == 200
    body_s = res_single.json()
    assert body_s["primary_ingredient"].lower() == "ibuprofen"
    assert body_s["is_combination"] is False
    exact_brands = [item["brand"] for item in body_s["exact_equivalents"]]
    assert "Advil" in exact_brands
    assert "Nurofen" not in exact_brands

    res_combo = client.get("/drugs/İbucold C/equivalents")
    assert res_combo.status_code == 200
    body_c = res_combo.json()
    assert body_c["is_combination"] is True
    assert body_c["combination_warning"] is not None
    shared_brands = [item["brand"] for item in body_c["shared_ingredient_brands"]]
    assert "Nurofen" in shared_brands


def test_get_drug_equivalents_not_found():
    response = client.get("/drugs/definitelynotadrug999/equivalents")
    assert response.status_code == 404


def test_pre_check_drug_conditions_and_interaction():
    mock_label = {
        "found": True,
        "boxed_warning": "NSAIDs cause an increased risk of serious gastrointestinal bleeding and ulcer.",
        "contraindications": "Do not use in patients with asthma or history of stomach bleeding.",
        "warnings": "Use with caution in kidney disease.",
        "drug_interactions": "Concomitant use with warfarin or anticoagulants increases bleeding risk.",
    }
    payload = {
        "candidate_drug": "Nurofen",
        "current_medicines": ["Coumadin"],
        "allergies": [],
        "chronic_conditions": ["astım", "mide ülseri"],
    }
    with patch("backend.openfda_helper.get_drug_label_safety", return_value=mock_label):
        response = client.post("/pre-check-drug", json=payload)

    assert response.status_code == 200
    body = response.json()
    assert body["resolved_ingredient"].lower() == "ibuprofen"
    assert body["risk_level"] == "high"
    assert body["fda_label_checked"] is True
    assert len(body["condition_warnings"]) == 2
    assert len(body["interaction_warnings"]) >= 1


def test_pre_check_drug_allergy_and_duplicate_ingredient():
    empty_label = {
        "found": True,
        "boxed_warning": "",
        "contraindications": "",
        "warnings": "",
        "drug_interactions": "",
    }
    with patch("backend.openfda_helper.get_drug_label_safety", return_value=empty_label):
        res_allergy = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Augmentin",
                "current_medicines": [],
                "allergies": ["penisilin"],
                "chronic_conditions": [],
            },
        )
        res_dup = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "İbucold C",
                "current_medicines": ["Nurofen"],
                "allergies": [],
                "chronic_conditions": [],
            },
        )

    assert res_allergy.status_code == 200
    body_a = res_allergy.json()
    assert body_a["risk_level"] == "high"
    assert len(body_a["allergy_warnings"]) == 1

    assert res_dup.status_code == 200
    body_d = res_dup.json()
    assert body_d["risk_level"] == "high"
    assert any("Duplicate active ingredient" in w["message"] for w in body_d["interaction_warnings"])


def test_pre_check_drug_low_risk_and_not_found():
    clean_label = {
        "found": True,
        "boxed_warning": "",
        "contraindications": "",
        "warnings": "",
        "drug_interactions": "",
    }
    with patch("backend.openfda_helper.get_drug_label_safety", return_value=clean_label):
        res_ok = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Parol",
                "current_medicines": [],
                "allergies": [],
                "chronic_conditions": [],
            },
        )
    assert res_ok.status_code == 200
    assert res_ok.json()["risk_level"] == "low"
    assert res_ok.json()["total_warnings"] == 0

    res_404 = client.post("/pre-check-drug", json={"candidate_drug": "definitelynotadrug999"})
    assert res_404.status_code == 404
def test_pre_check_drug_nsaid_cross_reactivity_and_allergy_phrases():
    clean_label = {
        "found": True,
        "boxed_warning": "",
        "contraindications": "",
        "warnings": "",
        "drug_interactions": "",
    }
    with patch("backend.openfda_helper.get_drug_label_safety", return_value=clean_label):
        # 1. Aspirin allergy + Nurofen (both NSAID) -> high
        res_nsaid = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Nurofen",
                "current_medicines": [],
                "allergies": ["Aspirin"],
                "chronic_conditions": [],
            },
        )
        # 2. "penicillin allergy" phrase + Augmentin -> high
        res_pen = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Augmentin",
                "current_medicines": [],
                "allergies": ["penicillin allergy"],
                "chronic_conditions": [],
            },
        )
        # 3. Aspirin allergy + Parol (not NSAID) -> low (no false positive)
        res_safe = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Parol",
                "current_medicines": [],
                "allergies": ["Aspirin"],
                "chronic_conditions": [],
            },
        )

    assert res_nsaid.status_code == 200
    assert res_nsaid.json()["risk_level"] == "high"
    assert len(res_nsaid.json()["allergy_warnings"]) == 1

    assert res_pen.status_code == 200
    assert res_pen.json()["risk_level"] == "high"
    assert len(res_pen.json()["allergy_warnings"]) == 1

    assert res_safe.status_code == 200
    assert res_safe.json()["risk_level"] == "low"
def test_pre_check_drug_brand_allergy_and_turkish_painkiller():
    clean_label = {
        "found": True,
        "boxed_warning": "",
        "contraindications": "",
        "warnings": "",
        "drug_interactions": "",
    }
    with patch("backend.openfda_helper.get_drug_label_safety", return_value=clean_label):
        # 1. Parol allergy + Parol -> high
        res_parol = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Parol",
                "current_medicines": [],
                "allergies": ["Parol"],
                "chronic_conditions": [],
            },
        )
        # 2. Paracetamol allergy + Parol -> high
        res_para = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Parol",
                "current_medicines": [],
                "allergies": ["Paracetamol"],
                "chronic_conditions": [],
            },
        )
        # 3. Turkish "ağrı kesici" allergy + Nurofen -> high
        res_tr_nsaid = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Nurofen",
                "current_medicines": [],
                "allergies": ["ağrı kesici"],
                "chronic_conditions": [],
            },
        )
        # 4. Non-drug allergy (pollen) + Parol -> low (no false positive)
        res_pollen = client.post(
            "/pre-check-drug",
            json={
                "candidate_drug": "Parol",
                "current_medicines": [],
                "allergies": ["pollen"],
                "chronic_conditions": [],
            },
        )

    assert res_parol.status_code == 200
    assert res_parol.json()["risk_level"] == "high"
    assert len(res_parol.json()["allergy_warnings"]) == 1

    assert res_para.status_code == 200
    assert res_para.json()["risk_level"] == "high"
    assert len(res_para.json()["allergy_warnings"]) == 1

    assert res_tr_nsaid.status_code == 200
    assert res_tr_nsaid.json()["risk_level"] == "high"
    assert len(res_tr_nsaid.json()["allergy_warnings"]) == 1

    assert res_pollen.status_code == 200
    assert res_pollen.json()["risk_level"] == "low"
