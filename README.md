# SideEffect Tracker

is a mobile application designed to answer a simple but critical question for patients: *"Is this symptom caused by my medicine?"*

Users save the medicines they are taking and write short daily diary notes (e.g., *"I feel dizzy and my stomach hurts."*). The application extracts symptoms from free-text notes, matches them against standard side-effect terms, checks whether they are known side effects of the user's medicines, displays how common they are, and warns the user when they should see a doctor.

---

## Team & Roles

| Role | Team Member | Main Responsibilities |
| :--- | :--- | :--- |
| **Student 1: Backend Developer (Group Leader)** | Onur Ak (`231701041`) | SIDER dataset processing, SQLite database design, openFDA API integration, REST API (Flask/FastAPI), unit tests |
| **Student 2: Symptom Detection (LLM / NLP)** | Recep Eren Özeren (`231701091`) | Symptom extraction from diary notes (dictionary baseline & Google Gemini API), `rapidfuzz` term matching, precision/recall evaluation |
| **Student 3: Mobile Developer & Tester** | `` (``) | Flutter app (Medicine List, Daily Diary, Side-Effect Report), alert rules (*common vs. rare*, *"see a doctor"*), usability testing |

---

## Tech Stack & Data Sources

* **Backend:** Python (Flask / FastAPI), SQLite
* **NLP / AI:** Google Gemini API,
* **Mobile:** Flutter
* **Data Sources:** SIDER Side-Effect Database, openFDA Adverse-Event Reports

---

## Project Structure (Planned)

```text
SideEffect-Tracker/
├── backend/       # SQLite database scripts, SIDER loader, REST API
├── llm/           # Symptom detection module, prompts, evaluation test set
├── mobile/        # Flutter application source code
├── docs/          # SIDER notes and reports
└── README.md
```

## Student 2 Deliverables

[Weekly tasks, demo screenshots and observed results](llm/README.md).
