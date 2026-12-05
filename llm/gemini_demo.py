"""Run the Week 1 connection demo or the Week 2 extraction examples."""

import argparse
import json

from google import genai

MODEL = "gemini-3.5-flash-lite"
PROMPT = (
    "Extract symptoms the writer says they experienced. "
    "Exclude denied symptoms, other people's symptoms, and symptoms "
    "mentioned only as general information. Return an empty list if none. "
    "Use short, lowercase English symptom names, remove duplicates, "
    "and normalize wording such as 'dizzy' to 'dizziness'."
)
NOTES = [
    ("I feel dizzy today.", ["dizziness"]),
    ("I had a headache and felt nauseous.", ["headache", "nausea"]),
    ("No headache today, but I felt dizzy.", ["dizziness"]),
    ("I took my usual tablet after breakfast.", []),
    ("My sister had a headache. I felt fine.", []),
    ("The leaflet mentions nausea. I have no symptoms.", []),
    ("My skin was itchy and I noticed a rash.", ["itching", "rash"]),
    ("I felt nausous after lunch.", ["nausea"]),
    ("I felt dizzy and then dizzy again when I stood up.", ["dizziness"]),
    ("I felt unusually tired and my mouth was dry.", ["fatigue", "dry mouth"]),
]


def extract_symptoms(client, note):
    result = client.interactions.create(
        model=MODEL,
        input=f"{PROMPT}\n\nDiary note: {note}",
        response_format={
            "type": "text",
            "mime_type": "application/json",
            "schema": {"type": "array", "items": {"type": "string"}},
        },
    )
    actual = json.loads(result.output_text)
    return actual, result.output_text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("week", choices=["1", "2"])
    args = parser.parse_args()
    client = genai.Client()

    if args.week == "1":
        result = client.interactions.create(
            model=MODEL,
            input="I feel dizzy today. What symptom did I mention? Answer in one word.",
        )
        print(result.output_text)
        return

    for index, (note, expected) in enumerate(NOTES, start=1):
        actual, raw_output = extract_symptoms(client, note)
        status = "PASS" if sorted(actual) == sorted(expected) else "REVIEW"
        print(f"{index:02d} {status} | {note}", flush=True)
        print(f"   Expected: {json.dumps(expected)} | Gemini: {raw_output}", flush=True)


if __name__ == "__main__":
    main()
