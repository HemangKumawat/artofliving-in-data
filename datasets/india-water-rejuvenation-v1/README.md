# India River Rejuvenation & Reconciled Karnataka Village Water Structures Dataset (v1.1)

**Release Date:** 2026-12-21  
**License:** CC-BY-4.0 (Open Data, strictly zero-PII)  
**Interactive Atlas:** https://data.atemabend.de/site/water/index.html  
**Browser Reconciler Tool:** https://data.atemabend.de/site/reconcile/index.html

## Contents
- `00-all-234-watersheds-clean.geojson` & `vvki-water-atlas-web.json`: **234 cleaned Indian river watershed polygons** (`167,601.3 km²` across 7 ArcGIS-mapped states, `32,085` geotagged structures: `4,924` built, `27,161` planned).
- `karnataka-reconciled-web.json`, `karnataka-17-districts-summary.csv` & `karnataka-districts-17.geojson`: **42,294 reconciled Karnataka MGNREGA water structures** (`22,198` completed, `3,210` ongoing, `16,884` approved/planned) across **17 official LGD districts**, **2,524 LGD-verified villages** (`2,508` with India Post PIN), and **2,027 verified Karnataka GPS pins** (`1,635` built → **`6,559` combined India built GPS sites**, zero overlap within 500 m).
- `karnataka-merged-subvillage-polygons.geojson`: **240 official RFC 7946 LGD parent revenue village boundaries** paired with `140` historic merged sub-villages (`90` geolocated within 15 km) and `157` rural hamlets.
- `india-water-states-verified.json`, `india-water-states-summary.csv` & `maharashtra-desilting-19-zones.csv`: Multi-state program data across 8 active states + Kerala & Uttarakhand ArcGIS reconciliation, Maharashtra 19 project zones across 18 districts (`1,383 km` / `29,064,668 CBM`), Govt. of India PIB `PRID=2188704` (6th National Water Awards), KPMG ISAE 3000 (2018–20), GIST Impact SROI studies, and CGWB 2022 citations with explicit `provenance_tier` tags.
- `WaterReconciler.lean`, `WaterAuditMain.lean` & `lean-verification-receipt.json`: 25 kernel-verified Lean 4.36 theorems (0 `sorry`, 0 custom axioms) plus an executable Lean 4 data auditor verifying conservation, exact coordinate bounds, polygon closure, and zero-PII privacy.
