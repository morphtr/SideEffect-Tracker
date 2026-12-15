import argparse
import csv
from pathlib import Path

from google import genai

from gemini_demo import MODEL, ExtractionError, extract_symptoms


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--limit", type=int, choices=range(1, 51), default=50, metavar="1-50")
    parser.add_argument("--output", type=Path, default=Path("week5-results.csv"))
    args = parser.parse_args()
    with Path(__file__).with_name("notes.csv").open(encoding="utf-8", newline="") as source:
        notes = list(csv.DictReader(source))[:args.limit]
    client = genai.Client()
    correct = missed = wrong = exact = errors = 0
    fields = ["id", "note", "expected", "actual", "correct", "missed", "wrong", "status"]
    with args.output.open("x", encoding="utf-8", newline="") as target:
        writer = csv.writer(target)
        writer.writerow(fields)
        for number, note in enumerate(notes, 1):
            expected = set(filter(None, note["expected"].split("|")))
            try:
                actual = set(extract_symptoms(note["note"], client=client))
            except ExtractionError as error:
                errors += 1
                writer.writerow([number, note["note"], note["expected"], "", "", "", "", str(error)])
                print(f"{number:02} ERROR {error}", flush=True)
            else:
                hit, miss, extra = expected & actual, expected - actual, actual - expected
                correct += len(hit)
                missed += len(miss)
                wrong += len(extra)
                exact += int(actual == expected)
                status = "PASS" if actual == expected else "REVIEW"
                writer.writerow([number, note["note"], note["expected"],
                                 "|".join(sorted(actual)), "|".join(sorted(hit)),
                                 "|".join(sorted(miss)), "|".join(sorted(extra)), status])
                print(f"{number:02} {status} | expected={sorted(expected)} | actual={sorted(actual)}", flush=True)
            target.flush()
    print(f"\nModel: {MODEL}\nCases: {len(notes)} | Scored: {len(notes)-errors} | Errors: {errors}")
    print(f"Exact note matches: {exact}/{len(notes)-errors}")
    print(f"Symptom counts | Correct: {correct} | Missed: {missed} | Wrong: {wrong}")
    if correct + wrong:
        print(f"Precision: {correct / (correct + wrong):.1%}")
    if correct + missed:
        print(f"Recall: {correct / (correct + missed):.1%}")
    print(f"Report: {args.output.resolve()}")
    return int(errors > 0)


if __name__ == "__main__":
    raise SystemExit(main())
