# Art of Living Global Open Data Catalog (Gathered 2026-12-19)

Live portal: https://data.atemabend.de/ · Raw JSON index: https://data.atemabend.de/docs/master-data-catalog.json

## Gathered Public Datasets

| Dataset | Coverage | Direct Files |
|---|---|---|
| **Global Public Charity Filings (US IRS 990, Canada CRA T3010, Australia ACNC, UK Charity Commission, New Zealand)** | US FY24 $115.02M assets / $26.78M rev; CA FY24 CAD $8.86M assets; AU FY24 AUD $4.86M assets (1,100 vols); UK FY25 £178,907 rev | `docs/filings/aol-global-charity-filings.json`, `docs/filings/aol-global-charity-filings.csv`, `docs/filings/aol-us-990-timeseries.csv` |
| **KPMG ISAE 3000 Independently Assured India Impact Report (2018-2020)** | IFAC ISAE 3000 (revised) Limited Assurance by KPMG Assurance & Consulting Services LLP across 11 thematic chapters + 8 trusts / 44 trustees | `docs/filings/kpmg-isae3000-india-impact-2018-2020.json`, `docs/filings/kpmg-isae3000-assured-spreads.csv` |
| **SKY / Sahaj Samadhi Clinical Evidence + OpenAlex & Europe PMC Census + Sri Sri University Output** | SKY/Sahaj corpus: 266 OpenAlex works (6,770 citations across 31 countries) + 181 Europe PMC works; Sri Sri University (ROR 03qpz0718): 1,428 works (11,280 citations) | `docs/research/sky-living-evidence.json`, `docs/research/aol-global-research-census.json`, `docs/research/aol-new-studies-delta.csv`, `docs/research/aol-clinical-trials-live.csv`, `docs/research/sri-sri-university-openalex.csv` |
| **India River Projects & Karnataka Reconciled Village Water Atlas** | 4,924 ArcGIS + 1,648 Karnataka built GPS sites (6,572 combined built, 0 overlap within 500 m); 27,519 planned/approved GPS sites; 1,376 deduplicated watershed villages (18.6M population); 8-state verified reports; turnkey FERM/Restor packs | `docs/water/vvki-water-atlas-web.json`, `docs/water/karnataka-reconciled-web.json`, `docs/water/karnataka-districts-17.geojson`, `docs/water/karnataka-merged-subvillage-polygons.geojson`, `docs/water/india-water-states-verified.json`, `docs/water/lean-verification-receipt.json`, `proof/WaterReconciler.lean`, `proof/WaterAuditMain.lean`, `docs/water/vvki-companion-gis-web.json`, `docs/water/upload-packs/00-all-234-watersheds-clean.geojson`, `docs/water/upload-packs/05-pilot-implemented-structures-4924.geojson`, `docs/water/upload-packs/06-tawaraj-kheda-maharashtra.geojson`, `docs/water/upload-packs/07-vvki-watershed-river-channels.geojson` |
| **48 Official Art of Living, IAHV, VVKI, SSRDP, Education, Ayurveda & Regional Portals Sweep** | 22/48 serve llms.txt; 28/48 include schema.org JSON-LD; 9 broken/SSL-error endpoints flagged | `docs/portals/aol-global-portals-harvest.json`, `docs/portals/aol-global-portals-health.csv`, `docs/portals/aol-extracted-impact-claims.csv`, `docs/portals/aol-discovered-pdfs.csv` |
| **Official iOS Apps, Podcasts, Wikidata Entities, 12-Month Wikipedia Views & Wikimedia Commons** | 435,299 real human Wikipedia views (last 12m); 0 Commons media files; 0/7 core Wikidata entities have YouTube/GitHub IDs linked | `docs/footprint/aol-digital-footprint.json`, `docs/footprint/aol-apps-and-podcasts.csv`, `docs/footprint/aol-wikidata-wikipedia-audit.csv` |
| **Art of Living & IAHV Global Projects Atlas & External Registry Matrix** | Dated metrics, drift notes, official entity ownership, and registry coverage gaps | `docs/projects/aol-global-projects-atlas.json`, `datasets/aol-global-projects-registries-v1/aol-global-projects.csv`, `datasets/aol-global-projects-registries-v1/aol-external-registry-matrix.csv` |
| **Global Proof & Primary Sources Registry (29 Countries / 24 Languages)** | 120 verified direct-URL citations across 29 countries and 24 languages | `docs/sources/global-proof-registry.json` |
| **Official Multilingual YouTube Channels (60) & Open-Source GitHub Ecosystem** | Live YouTube channel reach telemetry & consolidated GitHub open-source project directory | `registry/projects.json`, `site/channels/index.html` |

## Official Public Charity Filings (5 Countries)

| Country | Reg ID | Entity | FY | Revenue | Assets | Source |
|---|---|---|---|---:|---:|---|
| United States | `52-2178069` | International Association For Human Values | 2024 | 3,292,423 USD | 6,586,195 USD | https://projects.propublica.org/nonprofits/organizations/522178069 |
| United States | `77-0240101` | Art Of Living Foundation | 2024 | 12,700,658 USD | 31,589,104 USD | https://projects.propublica.org/nonprofits/organizations/770240101 |
| United States | `95-4456218` | Ved Vignan Mahavidyapeeth | 2024 | 10,790,556 USD | 76,845,605 USD | https://projects.propublica.org/nonprofits/organizations/954456218 |
| United Kingdom | `1131480` | ART OF LIVING FOUNDATION (UK) | 2025 | 55,741 GBP | — | https://register-of-charities.charitycommission.gov.uk/en/charity-search/-/charity-details/4046548/charity-overview |
| United Kingdom | `1103261` | THE INTERNATIONAL ASSOCIATION FOR HUMAN VALUES | 2025 | 123,166 GBP | — | https://register-of-charities.charitycommission.gov.uk/en/charity-search/-/charity-details/4004896/charity-overview |
| Australia | `ABN 51108440348` | Art Of Living Foundation Ltd | 2024 | 2,450,939 AUD | 4,710,434 AUD | https://www.acnc.gov.au/charity/charities?search=51108440348 |
| Australia | `ABN 64126479187` | International Association For Human Values (Australia) Ltd | 2024 | 1,703 AUD | 154,398 AUD | https://www.acnc.gov.au/charity/charities?search=64126479187 |
| Canada | `132743527RR0001` | ART OF LIVING FOUNDATION/FONDATION L'ART DE VIVRE | 2024 | 3,632,507 CAD | 8,559,772 CAD | https://apps.cra-arc.gc.ca/ebci/hacc/srch/pub/dsplyRprtngPrd?q.srchNmFltr=132743527RR0001 |
| Canada | `871270757RR0001` | International Association for Human Values - Association internationale pour les valeurs humaines | 2024 | 79,071 CAD | 301,137 CAD | https://apps.cra-arc.gc.ca/ebci/hacc/srch/pub/dsplyRprtngPrd?q.srchNmFltr=871270757RR0001 |
| New Zealand | `CC37868` | Art Of Living Foundation Of New Zealand | — | — | — | https://register.charities.govt.nz/Charity/CC37868 |
