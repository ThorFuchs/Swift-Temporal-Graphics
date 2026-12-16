#!/usr/bin/env python3
"""Independent witness: computus, source-rule sets, baseline and collisions."""
import json
from datetime import date,timedelta
from pathlib import Path
root=Path(__file__).resolve().parents[2]/"Sources/TemporalCalendarPresets/Resources"
r1=root/"R1"; r2=root/"R2"
m=json.loads((r2/"manifest.json").read_text())
assert m["years"]==list(range(2024,2029))
assert m["revision"]=="observance-r2-2024-2028-v1"
extra=["at-national","ch-federal-only","ch-zh-cantonwide","it-national","se-national","no-national","dk-national","fi-national"]
assert m["presetIDs"]==json.loads((r1/"manifest.json").read_text())["presetIDs"]+extra
def easter(y):
    # Gregorian computus instead of generator's preselected date table.
    a=y%19;b,c=divmod(y,100);d,e=divmod(b,4)
    f=(b+8)//25;g=(b-f+1)//3
    h=(19*a+b-d-g+15)%30;i,k=divmod(c,4)
    l=(32+2*e+2*i-h-k)%7
    n=(a+11*h+22*l)//451
    month,day=divmod(h+l-7*n+114,31)
    return date(y,month,day+1)
# Short date tokens from independently reviewed calendar rules, not generator imports.
rules={
"at-national":("01-01 01-06 05-01 08-15 10-26 11-01 12-08 12-25 12-26",[1,39,50,60]),
"ch-federal-only":("08-01",[]),
"ch-zh-cantonwide":("01-01 05-01 08-01 12-25 12-26",[-2,1,39,50]),
"it-national":("01-01 01-06 04-25 05-01 06-02 08-15 11-01 12-08 12-25 12-26",[0,1]),
"se-national":("01-01 01-06 05-01 06-06 12-25 12-26",[-2,0,1,39,49]),
"no-national":("01-01 05-01 05-17 12-25 12-26",[-3,-2,0,1,39,49,50]),
"dk-national":("01-01 12-25 12-26",[-3,-2,0,1,39,49,50]),
"fi-national":("01-01 01-06 05-01 12-06 12-25 12-26",[-2,0,1,39,49]),
}
def saturday(y,month,day):
    start=date(y,month,day)
    return next(start+timedelta(days=i) for i in range(7) if (start+timedelta(days=i)).isoweekday()==6)
total=0
for y in m["years"]:
    old=json.loads((r1/f"observances-{y}.json").read_text())
    new=json.loads((r2/f"observances-{y}.json").read_text())
    assert new["year"]==y and new["schemaVersion"]==2
    assert new["revision"]==m["revision"] and new["asOf"]==m["asOf"]
    assert new["presets"][:7]==old["presets"]
    assert [p["id"] for p in new["presets"]]==m["presetIDs"]
    total+=sum(len(p["events"]) for p in new["presets"])
    for p in new["presets"][7:]:
        id=p["id"]; events=p["events"]
        assert p["basis"]=="ruleProjection" and p["kind"]=="publicHoliday"
        assert p["source"]["url"].startswith("https://") and p["source"]["rightsURL"].startswith("https://")
        assert p["source"]["license"] and p["source"]["attribution"]
        assert len({e["id"] for e in events})==len(events)
        assert events==sorted(events,key=lambda e:(e["day"],e["id"]))
        assert all(e["occurrence"]=="onDate" and e["nominalDay"] is None for e in events)
        fixed,offsets=rules[id]
        expected=[date.fromisoformat(f"{y}-{s}") for s in fixed.split()]+[easter(y)+timedelta(days=n) for n in offsets]
        if id=="it-national" and y>=2026: expected.append(date(y,10,4))
        if id in ("se-national","fi-national"): expected += [saturday(y,6,20),saturday(y,10,31)]
        assert [e["day"] for e in events]==[d.isoformat() for d in sorted(expected)],(id,y)
        assert p["subdivisions"]==(["CH-ZH"] if id=="ch-zh-cantonwide" else [])
        assert p["coverage"]==("statewideOnly" if id=="ch-zh-cantonwide" else "nationalOnly")
        if id=="no-national" and y==2027:
            assert [e["id"] for e in events if e["day"]=="2027-05-17"]==["national-day","whit-monday"]
        if id=="it-national": assert any(e["id"]=="saint-francis" for e in events)==(y>=2026)
        if id=="dk-national": assert not any(e["id"] in {"great-prayer","constitution-day","christmas-eve"} for e in events)
assert total==769
print("OBSERVANCE_R2_PASS years=5 presets=15 slices=75 records=769 added=418")
