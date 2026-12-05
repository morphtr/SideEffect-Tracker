# SideEffect Tracker — Student 2

**Recep Eren Özeren (`231701091`)** · Symptom Detection (LLM / NLP)

## Weekly Deliverables

| Week | Task | Demo evidence |
|---|---|---|
| 1 | Send one sentence from Python to Gemini and print the response. | [Gemini connection demo](#week-1-demo) |
| 2 | Extract symptoms as a JSON list from ten synthetic diary notes. | [JSON extraction demo](#week-2-demo) |
| 3 | Match extracted symptoms to the backend team's SIDER terminology with RapidFuzz. | [RapidFuzz matching demo](#week-3-demo). |

## Tech Stack

Python 3.13, Google Gen AI SDK and Gemini Interactions API (`gemini-3.5-flash-lite`).

## Run the Demos

From the repository root, with `GEMINI_API_KEY` set in the current shell:

```powershell
uv run --no-project --python 3.13 --with google-genai python llm/gemini_demo.py 1
uv run --no-project --python 3.13 --with google-genai python llm/gemini_demo.py 2
```

## Week 1 Demo

![Week 1 recorded Gemini output](demo/week-1.png)

## Week 2 Demo

![Week 2 recorded JSON extraction output](demo/week-2.png)

The images render the recorded terminal outputs as readable transcripts.

## Week 3 Demo

Fetch Student 1's published JSON export without checking out that branch. From the repository root in PowerShell:

```powershell
git fetch origin refs/heads/student1/backend-weeks-1-3
if ($LASTEXITCODE -ne 0) { throw 'Could not fetch the Student 1 branch.' }

$terms = Join-Path $env:TEMP 'sideeffect-tracker-terms.json'
$termJson = git -c i18n.logOutputEncoding=UTF-8 show FETCH_HEAD:backend/side_effect_terms.json
if ($LASTEXITCODE -ne 0) { throw 'Could not read the SIDER term export.' }
$termJson | Set-Content -Encoding utf8 -LiteralPath $terms
uv run --no-project --python 3.13 --with rapidfuzz python llm/sider_match.py $terms --symptoms dizziness dizzines 'itchy skin' rash 'xyzq'
uv run --no-project --python 3.13 --with rapidfuzz --with google-genai python llm/sider_match.py $terms --note 'I feel dizzy today.'
```

The first command that runs Python uses extracted symptoms directly and needs no API key. The second runs the full Gemini-to-SIDER flow using the key already in the shell.

![Week 3 recorded live and local matching outputs](demo/week-3.png)

| Input | Observed term | Observed method |
|---|---|---|
| `dizziness` | `Dizziness` | Exact |
| `dizzines` | `Dizziness` | RapidFuzz |
| `itchy skin` | `Pruritus` | Explicit alias |
| `rash` | `Rash` | Exact |
| `xyzq` | No match | Unmatched |

Exact matches take precedence over aliases. RapidFuzz compares the remaining inputs using a minimum score of 88 and leaves ties unmatched. That cutoff is a demo setting.


## Observed Results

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
