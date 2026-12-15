# SideEffect Tracker

**SideEffect Tracker** is a mobile application designed to answer a simple but critical question for patients: *"Is this symptom caused by my medicine?"*

Users save the medicines they are taking and write short daily diary notes (e.g., *"I felt dizzy after lunch and my skin was itchy."*). The application extracts symptoms from free-text notes using Google Gemini, maps them to standardized MedDRA terms with RapidFuzz, checks whether they are known side effects of the user's medicines (using SIDER 4.1 frequencies and real-time openFDA adverse-event counts), and warns the user when they should see a doctor.

---

## App Flow

![App Flow](docs/app-flow.png)

---

## Team & Roles

| Role | Team Member | Module Documentation | Main Responsibilities |
| :--- | :--- | :--- | :--- |
| **Student 1: Backend Developer (Group Leader)** | Onur Ak (`231701041`) | This `README.md` & [`docs/sider-notes.md`](docs/sider-notes.md) | SIDER 4.1 dataset processing, SQLite database design, openFDA API integration, FastAPI REST API, end-to-end LLM integration, unit tests |
| **Student 2: Symptom Detection (LLM / NLP)** | Recep Eren Özeren (`231701091`) | [`llm/README.md`](llm/README.md) | Symptom extraction from diary notes (Google Gemini API), `rapidfuzz` + alias MedDRA matching, 50-note precision/recall evaluation |
| **Student 3: Mobile Developer & Tester** | Mustafa Koçum (`221701258`) | [`mobile/README.md`](mobile/README.md) | Flutter app (Medicine List, Daily Diary, Side-Effect Report), alert rules (*common vs. rare*, *"see a doctor"*), widget & unit tests |

---

## Tech Stack & Data Sources

- **Backend:** Python (FastAPI, Uvicorn, Requests, Pytest, python-dotenv), SQLite
- **NLP / AI:** Google Gemini API (`google-genai`, `gemini-3.5-flash-lite`), `rapidfuzz`
- **Mobile:** Flutter (`http`, `shared_preferences`)
- **Data Sources:** SIDER 4.1 Side-Effect Database, openFDA Adverse-Event Reports

---

## Project Structure

```text
SideEffect-Tracker/
├── backend/
│   ├── load_sider.py           # Parses SIDER 4.1 files and builds sider.db
│   ├── db_helper.py            # SQLite queries, drug search, typo-tolerant lookup & symptom matching
│   ├── openfda_helper.py       # Fetches real-time openFDA adverse-event report counts
│   ├── main.py                 # FastAPI REST API endpoints (including POST /analyze-note)
│   ├── test_api.py             # Pytest unit tests (12/12 passing)
│   ├── side_effect_terms.json  # Standardized MedDRA PT terms for NLP matching
│   └── requirements.txt        # Python dependencies
├── llm/                        # Student 2: Gemini extraction, RapidFuzz SIDER matcher, 50-note evaluator & README
├── mobile/                     # Student 3: Flutter app, alert rules, widget/unit tests (17 passing) & README
├── docs/                       # App flow diagram, SIDER notes, backend demo screenshots
├── .gitignore
└── README.md
