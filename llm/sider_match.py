"""Match extracted symptoms against Student 1's SIDER term export."""

import argparse
import json
from pathlib import Path

from rapidfuzz import fuzz, process

ALIASES = {
    "itchy skin": "pruritus",
    "itching": "pruritus",
    "blurry vision": "vision blurred",
    "blurred vision": "vision blurred",
    "sleepiness": "somnolence",
    "drowsiness": "somnolence",
}
MIN_SCORE = 88


def match_symptoms(symptoms, terms):
    """Return one result per symptom, including any unmatched inputs."""
    canonical = {term.strip().casefold(): term for term in terms if term.strip()}
    results = []
    for symptom in symptoms:
        key = symptom.strip().casefold()
        alias = ALIASES.get(key)
        if key in canonical:
            term, method = canonical[key], "exact"
        elif alias in canonical:
            term, method = canonical[alias], "alias"
        else:
            candidates = process.extract(
                key, canonical.keys(), scorer=fuzz.ratio, score_cutoff=MIN_SCORE, limit=2
            )
            if candidates and (len(candidates) == 1 or candidates[0][1] > candidates[1][1]):
                term, method = canonical[candidates[0][0]], "fuzzy"
            else:
                term, method = None, "unmatched"
        results.append({"symptom": symptom, "term": term, "method": method})
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("terms", type=Path, help="Path to side_effect_terms.json")
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--symptoms", nargs="*", help="Previously extracted symptoms")
    source.add_argument("--note", help="Diary note to send to Gemini")
    args = parser.parse_args()

    terms = json.loads(args.terms.read_text(encoding="utf-8-sig"))
    if not isinstance(terms, list) or not terms or not all(isinstance(term, str) for term in terms):
        parser.error("The SIDER export must be a nonempty JSON array of strings.")

    if args.note is not None:
        from gemini_demo import ExtractionError, extract_symptoms
        try:
            symptoms = extract_symptoms(args.note)
        except ExtractionError as error:
            parser.exit(1, f"{error}\n")
    else:
        symptoms = args.symptoms
    if not isinstance(symptoms, list) or not all(isinstance(item, str) for item in symptoms):
        parser.error("Symptoms must be a JSON array of strings.")

    print(json.dumps({"symptoms": symptoms, "matches": match_symptoms(symptoms, terms)}, indent=2))


if __name__ == "__main__":
    main()
