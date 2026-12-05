# SideEffect Tracker

**SideEffect Tracker** is a mobile application designed to answer a simple but critical question for patients: *"Is this symptom caused by my medicine?"*

Users save the medicines they are taking and write short daily diary notes (e.g., *"I feel dizzy and my stomach hurts."*). The application extracts symptoms from free-text notes, matches them against standard side-effect terms, checks whether they are known side effects of the user's medicines, displays how common they are, and warns the user when they should see a doctor.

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

- **Backend:** Python (FastAPI, Uvicorn), SQLite
- **NLP / AI:** Google Gemini API, `rapidfuzz`
- **Mobile:** Flutter
- **Data Sources:** SIDER 4.1 Side-Effect Database, openFDA Adverse-Event Reports

---

## Project Structure

```text
SideEffect-Tracker/
├── backend/
│   ├── load_sider.py           # Parses SIDER 4.1 files and builds sider.db
│   ├── db_helper.py            # Case- & typo-tolerant SQLite lookup helpers
│   ├── main.py                 # FastAPI REST API endpoints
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

---

## Backend Setup & Running Locally

> **Note:** Raw SIDER 4.1 data files (`backend/data/`) and the generated SQLite database (`backend/sider.db`) are excluded from this repository via `.gitignore` due to file size. Follow the steps below to build the database locally.

### 1. Install Dependencies
```bash
python -m pip install -r backend/requirements.txt
```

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
python -m uvicorn backend.main:app --reload
```

### Available API Endpoints
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/drugs/{drug_name}/side-effects` | Returns known side effects and frequencies (case-insensitive & typo-tolerant, e.g., `asprin` → `aspirin`). Supports optional `?limit=N`. |
| `GET` | `/side-effects/terms` | Returns all unique standardized MedDRA side-effect terms for NLP / `rapidfuzz` matching. |
| `GET` | `/docs` | Interactive Swagger UI API documentation for live testing. |

---

## Weekly Demos

### Week 2 Demo (SQLite Database & Terminal Lookup)
![Week 2 Terminal Demo](docs/week2-demo.png)

### Week 3 Demo (FastAPI & Typo-Tolerant Lookup)
![Week 3 API Demo](docs/week3-api-demo.png)
