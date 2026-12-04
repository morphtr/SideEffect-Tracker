# Student 2 · Gemini symptom extraction

With `GEMINI_API_KEY` set in the current shell, run:

```powershell
uv run --no-project --python 3.13 --with google-genai python gemini_demo.py 1
uv run --no-project --python 3.13 --with google-genai python gemini_demo.py 2
```

## Observed results

Model: `gemini-3.5-flash-lite` via the Gemini Interactions API. Week 1 returned `Dizzy`.

| Diary note | Expected JSON | Observed Gemini JSON |
|---|---|---|
| I feel dizzy today. | `["dizziness"]` | `["dizziness"]` |
| I had a headache and felt nauseous. | `["headache", "nausea"]` | `["headache", "nausea"]` |
| No headache today, but I felt dizzy. | `["dizziness"]` | `["dizziness"]` |
| I took my usual tablet after breakfast. | `[]` | `[]` |
| My sister had a headache. I felt fine. | `[]` | `[]` |
| The leaflet mentions nausea. I have no symptoms. | `[]` | `[]` |
| My skin was itchy and I noticed a rash. | `["itching", "rash"]` | `["itchy skin", "rash"]` |
| I felt nausous after lunch. | `["nausea"]` | `["nausea"]` |
| I felt dizzy and then dizzy again when I stood up. | `["dizziness"]` | `["dizziness"]` |
| I felt unusually tired and my mouth was dry. | `["fatigue", "dry mouth"]` | `["fatigue", "dry mouth"]` |

All ten synthetic notes returned JSON arrays. Nine matched the expected terms regardless of order. The seventh returned a different wording for itching.
