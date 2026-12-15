"""
openFDA Adverse-Event Count Helper
Author: Onur Ak (231701041)
"""

from functools import lru_cache
import requests

OPENFDA_URL = "https://api.fda.gov/drug/event.json"


@lru_cache(maxsize=512)
def get_adverse_event_count(drug_name: str, side_effect: str, timeout: int = 5) -> int | None:
    """
    Returns the total number of adverse-event reports in openFDA
    for a given (drug_name, side_effect) pair.
    Returns 0 if no reports exist, or None if the external API is unreachable.
    """
    drug = drug_name.strip().replace('"', "")
    reaction = side_effect.strip().replace('"', "")
    if not drug or not reaction:
        return 0

    search_query = (
        f'patient.drug.medicinalproduct:"{drug}" '
        f'AND patient.reaction.reactionmeddrapt:"{reaction}"'
    )

    try:
        response = requests.get(
            OPENFDA_URL,
            params={"search": search_query, "limit": 1},
            timeout=timeout,
        )
        if response.status_code == 404:
            # openFDA returns 404 when no matching adverse-event reports exist
            return 0
        response.raise_for_status()
        data = response.json()
        return int(data.get("meta", {}).get("results", {}).get("total", 0))
    except (requests.RequestException, ValueError, TypeError):
        return None