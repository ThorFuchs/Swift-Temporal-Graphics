#!/usr/bin/env python3
"""Replay reviewed entries against actual Wikimedia source facts; never copy feed prose."""
import argparse
import datetime as dt
import gzip
import json
import pathlib
import re
import urllib.parse
from probe import canonical, retrieve, sha

KINDS = {"awardCeremony": "P585", "spacecraftLaunch": "P619", "spacecraftLanding": "P620",
         "publication": "P577", "firstFlight": "P606"}
GREGORIAN = "http://www.wikidata.org/entity/Q1985727"
CATEGORIES = ("science", "technologyInvention", "spaceExploration", "artsCulture",
              "literature", "architectureDesign", "explorationGeography")

def eligible_statement(statement, date):
    value = statement.get("mainsnak", {}).get("datavalue", {}).get("value", {})
    return (isinstance(value, dict) and statement.get("rank") in ("normal", "preferred")
            and not statement.get("qualifiers")
            and value.get("precision") == 11 and value.get("calendarmodel") == GREGORIAN
            and all(value.get(key) == 0 for key in ("before", "after", "timezone"))
            and value.get("time") == f"+{date}T00:00:00Z")

def select(events, date, exact=None, milestones=(), categories=CATEGORIES, limit=1, lang="en"):
    date = dt.date.fromisoformat(date)
    if date.year < 1600 or limit < 0 or lang not in ("en", "de"):
        raise ValueError("Unsupported query")
    if exact is not None and (exact <= 0 or milestones):
        raise ValueError("Invalid selector")
    if any(n <= 0 for n in milestones) or len(set(milestones)) != len(milestones):
        raise ValueError("Invalid milestone sequence")
    candidates = []
    for event in events:
        original = dt.date.fromisoformat(event["date"])
        age = date.year - original.year
        if age <= 0 or (date.month, date.day) != (original.month, original.day):
            continue
        if event["category"] not in categories or lang not in event["captions"]:
            continue
        if exact is not None and age != exact or milestones and age not in milestones:
            continue
        key = (categories.index(event["category"]), event["tier"],
               milestones.index(age) if milestones else 0, event["id"])
        candidates.append((key, event, age))
    return [{"id": e["id"], "yearsAgo": age, "caption": e["captions"][lang],
             "article": e["articles"].get(lang, e["articles"]["en"]),
             "articleLanguage": lang if lang in e["articles"] else "en"}
            for _, e, age in sorted(candidates)[:limit]]

def wiki_url(language, title):
    return f"https://{language}.wikipedia.org/wiki/{urllib.parse.quote(title.replace(' ', '_'), safe='()/,_-')}"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=pathlib.Path)
    parser.add_argument("--output", required=True, type=pathlib.Path)
    parser.add_argument("--live", action="store_true", help="explicitly refresh only bounded Wikidata batch")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    reviews = json.loads(pathlib.Path(__file__).with_name("editorial-review.json").read_bytes())
    ids = sorted({r["qid"] for r in reviews}, key=lambda q: int(q[1:]))
    assert len(ids) <= 50
    url = "https://www.wikidata.org/w/api.php?" + urllib.parse.urlencode({
        "action": "wbgetentities", "ids": "|".join(ids), "props": "claims|sitelinks|info",
        "format": "json", "sitefilter": "enwiki|dewiki"})
    raw, meta = retrieve(url, args.cache / "review-entities.json", args.live)
    entities = json.loads(raw)["entities"]
    observations = []
    events = []
    specimens = []
    seen = set()
    for review in reviews:
        event_id, date, qid = (review[k] for k in ("id", "date", "qid"))
        assert re.fullmatch(r"[a-z0-9-]+", event_id) and event_id not in seen
        seen.add(event_id)
        parsed = dt.date.fromisoformat(date)
        assert parsed.year >= 1600 and review["category"] in CATEGORIES
        assert review["property"] == KINDS[review["kind"]]
        day = date[5:]
        feed_url = f"https://en.wikipedia.org/api/rest_v1/feed/onthisday/events/{day.replace('-', '/')}"
        feed_raw, feed_meta = retrieve(feed_url, args.cache / f"en-{day}-events.json", False)
        pages = [p for e in json.loads(feed_raw)["events"] if e["year"] == parsed.year
                 for p in e["pages"] if p.get("wikibase_item") == qid]
        if not pages:
            raise ValueError(f"No actual feed witness for {event_id}")
        page = pages[0]
        entity = entities[qid]
        claims = entity["claims"].get(review["property"], [])
        exact = [s for s in claims if eligible_statement(s, date)]
        # Reject any competing non-deprecated date or ambiguous multi-statement property.
        competing = [s for s in claims if s.get("rank") != "deprecated" and s not in exact]
        links = {lang: wiki_url(lang, entity["sitelinks"][lang + "wiki"]["title"])
                 for lang in ("en", "de") if lang + "wiki" in entity["sitelinks"]}
        observation = {"id": event_id, "date": date, "qid": qid, "property": review["property"],
                       "entityRevision": entity["lastrevid"], "feedPageRevision": page.get("revision"),
                       "feedURL": feed_url, "feedSHA256": feed_meta["sha256"],
                       "feedArticle": page["content_urls"]["desktop"]["page"],
                       "source": review["source"], "review": review["review"],
                       "claims": [{"id": s["id"], "rank": s["rank"],
                                   "value": s["mainsnak"].get("datavalue", {}).get("value"),
                                   "qualifiers": {key: [snak.get("datavalue", {}).get("value") for snak in snaks]
                                                  for key, snaks in sorted(s.get("qualifiers", {}).items())},
                                   "referenceCount": len(s.get("references", []))}
                                  for s in claims]}
        if "counterSource" in review:
            observation["counterSource"] = review["counterSource"]
        assert all(0 < len(review[lang]) <= 110 for lang in ("en", "de"))
        record = {"id": event_id, "date": date, "category": review["category"], "tier": review["tier"],
                  "kind": review["kind"], "dateBasis": "reportedGregorianDate",
                  "captions": {lang: review[lang] for lang in ("en", "de")}, "articles": links}
        # Explicit preview only: every admitted preview has a manually checked independent
        # institutional source. A held/conflicting manual review never enters either catalog.
        if review.get("hold"):
            observation.update(status="hold", reason=review["hold"])
        elif len(exact) != 1 or competing:
            observation.update(status="hold", reason="no unique matching unqualified exact Gregorian statement")
        elif set(links) != {"en", "de"}:
            observation.update(status="hold", reason="missing bilingual article link")
        else:
            observation.update(status="strictCandidate", statement=exact[0]["id"])
            events.append(record)
        if not review.get("hold") and review.get("previewApproved") is True and "en" in links:
            specimen = dict(record)
            observation["previewStatus"] = "primaryCorroboratedNotReleaseApproved"
            specimens.append(specimen)
        else:
            observation["previewStatus"] = "excluded"
        observations.append(observation)
        print(event_id, observation["status"], observation.get("reason", ""), flush=True)
    events.sort(key=lambda e: (e["date"], e["id"]))
    specimens.sort(key=lambda e: (e["date"], e["id"]))
    compact = canonical(events)
    preview = canonical(specimens)
    evidence = {"schema": 1, "scope": "spike; not approved for distribution",
                "wikidataSource": meta, "wikidataDataLicense": "CC0-1.0",
                "captionOrigin": "independently authored; not feed text",
                "observations": observations, "catalogSHA256": sha(compact), "previewCatalogSHA256": sha(preview)}
    args.output.joinpath("catalog.json").write_bytes(compact)
    args.output.joinpath("preview-catalog.json").write_bytes(preview)
    args.output.joinpath("editorial-evidence.json").write_bytes(canonical(evidence))
    sizes = {"strictCandidates": len(events), "reviewedCandidates": len(reviews),
             "coveredMonthDays": len({e["date"][5:] for e in events}),
             "jsonBytes": len(compact), "gzipBytes": len(gzip.compress(compact, mtime=0)),
             "evidenceBytes": len(canonical(evidence)),
             "projectedBilingual366x3Bytes": round(len(compact)/len(events)*366*3) if events else None,
             "previewCandidates": len(specimens), "previewJSONBytes": len(preview),
             "previewGzipBytes": len(gzip.compress(preview, mtime=0)),
             "previewCoveredMonthDays": len({e["date"][5:] for e in specimens}),
             "previewProjectedBilingual366x3Bytes": round(len(preview)/len(specimens)*366*3) if specimens else None}
    args.output.joinpath("size-evidence.json").write_bytes(canonical(sizes))
    print(json.dumps(sizes), flush=True)

if __name__ == "__main__":
    main()
