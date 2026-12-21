#!/usr/bin/env python3
"""Zero-token, stdlib-only Weekly Living Pulse updater for `data.atemabend.de`.

Designed to run automatically inside GitHub Actions (`.github/workflows/weekly-living-pulse.yml`)
at $0 and 0 AI tokens. Queries strictly public, keyless open APIs:
  1. OpenAlex API — Sri Sri University (I3129903175) & Sudarshan Kriya scholarly works/citations
  2. Europe PMC REST API — Sudarshan Kriya / SKY Breath literature count
  3. ClinicalTrials.gov API v2 — live registered Sudarshan Kriya / Sahaj Samadhi protocols
  4. Wikidata API (`wbgetentities`) — live tracking of Q19947196/Q140421074 merge & org P856/P2397
  5. Local `sitemap.xml` `<lastmod>` refresh when any live metric moves

Non-destructive by design: writes `docs/living-pulse-status.json` and never overwrites curated
tables on transient upstream failures (failed feeds are surfaced explicitly in `feed_errors`).
"""
from __future__ import annotations

import argparse
import json
import re
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

UA = "ArtOfLivingOpenDataPulse/1.0 (https://data.atemabend.de; open-data-refresh)"


def fetch_json(url: str, timeout: int = 25) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8"))


def poll_openalex() -> dict:
    ssu = fetch_json("https://api.openalex.org/institutions/I3129903175")
    sky = fetch_json(
        "https://api.openalex.org/works?"
        + urllib.parse.urlencode({"search": '"Sudarshan Kriya"', "per-page": "1"})
    )
    return {
        "sri_sri_university_works": int(ssu.get("works_count", 0)),
        "sri_sri_university_citations": int(ssu.get("cited_by_count", 0)),
        "sudarshan_kriya_works_exact_phrase": int((sky.get("meta") or {}).get("count", 0)),
    }


def poll_europepmc() -> dict:
    epmc = fetch_json(
        "https://www.ebi.ac.uk/europepmc/webservices/rest/search?"
        + urllib.parse.urlencode({
            "query": '"Sudarshan Kriya" OR "Sahaj Samadhi"',
            "format": "json",
            "pageSize": "1",
        })
    )
    return {
        "europepmc_sky_sahaj_hits": int(epmc.get("hitCount", 0)),
    }


def poll_clinicaltrials() -> dict:
    ct = fetch_json(
        "https://clinicaltrials.gov/api/v2/studies?"
        + urllib.parse.urlencode({
            "query.term": '"Sudarshan Kriya" OR "Sahaj Samadhi"',
            "pageSize": "100",
            "countTotal": "true",
        })
    )
    studies = ct.get("studies") or []
    ncts = sorted({
        ((s.get("protocolSection") or {}).get("identificationModule") or {}).get("nctId", "")
        for s in studies
        if ((s.get("protocolSection") or {}).get("identificationModule") or {}).get("nctId")
    })
    return {
        "clinicaltrials_gov_total": int(ct.get("totalCount", len(ncts))),
        "latest_nct_ids_sample": ncts[-10:],
    }


def poll_wikidata() -> dict:
    qids = "Q19947196|Q140421074|Q1666330|Q468374|Q2498013|Q137859467"
    wd = fetch_json(
        "https://www.wikidata.org/w/api.php?"
        + urllib.parse.urlencode({
            "action": "wbgetentities",
            "ids": qids,
            "props": "sitelinks|claims",
            "format": "json",
        })
    ).get("entities") or {}
    q140 = wd.get("Q140421074") or {}
    q199 = wd.get("Q19947196") or {}
    merged = ("redirects" in q140) or ("enwiki" in (q199.get("sitelinks") or {}))
    https_ready = 0
    youtube_linked = 0
    for q in ("Q1666330", "Q468374", "Q2498013", "Q137859467"):
        claims = (wd.get(q) or {}).get("claims") or {}
        urls = [
            c.get("mainsnak", {}).get("datavalue", {}).get("value", "")
            for c in claims.get("P856", [])
        ]
        if any(str(u).startswith("https://") for u in urls):
            https_ready += 1
        if claims.get("P2397"):
            youtube_linked += 1
    return {
        "sudarshan_kriya_duplicate_merged": merged,
        "core_entities_https_p856": https_ready,
        "core_entities_youtube_p2397": youtube_linked,
    }


def update_sitemap_lastmod(sitemap_path: Path, today: str) -> bool:
    if not sitemap_path.exists():
        return False
    old = sitemap_path.read_text(encoding="utf-8")
    new = re.sub(r"<lastmod>\d{4}-\d{2}-\d{2}</lastmod>", f"<lastmod>{today}</lastmod>", old)
    if new != old:
        sitemap_path.write_text(new, encoding="utf-8")
        return True
    return False


def main() -> int:
    ap = argparse.ArgumentParser(description="Refresh live open-API metrics for data.atemabend.de.")
    ap.add_argument("--repo-root", default=".", help="Path to repo root containing docs/ and sitemap.xml.")
    ap.add_argument("--dry-run", action="store_true", help="Poll APIs and print result without writing files.")
    args = ap.parse_args()

    root = Path(args.repo_root).resolve()
    now = datetime.now(timezone.utc)
    today = now.strftime("%Y-%m-%d")

    feeds = {}
    feed_errors = {}
    for name, fn in [
        ("openalex", poll_openalex),
        ("europepmc", poll_europepmc),
        ("clinicaltrials_gov", poll_clinicaltrials),
        ("wikidata", poll_wikidata),
    ]:
        try:
            feeds[name] = fn()
        except Exception as e:
            feed_errors[name] = f"{type(e).__name__}: {e}"

    if not feeds:
        raise RuntimeError(f"All live open-API feeds failed: {feed_errors}")

    out_path = root / "docs/living-pulse-status.json"
    prev_feeds = None
    if out_path.exists():
        try:
            prev_feeds = json.loads(out_path.read_text(encoding="utf-8")).get("feeds")
        except (ValueError, OSError):
            prev_feeds = None

    changed = (prev_feeds != feeds)
    payload = {
        "schema_version": "1.0.0",
        "updated_utc": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "automation": "GitHub Actions weekly-living-pulse.yml (zero-token open APIs)",
        "feeds_ok": len(feeds),
        "feeds_failed": len(feed_errors),
        "feeds": feeds,
        "feed_errors": feed_errors,
        "note": "Live open-API pulse covering OpenAlex, Europe PMC, ClinicalTrials.gov, and Wikidata. Curated private Excel workbooks (e.g. Karnataka/Maharashtra MGNREGA registers) update when new sheets are reconciled.",
    }

    if args.dry_run:
        print(json.dumps(payload, indent=2))
        return 0

    if changed or not out_path.exists():
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        update_sitemap_lastmod(root / "sitemap.xml", today)
        print(f"LIVING_PULSE_UPDATED: feeds_ok={len(feeds)} failed={len(feed_errors)} changed={changed}")
    else:
        print(f"LIVING_PULSE_UNCHANGED: feeds_ok={len(feeds)} failed={len(feed_errors)}")
    print(json.dumps(feeds, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
