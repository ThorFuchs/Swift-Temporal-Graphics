#!/usr/bin/env python3
"""Offline, independent replay of source cells, completeness and USNO checks."""
import argparse
from collections import Counter
from datetime import datetime, timedelta
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
W = Path(__file__).parent / "SourceWitness"
R = ROOT / "Sources/TemporalAstronomy/Resources/CalendarCatalog"
M = json.loads((R / "manifest.json").read_bytes())
YEARS = range(2001, 2051)
MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()
FILES = ["moon-2001-2050.txt", "seasons-2001-2050.txt", "apsides-2001-2050.txt"]

def read_witness():
    result = []
    for source, file in zip(M["sources"], FILES):
        raw = (W / file).read_bytes()
        assert sha256(raw).hexdigest() == source["witnessSHA256"]
        result.append(raw.decode().splitlines())
    return result

def cell(year, text, code):
    match = re.fullmatch(r"\s*([A-Z][a-z]{2})\s+(\d{1,2})\s+(\d{2}):(\d{2})\s*(?:[A-Za-z])?\s*", text)
    assert match, (year, text, code)
    mon, day, hour, minute = match.groups()
    row = [year, MONTHS.index(mon)+1, int(day), int(hour), int(minute), code]
    datetime(*row[:5])
    return row

def rebuild():
    moon, seasons, apsides = read_witness()
    rows = []
    years = []
    year = None
    for line in moon:
        if not line.strip() or line.strip().startswith(("Year", "## Phases of the Moon:", "Universal Time (UT)")):
            continue
        if line[:12].strip():
            year = int(line[:12])
            years.append(year)
        assert year in YEARS and not line[84:].strip()
        for code in range(4):
            chunk = line[12+18*code:30+18*code]
            if chunk.strip():
                rows.append(cell(year, chunk, code))
    assert years == list(YEARS)
    for lines, codes in [(seasons, [5,6,8,9]),(apsides,[4,7])]:
        years = []
        for line in lines:
            if not line.strip():
                continue
            year = int(line.split()[0])
            years.append(year)
            stamps = re.findall(r"[A-Z][a-z]{2}\s+\d{1,2}\s+\d{2}:\d{2}", line)
            assert len(stamps) == len(codes), line
            rows.extend(cell(year, stamp, code) for stamp, code in zip(stamps,codes))
        assert years == list(YEARS)
    return sorted(rows)

def crosscheck(rows, year, folder):
    phases = ["New Moon","First Quarter","Full Moon","Last Quarter"]
    orbit = {1:(4,"Perihelion"),3:(5,"Equinox"),6:(6,"Solstice"),
             7:(7,"Aphelion"),9:(8,"Equinox"),12:(9,"Solstice")}
    other = []
    for file, field in [(f"usno-moon-{year}.json","phasedata"),(f"usno-orbit-{year}.json","data")]:
        obj = json.loads((folder/file).read_bytes())
        assert obj["year"] == year
        for e in obj[field]:
            assert e["year"] == year
            if field == "phasedata":
                code = phases.index(e["phase"])
            else:
                code, phenom = orbit[e["month"]]
                assert e["phenom"] == phenom
            other.append([year,e["month"],e["day"],*map(int,e["time"].split(":")),code])
    our = sorted(r for r in rows if r[0]==year)
    other.sort()
    assert len(our) == len(other)
    deltas = Counter()
    for a,b in zip(our,other):
        assert a[:3] == b[:3] and a[5] == b[5], (a,b)
        delta = (datetime(*a[:5])-datetime(*b[:5])).total_seconds()/60
        assert abs(delta) <= 1
        deltas[int(delta)] += 1
    return deltas

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prior-fixtures",type=Path,default=ROOT/"Tests/TemporalAstronomyTests/Fixtures")
    args = parser.parse_args()
    rows = rebuild()
    raw = (R/"events.json").read_bytes()
    assert len(raw) == M["bytes"] == 56551
    assert sha256(raw).hexdigest() == M["sha256"]
    assert sha256((R/"manifest.json").read_bytes()).hexdigest() == "73951447c9116a68120e54b9144fc562c567f4a7a183ee5a30cfff7408687a4e"
    assert json.loads(raw) == {"schemaVersion":1,"events":rows}
    assert [M["firstYear"],M["lastYear"]] == [2001,2050]
    assert len(set(map(tuple,rows))) == M["eventCount"] == 2774
    counts = Counter(r[5] for r in rows)
    assert counts == {0:618,1:619,2:619,3:618,4:50,5:50,6:50,7:50,8:50,9:50}
    lunar = [r for r in rows if r[5]<4]
    for a,b in zip(lunar,lunar[1:]):
        assert (a[5]+1)%4 == b[5]
        assert timedelta(days=4) < datetime(*b[:5])-datetime(*a[:5]) < timedelta(days=10)
    for y in YEARS:
        annual = [r for r in rows if r[0]==y]
        assert len(annual) in (55,56)
        assert [r[5] for r in annual if r[5]>=4] == list(range(4,10))
        assert [r[1] for r in annual if r[5]>=4] == [1,3,6,7,9,12]
    edge = M["edgeWitness"]
    # Reviewed published adjacent-year facts, not extrapolated orbital positions.
    assert edge["lastReportedEvent"] == "2000-12-25 17:22"
    assert edge["firstReportedEvent"] == "2051-01-03 05:32"
    assert datetime(2001,1,1)-datetime.fromisoformat(edge["lastReportedEvent"]) > timedelta(days=1)
    assert datetime.fromisoformat(edge["firstReportedEvent"])-datetime(2051,1,1) > timedelta(days=1)
    delta25 = crosscheck(rows,2025,W)
    delta26 = crosscheck(rows,2026,args.prior_fixtures)
    assert delta25 == {0:48,1:7} and delta26 == {0:38,1:18}
    print(json.dumps({"status":"PASS","years":len(YEARS),"events":len(rows),
         "bytes":len(raw),"sha256":M["sha256"],"counts":counts,
         "USNO_delta_minutes":{"2025":delta25,"2026":delta26},"runtime_network":False},sort_keys=True))

if __name__ == "__main__":
    main()
