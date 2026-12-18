#!/usr/bin/env python3
"""Dependency-free release verification; no numerical engine at runtime or in normal CI."""
import argparse, hashlib, json
from datetime import datetime, timedelta, timezone
from collections import Counter
from pathlib import Path
from zoneinfo import ZoneInfo
P=Path(__file__).parent
ROOT=P.parents[1]
def dt(row):
    return datetime(*row[:5],tzinfo=timezone.utc)
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--prior",type=Path,default=ROOT/"Sources/TemporalAstronomy/Resources/CalendarCatalog/events.json")
    args=parser.parse_args()
    raw=(ROOT/"Sources/TemporalAstronomy/Resources/SolarCatalog/solar.json").read_bytes()
    report=json.loads((P/"generation-report.json").read_bytes())
    assert len(raw)==report["bytes"]==49123
    assert hashlib.sha256(raw).hexdigest()==report["sha256"]=="9264af6d594a31ad7da2333031aaf997369ac97ed1c118770bcfc83705f157ca"
    obj=json.loads(raw)
    assert obj["schemaVersion"]==1 and obj["version"]=="solar-2001-2050-r1"
    assert obj["timeLabel"]=="modelledUTCMinute" and [obj["firstYear"],obj["lastYear"]]==[2001,2050]
    assert obj["iauOrder"]==["Ari","Tau","Gem","Cnc","Leo","Vir","Lib","Sco","Oph","Sgr","Cap","Aqr","Psc"]
    data=obj["series"]
    assert set(data)=={"iau","tropical","sidereal-fagan-bradley","sidereal-lahiri"}
    for k,rows in data.items():
        n=13 if k=="iau" else 12
        assert len(rows)==n*50+2 and rows[0][0]==2000 and rows[-1][0]==2051
        assert dt(rows[0])<datetime(2000,12,30,tzinfo=timezone.utc)
        assert dt(rows[-1])>datetime(2051,1,2,tzinfo=timezone.utc)
        assert all(len(r)==6 and 0<=r[-1]<n for r in rows)
        for a,b in zip(rows,rows[1:]):
            assert (a[-1]+1)%n==b[-1]
            assert timedelta(days=5)<dt(b)-dt(a)<timedelta(days=50)
        counts=Counter(r[0] for r in rows)
        assert counts=={2000:1,2051:1,**{y:n for y in range(2001,2051)}}
        e=report["evidence"][k]
        assert e["rows"]==len(rows) and e["dualScanAgreement"] and e["maximumBracketSeconds"]<0.25
    assert report["evidence"]["tropicalSwissComparison"]=={"count":600,"maxMinutesIncludingEdges":1.0}
    witness=json.loads((P/"reference-2026.json").read_bytes())
    by=lambda k:{r[-1]:r for r in data[k] if r[0]==2026}
    tro=by("tropical"); iau=by("iau")
    belgian=[]
    for m,d,h,minute,code in witness["royalBelgianObservatory"]["rows"]:
        t=datetime(2026,m,d,h,minute,tzinfo=ZoneInfo("Europe/Brussels")).astimezone(timezone.utc)
        belgian.append(abs((dt(tro[code])-t).total_seconds())/60)
    assert belgian[-1]==60 and max(belgian[:-1])<=1
    iau_deltas=[]
    for m,d,h,minute,sec,end,code in witness["externalIAUComparison"]["rows"]:
        a=datetime(2026,m,d,h,minute,tzinfo=timezone.utc)+timedelta(seconds=sec)
        b=a+timedelta(seconds=end-sec)
        t=dt(iau[code])
        iau_deltas.append(max((a-t).total_seconds(),(t-b).total_seconds(),0))
    assert max(iau_deltas)<=60
    for name,key in [("lahiri","sidereal-lahiri"),("faganBradley","sidereal-fagan-bradley")]:
        w=witness["siderealProviderDayWindows"][name]
        t=dt(by(key)[w["target"]])
        assert datetime(2026,w["month"],w["beforeDay"],tzinfo=timezone.utc)<t<datetime(2026,w["month"],w["afterDay"],tzinfo=timezone.utc)
    base=json.loads(args.prior.read_bytes())["events"]
    seasons={(r[0],r[-1]):r for r in base if r[-1] in (5,6,8,9)}
    deltas=[]
    for r in data["tropical"][1:-1]:
        if r[-1]%3==0:
            s=seasons[r[0],{0:5,3:6,6:8,9:9}[r[-1]]]
            deltas.append(abs((dt(r)-dt(s)).total_seconds())/60)
    assert len(deltas)==200 and max(deltas)<=3
    print(json.dumps({"status":"PASS","admittedTransitions":2450,"edgeWitnesses":8,"bytes":len(raw),
          "royalBelgianObservatoryComparisons":len(belgian),"maxBelgianMinutes":max(belgian),"maxBelgianMinutesExcludingDecemberDiscrepancy":max(belgian[:-1]),
          "externalIAUComparisons":len(iau_deltas),"maxDistanceFromExternalBracketSeconds":max(iau_deltas),
          "R1BSeasonComparisons":len(deltas),"maxR1BMinutes":max(deltas),
          "siderealProviderDayWindowChecks":2},sort_keys=True))
if __name__=="__main__":
    main()
