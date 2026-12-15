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


class ExtractionError(Exception):
    pass


def extract_symptoms(text, *, client=None):
    if not text.strip():
        return []
    try:
        if client is None:
            client = genai.Client()
        result = client.interactions.create(
            model=MODEL,
            input=f"{PROMPT}\n\nDiary note: {text}",
            response_format={
                "type": "text",
                "mime_type": "application/json",
                "schema": {"type": "array", "items": {"type": "string"}},
            },
        )
    except Exception as error:
        raise ExtractionError(f"API error ({type(error).__name__})") from error
    try:
        symptoms = json.loads(result.output_text)
    except (TypeError, ValueError) as error:
        raise ExtractionError("Invalid Gemini JSON") from error
    if not isinstance(symptoms, list) or not all(
        isinstance(item, str) and item.strip() for item in symptoms
    ):
        raise ExtractionError("Expected a JSON array of nonempty strings")
    return list(dict.fromkeys(item.strip().casefold() for item in symptoms))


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
        actual = extract_symptoms(note, client=client)
        status = "PASS" if sorted(actual) == sorted(expected) else "REVIEW"
        print(f"{index:02d} {status} | {note}", flush=True)
        print(f"   Expected: {json.dumps(expected)} | Gemini: {json.dumps(actual)}", flush=True)


if __name__ == "__main__":
    main()
