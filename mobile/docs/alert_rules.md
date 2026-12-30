# Alert rules (Week 4, updated in Week 6)

The report screen sorts every symptom of a diary entry into one of four categories.
**How common** a side effect is (SIDER 4.1 frequency) and **how serious** it is (fixed safety
list) are judged **separately**: a common side effect can still be serious.
Code: `mobile/lib/logic/alert_rules.dart` · Tests: `mobile/test/alert_rules_test.dart`

| Category | When | Next step shown to the user | Colour |
|---|---|---|---|
| **Serious Warning** | The symptom is on the safety list below (standard term *or* the user's own words). Checked first; the card still shows how common it is. A big red **Seek Medical Attention** banner is shown, and serious cards come first. | "Seek medical attention today. If it is severe or sudden, call 112." | Red |
| **Rare Side Effect** | Known side effect of at least one medicine, **rare** (< 1 in 100) for at least one of them | "Tell your doctor or pharmacist about this symptom." | Amber |
| **Common Side Effect** | Known side effect, **common** (≥ 1 in 100) | "Keep recording it. If it gets worse or does not go away, talk to your doctor or pharmacist." | Green |
| **Unknown** | Not enough information: not listed for any of the user's medicines, or listed without a frequency | "Not enough information. Keep recording it and mention it to your doctor or pharmacist." | Grey |

Every card shows: symptom name, possibly related medicine, how common, the severity the user
reported (1–10) and the next step. If the user rated a non-serious symptom 8/10 or more, the next
step adds "contact your doctor or pharmacist soon" (severity changes the advice, not the category).
The app never gives a diagnosis and never tells the user to stop or change a medicine.

**Traffic light.** Green = common, amber = rare, red = serious, grey = unknown.

**Serious warning on screen.** A big red *Seek Medical Attention* banner at the top of the report,
plus a red strip that stays visible while the user scrolls. Both have a **Call 112** button that
opens the phone's dialer.

**Combined check (each medicine separately).** Every card lists the user's medicines one by one:
"Aspirin: Common (2%)", "Ibuprofen: Not listed". If the symptom is listed for two or more of the
medicines, the card says so ("Listed for 2 of your medicines: tell your doctor").

**History.** Under the cards: how often each symptom was recorded and how many days after the
linked medicine was started ("Reported 2 times since Sat, 20 Dec. First time 3 days after starting
Ibuprofen."), and a 14-day chart of the highest severity per day.

## Red-flag words

| Group | Words we look for (lower case) |
|---|---|
| Chest pain | chest pain, chest discomfort, chest tightness, angina |
| Difficulty breathing | difficulty breathing, shortness of breath, short of breath, can't / cannot breathe, breathless, dyspnoea, dyspnea, respiratory distress, bronchospasm |
| Severe allergic reaction | severe allergic, anaphyla(xis / ctic), angioedema, face swelling, swollen face, face oedema, swollen tongue, lip swelling, swollen lips, throat swelling, throat tightness |
| Fainting | syncope, fainted, fainting, passed out, loss of consciousness |
| Seizure | seizure, convulsion |
| High fever | high fever, hyperpyrexia, very high temperature |
| Serious bleeding | vomiting blood, haematemesis, blood in stool, black stool, melaena, gastrointestinal haemorrhage |

## Common vs. rare

SIDER gives frequencies as fractions (`0.01` = 1 %). We use the usual medical scale (CIOMS):
very common ≥ 10 %, common 1–10 %, uncommon 0.1–1 %, rare 0.01–0.1 %, very rare < 0.01 %.
The app only needs two groups, so the line is **1 %**:

1. If there is a number, use the lower bound (`freq_lower`, or `freq_upper` if it is missing): ≥ 0.01 → *common*, otherwise *rare*.
2. If there is no number, use the word: *very common, common, frequent* → common; *uncommon, infrequent, rare, very rare, postmarketing* → rare.
3. Otherwise → frequency unknown (category *Unknown*).

Examples from the real SIDER data: `common` = 0.01–1.0 → common; `infrequent` = 0.001–0.01 → rare; `2%` = 0.02 → common; `postmarketing` = 0–0.001 → rare.

## Why these choices

- **Seriousness is checked first and separately:** chest pain is a *common* side effect of some drugs, but it can still be a heart attack. Safety comes before statistics.
- **If two medicines disagree, rare wins** over common: it is the one to tell a doctor about. The card lists both.
- **Green does not mean harmless**, and *Unknown* does not mean "nothing to worry about": the next step still says to mention it to a doctor.
- The app is an educational prototype, not medical advice (a disclaimer is shown at the first sign-in).
