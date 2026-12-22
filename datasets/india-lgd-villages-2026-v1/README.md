# All-India Local Government Directory (LGD Dec 2026) Village & Gram Panchayat Reference (v1.0)

**Release Date:** 2026-12-22  
**License:** CC-BY-4.0 (compiled from public Government of India Ministry of Panchayati Raj LGD directory, `lgdirectory.gov.in`; strictly zero-PII)  
**Companion In-Browser Reconciler Tool:** https://data.atemabend.de/site/reconcile/index.html  
**Rust/WASM Open-Source Release:** https://github.com/HemangKumawat/artofliving-in-data/releases/tag/reconciler-v0.1.0

## Contents
- `india_all_lgd_gp_villages.tsv.gz`: **694,995 official village–Gram Panchayat mapping rows** covering **677,845 unique Indian villages** across **35 states & Union Territories**, with LGD state, district, subdistrict (taluk/block), Gram Panchayat, village, and Census 2011 codes.
- `india-lgd-states-summary.csv`: Per-state summary counts of districts, Gram Panchayats, unique villages, and mapping rows.
- `WaterReconciler.lean`: Lean 4.36 mathematical verification specification used alongside this reference table for offline Indian village and watershed spreadsheet reconciliation.
