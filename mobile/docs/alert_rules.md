# Alert rules (Week 4)

The report screen gives every symptom in a diary note one alert.
The rules are checked **from top to bottom**; the first rule that fits is used.
Code: `mobile/lib/logic/alert_rules.dart` · Tests: `mobile/test/alert_rules_test.dart`

| # | When | Level | What the app tells the user | Colour |
|---|---|---|---|---|
| 1 | **Red-flag symptom**: chest pain, difficulty breathing, severe allergic reaction (in the standard term *or* in the user's own words) | See a doctor now | "… is a warning sign. Get medical help today; if it is severe, call 112." | Red |
| 2 | Known side effect of at least one medicine, and **rare** (< 1 in 100) for at least one of them | Rare side effect | "Known but rare side effect of X. Tell your doctor or pharmacist." | Orange |
| 3 | Known side effect, but SIDER gives **no frequency** | Known side effect | "Known side effect of X (how often is not reported). Tell your doctor if it continues." | Yellow |
| 4 | Known side effect, **common** (≥ 1 in 100) | Common side effect | "Usually not dangerous; tell your doctor if it gets worse or does not go away." | Green |
| 5 | **Not** a known side effect of any of the user's medicines | Not a known side effect | "It may have another cause. See a doctor if it does not go away." | Grey |

## Red-flag words

| Group | Words we look for (lower case) |
|---|---|
| Chest pain | chest pain, chest discomfort, chest tightness, angina |
| Difficulty breathing | difficulty breathing, shortness of breath, short of breath, can't / cannot breathe, breathless, dyspnoea, dyspnea, respiratory distress, bronchospasm |
| Severe allergic reaction | severe allergic, anaphyla(xis / ctic), angioedema, face swelling, swollen face, face oedema, swollen tongue, lip swelling, swollen lips, throat swelling, throat tightness |

## Common vs. rare

SIDER gives frequencies as fractions (`0.01` = 1 %). We use the usual medical scale (CIOMS):
very common ≥ 10 %, common 1–10 %, uncommon 0.1–1 %, rare 0.01–0.1 %, very rare < 0.01 %.
The app only needs two groups, so the line is **1 %**:

1. If there is a number, use the lower bound (`freq_lower`, or `freq_upper` if it is missing): ≥ 0.01 → *common*, otherwise *rare*.
2. If there is no number, use the word: *very common, common, frequent* → common; *uncommon, infrequent, rare, very rare, postmarketing* → rare.
3. Otherwise → frequency unknown (rule 3).

Examples from the real SIDER data: `common` = 0.01–1.0 → common; `infrequent` = 0.001–0.01 → rare; `2%` = 0.02 → common; `postmarketing` = 0–0.001 → rare.

## Why these choices

- **Red flags are checked first:** chest pain is a *common* side effect of some drugs, but it can still be a heart attack. Safety comes before statistics.
- **If two medicines disagree, the more worrying one wins** (rare > unknown > common): it is safer to tell the user to ask the doctor.
- **"Not a known side effect" is not "nothing to worry about":** the message still says to see a doctor if it does not go away.
- The app is an educational prototype, not medical advice (a disclaimer screen comes in Week 7).
