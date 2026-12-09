# Sudarshan Kriya Yoga (SKY) & Sahaj Samadhi Meditation — Verified Open Clinical Evidence Dataset (v1.0)

**Release Date:** 2026-12-08  
**License:** CC-BY-4.0 (Open Data)  
**Live Zotero Companion Library:** https://www.zotero.org/groups/6792468/sky_breath_research

## Contents
- `sky-clinical-studies.csv`: **157 verified peer-reviewed studies** (`1998–2026`; 36 RCTs, 13 systematic/scoping reviews, 146 DOI-backed records), combining NCBI PubMed (SKY + Sahaj Samadhi + SSIAR breath/meditation) and title-verified non-PubMed DOI works from OpenAlex.
- `sky-clinical-trials.csv`: **25 registered SKY clinical trial protocols** pulled live from ClinicalTrials.gov APIv2 (including recruiting, completed, terminated, and withdrawn protocols with equal prominence).
- `sky-excluded-records.csv`: **4 documented false-positive exclusions** (acronym/phrase collisions such as *Simplified Kundalini Yoga*, 1985 pulmonary rehabilitation, 1994 qigong, and a 2025 non-SKY naturopathy pack study) logged transparently rather than silently hidden.
- `sky-living-evidence.json`: Full structured dataset with domain tags, governance metadata, and verification state.

## Methodology & Scientific Guardrails
1. **Abstract & Title Verification:** Every included PubMed entry was checked against its full PubMed title, abstract, and author affiliations; every non-PubMed OpenAlex entry carries `"Sudarshan Kriya"` or `"Sahaj Samadhi"` in the title plus a verified DOI and is deduplicated against PubMed by DOI and normalized title.
2. **Do-Not-Claim Policy:** Effect sizes, pooled meta-analysis claims, and clinical recommendations are intentionally excluded until human PICO verification and active-control adjudication are complete.
3. **Respiratory–HRV Confound Note:** During paced/slow breathing near ~6 breaths/min, RMSSD and RSA rise mechanically from respiratory rate and tidal volume without proving tonic vagal change; honest autonomic comparisons require spontaneous post-practice baselines against active controls.
4. **Conflict-of-Interest Disclosure:** Compiled by volunteer researchers affiliated with Art of Living Germany to provide an auditable, neutral bibliographic index strictly anchored to primary PubMed, Crossref/OpenAlex, and ClinicalTrials.gov identifiers.
