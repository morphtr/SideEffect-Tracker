# SIDER 4.1 Dataset Notes

This document summarizes the SIDER 4.1 files downloaded for the **SideEffect Tracker** backend database. All files are tab-separated (`.tsv` / `.tsv.gz`) and **do not include header rows**.

---

## 1. `drug_names.tsv`
Maps STITCH flat compound IDs to human-readable drug names.
* **Rows:** 1,430 (0 missing values; 1,430 unique STITCH IDs, 1,347 unique drug names)
* **Columns:**
  1. `stitch_id_flat` — STITCH compound ID (e.g., `CID100002244`)
  2. `drug_name` — Generic drug name (e.g., `aspirin`)

---

## 2. `meddra_all_se.tsv.gz`
Contains all known side effects extracted from drug labels for each compound.
* **Columns:**
  1. `stitch_id_flat` — Flat STITCH compound ID (joins with `drug_names.tsv`)
  2. `stitch_id_stereo` — Stereo-specific STITCH compound ID
  3. `umls_cui_label` — UMLS concept ID as found on the drug label
  4. `meddra_type` — MedDRA concept type (`LLT` = Lowest Level Term, `PT` = Preferred Term)
  5. `umls_cui_meddra` — UMLS concept ID for the MedDRA term
  6. `side_effect_name` — Standardized side-effect name (e.g., `Dizziness`, `Nausea`)
* **Note:** Filtering for `meddra_type == "PT"` prevents duplicate terms and gives clean standard side-effect names for SQLite and `rapidfuzz` matching.

---

## 3. `meddra_freq.tsv.gz`
Provides how frequently a side effect occurs for a given drug (used for *common vs. rare* reporting).
* **Columns:**
  1. `stitch_id_flat` — Flat STITCH compound ID
  2. `stitch_id_stereo` — Stereo-specific STITCH compound ID
  3. `umls_cui_label` — UMLS concept ID from label
  4. `placebo` — Indicates whether the frequency was measured in a placebo group (`placebo` or empty)
  5. `frequency_desc` — Textual or percentage description (e.g., `common`, `rare`, `postmarketing`, `2%`)
  6. `frequency_lower` — Lower bound of frequency as a decimal (e.g., `0.01` for 1%)
  7. `frequency_upper` — Upper bound of frequency as a decimal (e.g., `0.10` for 10%)
  8. `meddra_type` — MedDRA concept type (`LLT` or `PT`)
  9. `umls_cui_meddra` — UMLS concept ID for the MedDRA term
  10. `side_effect_name` — Standardized side-effect name

---

## Planned SQLite Join Strategy (Week 2)
* **`drugs` table:** Built from `drug_names.tsv` using `stitch_id_flat` as the key.
* **`side_effects` table:** Built by joining `meddra_all_se.tsv.gz` (filtered by `PT`) with `meddra_freq.tsv.gz` (excluding placebo rows) on `stitch_id_flat` and `umls_cui_meddra`.

---
**Prepared by:** Onur Ak (`231701041`) — Student 1 (Backend Developer / Group Leader)
