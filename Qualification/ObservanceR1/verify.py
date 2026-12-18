#!/usr/bin/env python3
"""Independent civil-date/exception witness for the frozen R1 edition.
Published tables are transcribed facts, not raw HTTP archives.
"""
import json
from datetime import date, timedelta
from pathlib import Path
root=Path(__file__).resolve().parents[2]/"Sources/TemporalCalendarPresets/Resources"
r1=root/"R1"
m=json.loads((r1/"manifest.json").read_text())
assert m["years"]==list(range(2024,2029))
uk={"gb-england-wales":["01-01 03-29 04-01 05-06 05-27 08-26 12-25 12-26","01-01 04-18 04-21 05-05 05-26 08-25 12-25 12-26","01-01 04-03 04-06 05-04 05-25 08-31 12-25 12-28","01-01 03-26 03-29 05-03 05-31 08-30 12-27 12-28","01-03 04-14 04-17 05-01 05-29 08-28 12-25 12-26"],"gb-scotland":["01-01 01-02 03-29 05-06 05-27 08-05 12-02 12-25 12-26","01-01 01-02 04-18 05-05 05-26 08-04 12-01 12-25 12-26","01-01 01-02 04-03 05-04 05-25 06-15 08-03 11-30 12-25 12-28","01-01 01-04 03-26 05-03 05-31 08-02 11-30 12-27 12-28","01-03 01-04 04-14 05-01 05-29 08-07 11-30 12-25 12-26"],"gb-northern-ireland":["01-01 03-18 03-29 04-01 05-06 05-27 07-12 08-26 12-25 12-26","01-01 03-17 04-18 04-21 05-05 05-26 07-14 08-25 12-25 12-26","01-01 03-17 04-03 04-06 05-04 05-25 07-13 08-31 12-25 12-28","01-01 03-17 03-26 03-29 05-03 05-31 07-12 08-30 12-27 12-28","01-03 03-17 04-14 04-17 05-01 05-29 07-12 08-28 12-25 12-26"]}
us=["01-01 01-15 02-19 05-27 06-19 07-04 09-02 10-14 11-11 11-28 12-25","01-01 01-20 02-17 05-26 06-19 07-04 09-01 10-13 11-11 11-27 12-25","01-01 01-19 02-16 05-25 06-19 07-03 09-07 10-12 11-11 11-26 12-25","01-01 01-18 02-15 05-31 06-18 07-05 09-06 10-11 11-11 11-25 12-24 12-31","01-17 02-21 05-29 06-19 07-04 09-04 10-09 11-10 11-23 12-25"]
def easter(y):
    # Gregorian computus; independent of the manually sourced Easter dates.
    a=y%19;b,c=divmod(y,100);d,e=divmod(b,4)
    f=(b+8)//25;g=(b-f+1)//3
    h=(19*a+b-d-g+15)%30;i,k=divmod(c,4)
    l=(32+2*e+2*i-h-k)%7
    n=(a+11*h+22*l)//451
    month,day=divmod(h+l-7*n+114,31)
    return date(y,month,day+1)
def expected(y,fixed,offsets):
    return sorted([date.fromisoformat(f"{y}-{d}").isoformat() for d in fixed]+[(easter(y)+timedelta(days=n)).isoformat() for n in offsets])
total=0
for j,y in enumerate(m["years"]):
    o=json.loads((r1/f"observances-{y}.json").read_text())
    assert o["schemaVersion"]==2 and o["year"]==y
    assert o["revision"]==m["revision"] and o["asOf"]==m["asOf"]
    assert [p["id"] for p in o["presets"]]==m["presetIDs"]
    packs={p["id"]:p for p in o["presets"]}
    for p in packs.values():
        events=p["events"]
        assert len({e["id"] for e in events})==len(events)
        assert events==sorted(events,key=lambda e:(e["day"],e["id"]))
        assert all(date.fromisoformat(e["day"]).year==y for e in events)
        assert all((e["nominalDay"] is not None)==(e["occurrence"]=="substitute") for e in events)
        assert all(e["nominalDay"]!=e["day"] for e in events)
        assert p["source"]["attribution"] and p["source"]["rightsURL"]
        total+=len(events)
    for k in uk:
        assert [e["day"][5:] for e in packs[k]["events"]]==uk[k][j].split()
        assert packs[k]["basis"]=="publishedSchedule"
    assert [e["day"][5:] for e in packs["us-federal-regular"]["events"]]==us[j].split()
    fixed=["01-01","05-01","10-03","12-25","12-26"]
    for k,extra,offsets in [("de-national",[],[-2,1,39,50]),("de-by-statewide",["01-06","11-01"],[-2,1,39,50,60])]:
        assert [e["day"] for e in packs[k]["events"]]==expected(y,fixed+extra,offsets)
        assert packs[k]["basis"]=="ruleProjection"
    assert [e["day"] for e in packs["fr-national"]["events"]]==expected(y,["01-01","05-01","05-08","07-14","08-15","11-01","11-11","12-25"],[1,39,50])
    assert packs["fr-national"]["basis"]=="ruleProjection"
    assert all(e["nominalDay"] is None for k in ["de-national","de-by-statewide","fr-national"] for e in packs[k]["events"])
    if y==2027:
        old=json.loads((root/"observances-2027.json").read_text())
        for p in old["presets"]: assert p["events"]==packs[p["id"]]["events"]
        assert any(e["day"]=="2027-12-31" and e["nominalDay"]=="2028-01-01" for e in packs["us-federal-regular"]["events"])
    if y==2026: assert any(e["id"]=="world-cup-2026" and e["day"]=="2026-06-15" for e in packs["gb-scotland"]["events"])
assert total==351
print("OBSERVANCE_R1_PASS years=5 presets=7 slices=35 records=351")
