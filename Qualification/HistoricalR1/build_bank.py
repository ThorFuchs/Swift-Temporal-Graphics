#!/usr/bin/env python3
"""Replay an explicitly reviewed batch into a research-only offline event bank."""
import argparse
from collections import Counter
import datetime as dt
import gzip
import json
import pathlib
import re
import sys
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent
R0 = ROOT.parent / "HistoricalR0"
sys.path.insert(0, str(R0))
from probe import canonical, retrieve, sha
from extract import eligible_statement, wiki_url, CATEGORIES, select

# The properties have specific event semantics; absence here is intentional.
PROPERTY_KIND = {
    "discovery": "P575", "publication": "P577", "spacecraftLaunch": "P619",
    "spacecraftLanding": "P620", "inauguration": "P1619", "premiere": "P1191",
}
SOURCE_TYPES = {"institutionalHistory", "scholarlyHistory", "missionArchive", "libraryCatalogue",
                "operatorArchive", "scholarlyCatalogue"}
DATE_BASES = {"reportedGregorianDate", "utcDate"}

def validate_review(r, allowed_days=tuple(f"01-{d:02}" for d in range(1,8))):
    date = dt.date.fromisoformat(r["date"])
    if date.year < 1600 or r["date"][5:] not in allowed_days:
        raise ValueError("outside admitted batch")
    if not re.fullmatch(r"[a-z0-9-]+", r["id"]) or not re.fullmatch(r"Q[1-9][0-9]*", r["qid"]):
        raise ValueError("invalid identifiers")
    if r["category"] not in CATEGORIES or r["dateBasis"] not in DATE_BASES:
        raise ValueError("invalid classification")
    if r["tier"] not in (1, 2) or r["sourceType"] not in SOURCE_TYPES:
        raise ValueError("unapproved editorial value")
    if not r["source"].startswith("https://") or not r["institution"] or not r["review"]:
        raise ValueError("missing institutional source witness")
    if r["property"] is not None and r["property"] != PROPERTY_KIND.get(r["kind"]):
        raise ValueError("property does not describe the selected occurrence")
    if not all(0 < len(r[s]) <= 110 and "\n" not in r[s] for s in ("en", "de")):
        raise ValueError("caption length/boundary")
    if r["dateBasis"] == "utcDate" and r["id"] == "spirit-mars-landing-2004":
        if not all("UTC" in r[s] for s in ("en", "de")):
            raise ValueError("date-boundary difference requires visible UTC qualification")

def claim_projection(statement):
    return {"id": statement["id"], "rank": statement["rank"],
            "value": statement["mainsnak"].get("datavalue", {}).get("value"),
            "qualifiers": {key: [snak.get("datavalue", {}).get("value") for snak in snaks]
                           for key, snaks in sorted(statement.get("qualifiers", {}).items())},
            "referenceCount": len(statement.get("references", []))}

def classify(r, claims, links):
    """Structured date is additional evidence, not the event itself."""
    if r["property"] is None:
        return "institutionalDate", "no event-specific direct Wikidata property admitted", None
    exact = [s for s in claims if eligible_statement(s, r["date"])]
    others = [s for s in claims if s.get("rank") != "deprecated" and s not in exact]
    if len(exact) != 1 or others:
        # A conflicting *exact* non-deprecated date must receive separate explicit adjudication.
        # Missing/qualified/coarser claims may be retained as institutional-date preview only.
        conflicting = {}
        for s in claims:
            v = s.get("mainsnak", {}).get("datavalue", {}).get("value", {})
            if (s.get("rank") != "deprecated" and isinstance(v, dict) and v.get("precision") == 11
                    and v.get("calendarmodel", "").endswith("/Q1985727")
                    and v.get("time", "")[:11] != "+" + r["date"]):
                conflicting[s["id"]] = v.get("time")
        if conflicting:
            adjudication = r.get("resolvedConflict")
            if (not adjudication or conflicting != adjudication.get("competingStatements")
                    or adjudication.get("source") != r["source"] or not adjudication.get("reason")):
                return "hold", "competing exact date requires explicit review", None
            return "adjudicatedInstitutionalDate", adjudication["reason"], None
        if r.get("resolvedConflict"):
            return "hold", "prior conflict changed; re-review the adjudication", None
        return "institutionalDate", "no unique unqualified exact date statement", None
    if r.get("resolvedConflict"):
        return "hold", "prior conflict changed; re-review the adjudication", None
    if set(links) != {"en", "de"}:
        return "structuredDateLinkFallback", "exact structured date; explicit English article fallback", exact[0]["id"]
    return "strictCandidate", "exact structured date and bilingual links; institutional corroboration", exact[0]["id"]

def aggregate(prior, new):
    all_events = prior + new
    ids = [e["id"] for e in all_events]
    if len(set(ids)) != len(ids):
        raise ValueError("duplicate event ID")
    return sorted(all_events, key=lambda e: (e["date"], e["id"]))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=pathlib.Path)
    parser.add_argument("--out", required=True, type=pathlib.Path)
    parser.add_argument("--review", type=pathlib.Path, default=ROOT / "review-jan01-07.json")
    parser.add_argument("--discovery", type=pathlib.Path, default=ROOT / "discovery-jan01-07.json")
    parser.add_argument("--prior-bank", type=pathlib.Path, default=R0 / "preview-catalog.json")
    parser.add_argument("--prior-evidence", type=pathlib.Path, default=R0 / "editorial-evidence.json")
    parser.add_argument("--batch-key", default="r1a-jan01-07", help="distinct cache identity for each bounded batch")
    parser.add_argument("--live", action="store_true", help="explicit opt-in; verified Wikidata cache reused")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    if not re.fullmatch(r"[a-z0-9-]+", args.batch_key):
        raise ValueError("invalid batch key")
    discovery = json.loads(args.discovery.read_bytes())
    discovered = {r["day"]:r for r in discovery["records"]}
    if not 1 <= len(discovered) <= 7 or len(discovered) != discovery["planned"] or len(discovery["records"]) != len(discovered):
        raise ValueError("incomplete or duplicated discovery batch")
    if any(r["language"] != "en" or r["source"]["status"] != 200 for r in discovered.values()):
        raise ValueError("R1 builder requires witnessed English discovery batch")
    reviews = json.loads(args.review.read_bytes())
    for r in reviews:
        validate_review(r, discovered)
    if len({r["id"] for r in reviews}) != len(reviews):
        raise ValueError("duplicate review IDs")
    ids = sorted({r["qid"] for r in reviews}, key=lambda q: int(q[1:]))
    if len(ids) > 50:
        raise ValueError("entity batch too large")
    url = "https://www.wikidata.org/w/api.php?" + urllib.parse.urlencode({
        "action": "wbgetentities", "ids": "|".join(ids), "props": "claims|sitelinks|info",
        "format": "json", "sitefilter": "enwiki|dewiki"})
    path = args.cache / (args.batch_key + "-entities.json")
    raw, meta = retrieve(url, path, args.live and not path.exists())
    entities = json.loads(raw)["entities"]
    events, observations = [], []
    for r in reviews:
        date, qid = r["date"], r["qid"]
        day = date[5:]
        feed_url = f"https://en.wikipedia.org/api/rest_v1/feed/onthisday/events/{day.replace('-', '/')}"
        feed_raw, feed_meta = retrieve(feed_url, args.cache / f"en-{day}-events.json", False)
        if feed_meta["sha256"] != discovered[day]["source"]["sha256"]:
            raise ValueError("discovery digest mismatch")
        pages = [p for e in json.loads(feed_raw)["events"] if e["year"] == int(date[:4])
                 for p in e["pages"] if p.get("wikibase_item") == qid]
        if not pages:
            raise ValueError("no discovery witness: " + r["id"])
        page = pages[0]
        entity = entities[qid]
        claims = entity["claims"].get(r["property"], []) if r["property"] else []
        links = {lang: wiki_url(lang, entity["sitelinks"][lang + "wiki"]["title"])
                 for lang in ("en", "de") if lang + "wiki" in entity["sitelinks"]}
        if "en" not in links:
            raise ValueError("no English article: " + r["id"])
        status, reason, statement = classify(r, claims, links)
        event = {"id": r["id"], "date": date, "category": r["category"], "tier": r["tier"],
                 "kind": r["kind"], "dateBasis": r["dateBasis"],
                 "captions": {lang: r[lang] for lang in ("en", "de")}, "articles": links}
        observations.append({"id": r["id"], "date": date, "qid": qid, "property": r["property"],
            "entityRevision": entity["lastrevid"], "feedPageRevision": page.get("revision"),
            "feedURL": feed_url, "feedSHA256": feed_meta["sha256"],
            "feedArticle": page["content_urls"]["desktop"]["page"],
            "institution": r["institution"], "source": r["source"], "sourceType": r["sourceType"],
            "review": r["review"], "status": status, "reason": reason, "statement": statement,
            "claims": [claim_projection(s) for s in claims], "articleLanguages": sorted(links),
            "dateBasis": r["dateBasis"], "adjudication": r.get("resolvedConflict"), "publicationStatus": "researchOnly"})
        if status != "hold":
            events.append(event)
        print(r["id"], status, flush=True)
    events = aggregate([], events)
    prior_bytes = args.prior_bank.read_bytes()
    prior_manifest = json.loads(args.prior_evidence.read_bytes())
    if sha(prior_bytes) != prior_manifest.get("bankSHA256",prior_manifest.get("previewCatalogSHA256")):
        raise ValueError("prior bank digest mismatch")
    bank = aggregate(json.loads(prior_bytes), events)
    if not bank:
        raise ValueError("empty bank")
    evidence = {"schema": 1, "scope":"research-only, not a shipping preset", "wikidataSource": meta,
        "wikidataDataLicense":"CC0-1.0", "captionOrigin":"independently authored", "observations":observations,
        "priorPreviewSHA256":sha(prior_bytes), "batchSHA256":sha(canonical(events)), "bankSHA256":sha(canonical(bank))}
    # Fixed February 29 slot in a Gregorian leap reference year; no annual duplication.
    days = [(dt.date(2000,1,1)+dt.timedelta(days=i)).isoformat()[5:] for i in range(366)]
    totals = Counter(e["date"][5:] for e in bank)
    by_day = Counter(e["date"][5:] for e in events)
    sizes = {"schema": 1, "batchEntries": len(events), "reviewedCandidates": len(reviews),
        "statusCounts": dict(Counter(o["status"] for o in observations)),
        "batchCoverage":{day:by_day[day] for day in sorted(discovered)}, "bankEntries":len(bank),
        "coveredMonthDays":sum(totals[d]>0 for d in days), "fullThreeEntryMonthDays":sum(totals[d]>=3 for d in days),
        "bankCoverage": {d: totals[d] for d in days},
        "categoryCounts":dict(Counter(e["category"] for e in bank)),
        "batchJSONBytes":len(canonical(events)), "bankJSONBytes":len(canonical(bank)),
        "bankGzipBytes":len(gzip.compress(canonical(bank), mtime=0)),
        "projectedBilingual366x3Bytes":round(len(canonical(bank))/len(bank)*366*3),
        "publicationStatus":"RESEARCH_ONLY"}
    for name, value in [("batch-preview.json",events),("bank-preview.json",bank),
                        ("batch-evidence.json",evidence),("coverage.json",sizes)]:
        args.out.joinpath(name).write_bytes(canonical(value))
    print(json.dumps({k:v for k,v in sizes.items() if k != "bankCoverage"}, ensure_ascii=False))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
