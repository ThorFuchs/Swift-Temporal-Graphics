#!/usr/bin/env python3
"""Bounded Wikimedia discovery spike; no runtime or CI network dependency."""
import argparse
import datetime as dt
import hashlib
import json
import pathlib
import time
import urllib.request
import urllib.error

DAYS = ("01-01", "02-29", "03-14", "04-12", "05-20", "06-18", "07-20",
        "08-24", "09-13", "10-04", "11-09", "12-17")
PLAN = tuple(("en", d) for d in DAYS) + tuple(("de", d) for d in
        ("02-29", "07-20", "08-24", "12-17"))
UA = "SwiftTemporalGraphicsEditorialSpike/0.1 (https://github.com/ThorFuchs/Swift-Temporal-Graphics)"
MAX_BYTES = 8 * 1024 * 1024

def canonical(obj):
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode() + b"\n"

def sha(blob):
    return hashlib.sha256(blob).hexdigest()

def retrieve(url, path, live):
    meta_path = path.with_suffix(".meta.json")
    if not live:
        raw = path.read_bytes()
        meta = json.loads(meta_path.read_bytes())
        if meta["sha256"] != sha(raw) or meta["url"] != url:
            raise ValueError("Cache identity mismatch")
        return raw, meta
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=25) as response:
            raw = response.read(MAX_BYTES + 1)
            if len(raw) > MAX_BYTES:
                raise ValueError("Response exceeds bounded size")
            meta = {"url": url, "sha256": sha(raw), "bytes": len(raw), "status": response.status,
                    "retrievedUTC": dt.datetime.now(dt.timezone.utc).isoformat(),
                    "etag": response.headers.get("ETag"), "lastModified": response.headers.get("Last-Modified")}
        json.loads(raw)
        path.write_bytes(raw)
        meta_path.write_bytes(canonical(meta))
        return raw, meta
    finally:
        time.sleep(1.0)

def summarize(raw, day):
    obj = json.loads(raw)
    events = obj.get("events")
    if not isinstance(events, list):
        raise ValueError("Missing events array")
    valid, with_qid, with_link, invalid_dates, before_scope = 0, 0, 0, 0, 0
    for event in events:
        year = event.get("year")
        try:
            if type(year) is not int:
                raise ValueError("not a year")
            if year < 1600:
                before_scope += 1
                continue
            dt.date.fromisoformat(f"{year:04d}-{day}")
        except ValueError:
            invalid_dates += 1
            continue
        valid += 1
        pages = event.get("pages", [])
        if any(isinstance(p.get("wikibase_item"), str) and p["wikibase_item"].startswith("Q") for p in pages):
            with_qid += 1
        if any(p.get("content_urls", {}).get("desktop", {}).get("page") for p in pages):
            with_link += 1
    return {"eventCount": len(events), "validGregorianDate1600Plus": valid, "withAnyQID": with_qid,
            "withAnyArticleLink": with_link, "invalidGregorianDateWithinScope": invalid_dates, "before1600": before_scope,
            "eventKeys": sorted({k for e in events for k in e}),
            "pageKeys": sorted({k for e in events for p in e.get("pages", []) for k in p})}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=pathlib.Path)
    parser.add_argument("--output", required=True, type=pathlib.Path)
    parser.add_argument("--live", action="store_true", help="explicit opt-in; sequential requests")
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    records = []
    year_qids = {}
    for language, day in PLAN:
        url = f"https://{language}.wikipedia.org/api/rest_v1/feed/onthisday/events/{day.replace('-', '/')}"
        try:
            raw, meta = retrieve(url, args.cache / f"{language}-{day}-events.json", args.live)
            year_qids[(language, day)] = {(e["year"], p["wikibase_item"])
                for e in json.loads(raw)["events"] for p in e["pages"]
                if type(e.get("year")) is int and e["year"] >= 1600 and p.get("wikibase_item")}
            record = {"language": language, "day": day, "status": "ok", "source": meta,
                      "summary": summarize(raw, day)}
        except (OSError, ValueError, KeyError) as exc:
            record = {"language": language, "day": day, "status": "error",
                      "error": str(exc), "url": url}
            # Halt on rate limiting or denied access rather than attempting remaining requests.
            if isinstance(exc, urllib.error.HTTPError) and exc.code in (403, 429):
                records.append(record)
                print(language, day, "STOP", exc, flush=True)
                break
        records.append(record)
        print(language, day, record["status"], record.get("summary", {}).get("eventCount"), flush=True)
    overlaps = []
    for day in ("02-29", "07-20", "08-24", "12-17"):
        if ("en", day) in year_qids and ("de", day) in year_qids:
            en, de = year_qids[("en", day)], year_qids[("de", day)]
            overlaps.append({"day": day, "enYearQIDPairs": len(en), "deYearQIDPairs": len(de),
                             "sharedYearQIDPairs": len(en & de)})
    result = {"schema": 1, "scope": "discovery only; no source prose or images", "planned": len(PLAN),
              "records": records, "crossLanguagePairOverlap": overlaps}
    args.output.write_bytes(canonical(result))
    return 0 if len(records) == len(PLAN) and all(r["status"] == "ok" for r in records) else 1

if __name__ == "__main__":
    raise SystemExit(main())
