# SideEffect Tracker

**SideEffect Tracker** is a mobile application designed to answer a simple but critical question for patients: *"Is this symptom caused by my medicine?"*

Users save the medicines they are taking and write short daily diary notes (e.g., *"I feel dizzy and my stomach hurts."*). The application extracts symptoms from free-text notes, matches them against standard side-effect terms, checks whether they are known side effects of the user's medicines, displays how common they are (using SIDER 4.1 frequencies and openFDA adverse-event counts), and warns the user when they should see a doctor.

---

## App Flow

![App Flow](docs/app-flow.png)

---

## Team & Roles

| Role | Team Member | Main Responsibilities |
| :--- | :--- | :--- |
| **Student 1: Backend Developer (Group Leader)** | Onur Ak (`231701041`) | SIDER dataset processing, SQLite database design, openFDA API integration, REST API (FastAPI), unit tests |
| **Student 2: Symptom Detection (LLM / NLP)** | Recep Eren Özeren (`231701091`) | Symptom extraction from diary notes (dictionary baseline & Google Gemini API), `rapidfuzz` term matching, precision/recall evaluation |
| **Student 3: Mobile Developer & Tester** | Mustafa Koçum (`221701258`) | Flutter app (Medicine List, Daily Diary, Side-Effect Report), alert rules (*common vs. rare*, *"see a doctor"*), usability testing |

---

## Tech Stack & Data Sources

- **Backend:** Python (FastAPI, Uvicorn, Requests, Pytest), SQLite
- **NLP / AI:** Google Gemini API, `rapidfuzz`
- **Mobile:** Flutter
- **Data Sources:** SIDER 4.1 Side-Effect Database, openFDA Adverse-Event Reports

---

## Project Structure

```text
SideEffect-Tracker/
├── backend/
│   ├── load_sider.py           # Parses SIDER 4.1 files and builds sider.db
│   ├── db_helper.py            # SQLite queries, drug search, typo-tolerant lookup & symptom matching
│   ├── openfda_helper.py       # Fetches openFDA adverse-event report counts
│   ├── main.py                 # FastAPI REST API endpoints
│   ├── test_api.py             # Pytest unit tests for all API endpoints
│   ├── side_effect_terms.json  # Standardized MedDRA PT terms for NLP matching
│   └── requirements.txt        # Python dependencies
├── llm/                        # Symptom detection module, prompts, evaluation test set
├── mobile/                     # Flutter application source code
├── docs/                       # App flow diagram, SIDER notes, demo screenshots
├── .gitignore
└── README.md
```

---

## Backend Progress

- [x] **Week 1:** Repository setup, app flow diagram (`docs/app-flow.png`), SIDER 4.1 dataset analysis (`docs/sider-notes.md`)
- [x] **Week 2:** SQLite schema & SIDER 4.1 loader (`load_sider.py`), CLI lookup tool (`db_helper.py`)
- [x] **Week 3:** FastAPI REST API (`main.py`) with case-insensitive & typo-tolerant search, standardized MedDRA term export for NLP (`side_effect_terms.json`)
- [x] **Week 4:** openFDA adverse-event integration (`openfda_helper.py`), `POST /check-side-effects` endpoint, shared JSON format with NLP & Mobile
- [x] **Week 5 (Mid-Point Demo):** Unit test suite (`test_api.py`, 9/9 passing), real drug search endpoint (`GET /drugs`) for Flutter integration, complete API endpoint documentation with examples

---

## Backend Setup & Running Locally

> **Note:** Raw SIDER 4.1 data files (`backend/data/`) and the generated SQLite database (`backend/sider.db`) are excluded from this repository via `.gitignore` due to file size. Follow the steps below to build the database locally.

### 1. Install Dependencies
```bash
python -m pip install -r backend/requirements.txt
```
*(On Windows, you can replace `python` with `py` if needed.)*

### 2. Add SIDER 4.1 Dataset Files
Place the following three SIDER 4.1 files inside `backend/data/`:
- `drug_names.tsv`
- `meddra_all_se.tsv.gz`
- `meddra_freq.tsv.gz`

### 3. Build the SQLite Database
Run the loader script to parse the SIDER files (MedDRA `PT` terms only, excluding placebo frequency records) and generate `backend/sider.db`:
```bash
python backend/load_sider.py
```

*(Optional)* Test the terminal lookup tool:
```bash
python backend/db_helper.py
```

### 4. Start the FastAPI Server
```bash
python -m uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
```
*(When connecting from the Android Emulator in Flutter, use `http://10.0.2.2:8000` as the base URL.)*

### 5. Run Unit Tests
```bash
python -m pytest backend/test_api.py -v
```

---

## Available API Endpoints & Examples

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/` | Health check and list of available endpoints. |
| `GET` | `/drugs` | Searches or lists real drug names from SIDER (used by the Flutter Medicine List screen). |
| `GET` | `/drugs/{drug_name}/side-effects` | Returns known side effects and frequencies (case-insensitive & typo-tolerant, e.g., `asprin` → `aspirin`). Supports optional `?limit=N` and `?include_fda=true`. |
| `GET` | `/side-effects/terms` | Returns all unique standardized MedDRA side-effect terms for NLP / `rapidfuzz` matching. |
| `POST` | `/check-side-effects` | Takes a list of medicines and symptoms and returns known side effects with SIDER frequency and openFDA adverse-event counts. |
| `GET` | `/docs` | Interactive Swagger UI API documentation for live testing. |

### 1. `GET /`
**Request:**
```http
GET /
```
**Example Response:**
```json
{
  "message": "SideEffect Tracker API is running.",
  "docs_url": "/docs",
  "endpoints": [
    "GET /drugs",
    "GET /drugs/{drug_name}/side-effects",
    "GET /side-effects/terms",
    "POST /check-side-effects"
  ]
}
```

### 2. `GET /drugs`
**Request:**
```http
GET /drugs?q=asp&limit=5
```
**Example Response:**
```json
{
  "query": "asp",
  "count": 2,
  "drugs": ["asparaginase", "aspirin"]
}
```

### 3. `GET /drugs/{drug_name}/side-effects`
**Request:**
```http
GET /drugs/ibuprofn/side-effects?limit=2&include_fda=true
```
**Example Response:**
```json
{
  "query": "ibuprofn",
  "matched_drug": "ibuprofen",
  "typo_corrected": true,
  "count": 325,
  "side_effects": [
    {
      "side_effect": "Nausea",
      "frequency": "57.5%",
      "freq_lower": 0.574627,
      "freq_upper": 0.574627,
      "openfda_reports": 14744
    }
  ]
}
```

### 4. `GET /side-effects/terms`
**Request:**
```http
GET /side-effects/terms
```
**Example Response:**
```json
{
  "count": 5868,
  "terms": ["Abdominal discomfort", "Abdominal pain", "..."]
}
```

### 5. `POST /check-side-effects`
**Request Body:**
```json
{
  "medicines": ["ibuprofen"],
  "symptoms": ["Nausea", "Dizziness"]
}
```
**Example Response:**
```json
{
  "medicines_checked": [
    {
      "query": "ibuprofen",
      "matched_drug": "ibuprofen",
      "found": true,
      "typo_corrected": false
    }
  ],
  "matched_count": 2,
  "matches": [
    {
      "medicine": "ibuprofen",
      "input_symptom": "Nausea",
      "side_effect": "Nausea",
      "frequency": "57.5%",
      "freq_lower": 0.574627,
      "freq_upper": 0.574627,
      "openfda_reports": 14744
    },
    {
      "medicine": "ibuprofen",
      "input_symptom": "Dizziness",
      "side_effect": "Dizziness",
      "frequency": "14%",
      "freq_lower": 0.14,
      "freq_upper": 0.14,
      "openfda_reports": 9108
    }
  ],
  "unmatched_symptoms": []
}
```

---

## Weekly Demos

### Week 2 Demo (SQLite Database & Terminal Lookup)
![Week 2 Terminal Demo](docs/week2-demo.png)

### Week 3 Demo (FastAPI & Typo-Tolerant Lookup)
![Week 3 API Demo](docs/week3-api-demo.png)

### Week 4 Demo (`POST /check-side-effects` + openFDA Counts)
![Week 4 Check Endpoint Demo](docs/week4-check-demo.png)

### Week 5 Demo (Pytest Unit Tests — 9/9 Passing)
![Week 5 Unit Tests](docs/week5-tests.png)
