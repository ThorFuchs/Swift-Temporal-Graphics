#!/usr/bin/env python3
"""Discovery batch for Historical R1A. No feed prose or images leave the local cache."""
import argparse
import datetime
import json
import pathlib
import sys
import urllib.error

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "HistoricalR0"))
from probe import canonical, retrieve, summarize

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", required=True, type=pathlib.Path)
    parser.add_argument("--out", required=True, type=pathlib.Path)
    parser.add_argument("--start", default="01-01")
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--language", choices=("en", "de"), default="en")
    parser.add_argument("--live", action="store_true", help="explicit opt-in; verified cache is reused")
    args = parser.parse_args()
    if not 1 <= args.days <= 7:
        parser.error("bounded batch: 1–7 days")
    start = datetime.date.fromisoformat("2000-" + args.start)
    if start + datetime.timedelta(days=args.days - 1) > datetime.date(2000,12,31):
        parser.error("batch may not wrap across year boundary")
    args.cache.mkdir(parents=True, exist_ok=True)
    records = []
    for i in range(args.days):
        day = (start + datetime.timedelta(days=i)).isoformat()[5:]
        url = f"https://{args.language}.wikipedia.org/api/rest_v1/feed/onthisday/events/{day.replace('-', '/')}"
        path = args.cache / f"{args.language}-{day}-events.json"
        # Cache mismatch is a blocker; never silently refresh an altered source.
        live = args.live and not path.exists()
        try:
            raw, meta = retrieve(url, path, live)
            summary = summarize(raw, day)
            records.append({"day": day, "language": args.language, "source": meta, "summary": summary})
            print(day, summary["eventCount"], "live" if live else "cache", flush=True)
        except (OSError, ValueError, KeyError) as exc:
            print("STOP", day, str(exc), file=sys.stderr)
            break
    args.out.write_bytes(canonical({"schema":1,"planned":args.days,"records":records}))
    return 0 if len(records) == args.days else 1

if __name__ == "__main__":
    raise SystemExit(main())
