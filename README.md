# SideEffect Tracker

**A Multi-Source Drug Side-Effect Lookup, Pre-Intake Safety Check, and AI-Assisted Symptom Monitoring System**

> *Girne American University — Department of Computer Engineering (CEN 400 Graduation Project, Fall 2026–2027)*

SideEffect Tracker helps patients understand whether daily symptoms match known side effects of their active medications and allows them to run a pre-intake safety check before taking a new medicine. The system combines structured pharmacovigilance databases (**SIDER 4.1** + **OnSIDES v3.1.1**), live **openFDA** adverse-event and drug-label APIs, **Google Gemini + RapidFuzz** symptom extraction, and a cross-platform **Flutter** mobile/web client.

---

## Team Members

| Role | Name | Student ID | Primary Responsibilities |
| :--- | :--- | :--- | :--- |
| **Backend Developer (Group Leader)** | Onur Ak | 231701041 | SIDER 4.1 & OnSIDES v3.1.1 ETL pipelines, SQLite schema, `db_helper.py`, `tr_equivalents.json`, concurrent openFDA integration, FastAPI REST API (8 endpoints), Pytest suite |
| **Symptom Detection (LLM / NLP)** | Recep Eren Özeren | 231701091 | Google Gemini structured JSON extraction (`gemini-3.5-flash-lite`), RapidFuzz + MedDRA alias matching (`sider_match.py`), 50-note evaluation benchmark |
| **Mobile Developer & Tester** | Mustafa Koçum | 221701258 | Flutter mobile/web application (v10), 4-tier CIOMS safety alert engine, "What to watch for", "Ask before you take" & equivalents UI, 57 Flutter tests, portable demo package |

---

## Key Features

* **Multi-Source Pharmacovigilance Database (`backend/sider.db`):** Merges SIDER 4.1 clinical frequencies with OnSIDES v3.1.1 modern regulatory label extractions — **1,837 unique drugs**, **167,179 drug–side effect records** with source provenance (`SIDER`, `OnSIDES`, `SIDER+OnSIDES`), and **6,029 deduplicated MedDRA terms** in a compact 16.62 MB SQLite file.
* **Pre-Intake Drug Safety Check (`POST /pre-check-drug`):** Cross-checks a candidate medicine against saved medications, allergies, and bilingual (TR/EN) chronic conditions using official **openFDA Drug Labels** (`/drug/label.json`), drug-class cross-reactivity (e.g., NSAIDs, Penicillins), duplicate active-ingredient detection, and offline clinical safety rules.
* **Turkish Brand Recognition & Equivalents (`GET /drugs/{drug_name}/equivalents`):** Maps 76 common Turkish brand names and 20 ingredient aliases (`backend/tr_equivalents.json`, e.g., *Nurofen → ibuprofen*, *Parol / paracetamol → acetaminophen*) and separates exact substitutes from combination products with explicit safety warnings.
* **Concurrent openFDA Adverse-Event Counts:** Uses `ThreadPoolExecutor` (up to 8 workers) with thread-local `requests.Session` connection pooling, pair deduplication, and in-memory LRU caching — reducing live 4-medicine report latency from **\~13 s down to 1.81 s**.
* **AI-Assisted Diary Analysis (`POST /analyze-note`):** Extracts personal symptoms from free-text diary notes with Google Gemini (filtering out negated and third-party mentions) and normalizes lay language to MedDRA Preferred Terms via explicit aliases and RapidFuzz.
* **Cross-Platform Flutter Client (`mobile/`, v10):**
  * **My Medicines:** Real-time drug verification, Turkish drug names, "Did you mean?" typo confirmation, daily intake tracking, and "What to watch for" guidance.
  * **Daily Diary:** Free-text notes, voice dictation, quick symptom & red-flag chips, 1–10 severity ratings, and offline keyword fallback.
  * **Side-Effect Report:** Four-tier safety alert engine (*Serious Warning + Call 112*, *Rare*, *Common*, *Unknown*) following CIOMS frequency thresholds, plus printable PDF doctor reports.
  * **My Profile & Demo Mode:** Local per-user storage with salted SHA-256 authentication, allergy/condition tracking, and sample Demo Mode.

---

## Repository Structure

```text
SideEffect-Tracker/
├── backend/
│   ├── main.py                    # FastAPI REST API (8 endpoints)
│   ├── db_helper.py               # SQLite queries, typo tolerance, TR brand & equivalent resolution
│   ├── openfda_helper.py          # Concurrent openFDA event & drug-label safety helper
│   ├── load_sider.py              # SIDER 4.1 ETL script
│   ├── load_onsides.py            # OnSIDES v3.1.1 merge script
│   ├── tr_equivalents.json        # Turkish brand & ingredient alias catalog
│   ├── side_effect_terms.json     # 6,029 deduplicated MedDRA terms
│   ├── sider.db                   # Pre-built merged SQLite database (16.62 MB)
│   ├── test_api.py                # 20 automated Pytest API tests
│   └── requirements.txt           # Python dependencies
├── llm/
│   ├── gemini_demo.py             # Google Gemini symptom extraction
│   ├── sider_match.py             # MedDRA alias + RapidFuzz normalization
│   ├── evaluate.py                # 50-note benchmark evaluation script
│   ├── notes.csv                  # 50 synthetic diary notes
│   └── demo/                      # Benchmark results and screenshots
├── mobile/                        # Flutter application (Android / Web) + 57 automated tests
└── docs/                          # Architecture diagrams, SIDER notes, weekly screenshots
```

---

## REST API Endpoints

Interactive Swagger documentation is available at `http://127.0.0.1:8000/docs` when the backend is running.

| Method & Endpoint | Description |
| :--- | :--- |
| `GET /` | Health check and endpoint manifest |
| `GET /drugs?q=&limit=20` | Prefix-prioritized drug autocomplete (supports TR brands & aliases) |
| `GET /drugs/{drug_name}/side-effects` | Typo-tolerant & TR brand-aware side-effect lookup (`limit`, `include_fda`) |
| `GET /drugs/{drug_name}/equivalents` | Turkish brand equivalents separated into exact substitutes and combination products |
| `GET /side-effects/terms` | Exports all 6,029 deduplicated MedDRA terms |
| `POST /check-side-effects` | Multi-drug symptom check with frequencies, source provenance, and parallel openFDA counts |
| `POST /analyze-note` | End-to-end diary note analysis (Gemini → RapidFuzz → SIDER/OnSIDES → openFDA) |
| `POST /pre-check-drug` | Pre-intake safety check against allergies, chronic conditions, and current medicines |

---

## Quick Start

### 1. Backend API (FastAPI)

```bash
pip install -r backend/requirements.txt
uvicorn backend.main:app --reload
```

*(Optional)* To enable live Gemini extraction on `POST /analyze-note`, create a `.env` file in the repository root:

```env
GEMINI_API_KEY=your_api_key_here
```

### 2. Run Backend Tests

```bash
python -m pytest backend/test_api.py -v
```

### 3. Run Mobile / Web Client (Flutter)

```bash
cd mobile
flutter pub get
flutter test
flutter run -d chrome
```

---

## Verification Summary

* **Backend API:** `20/20` Pytest unit tests passing (`backend/test_api.py`).
* **Mobile Client:** `57/57` Flutter unit and widget tests passing (`flutter test`, zero `flutter analyze` issues).
* **LLM Benchmark:** `50/50` valid JSON responses, `100%` specificity on negated and third-party control notes, `74.5%` strict precision, and `76.0%` strict recall prior to downstream MedDRA aliasing.

---

## Medical Disclaimer

SideEffect Tracker is an **educational computer engineering prototype** and is **not** a medical device or a substitute for professional medical advice, diagnosis, or treatment. Never stop or change a prescribed medication without consulting a qualified doctor or pharmacist. In case of severe symptoms (such as chest pain, difficulty breathing, or swelling of the face/lips), seek emergency medical attention immediately.