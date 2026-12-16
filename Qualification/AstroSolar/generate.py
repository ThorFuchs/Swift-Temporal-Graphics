#!/usr/bin/env python3
"""Qualification-only solar ingress producer. No Python packages in Swift runtime."""
import argparse, base64, gzip, hashlib, importlib.metadata as md, json, warnings
from datetime import datetime, timedelta, timezone
from pathlib import Path
import numpy as np
from astropy.coordinates import get_sun, GeocentricTrueEcliptic, PrecessedGeocentric
from astropy.time import Time
from astropy.utils import iers
from astropy.utils.data import get_pkg_data_contents
from erfa import ErfaWarning
import swisseph as swe

iers.conf.auto_download = False
warnings.filterwarnings("ignore", category=ErfaWarning) # future nominal UTC freezes known leap seconds
START = datetime(2000,12,1,tzinfo=timezone.utc)
LOW = datetime(2001,1,1,tzinfo=timezone.utc)
HIGH = datetime(2051,1,1,tzinfo=timezone.utc)
END = datetime(2051,2,1,tzinfo=timezone.utc)
IAU = ["Ari","Tau","Gem","Cnc","Leo","Vir","Lib","Sco","Oph","Sgr","Cap","Aqr","Psc"]
# Roman (1987) boundary table in Astropy's data distribution, B1875.
BOUNDARY = np.loadtxt(get_pkg_data_contents("data/constellation_data_roman87.dat",
    package="astropy.coordinates", encoding="ascii").splitlines(),
    dtype=[("lo",float),("hi",float),("dec",float),("label","U3")])

def times(s):
    return Time(np.asarray(s,dtype=float),format="unix",scale="utc")

def tropical(s):
    t = times(s)
    lon = get_sun(t).transform_to(GeocentricTrueEcliptic(equinox=t,obstime=t)).lon.degree
    return (np.asarray(lon)%360//30).astype(int)

def constellation(s):
    t = times(s)
    p = get_sun(t).transform_to(PrecessedGeocentric(equinox=Time("B1875"),obstime=t))
    ra, dec = np.asarray(p.ra.hour), np.asarray(p.dec.degree)
    result = np.full(ra.shape,"",dtype="U3")
    for row in BOUNDARY:
        mask = (result=="") & (ra>=row["lo"]) & (ra<row["hi"]) & (dec>=row["dec"])
        result[mask]=row["label"]
    assert np.all(result!="")
    if set(result.tolist())-set(IAU):
        raise ValueError(f"Unexpected solar path: {set(result.tolist())-set(IAU)}")
    return np.array([IAU.index(x) for x in result],dtype=int)

def swiss(s, mode=None):
    if mode is not None:
        swe.set_sid_mode(mode)
    flags = swe.FLG_MOSEPH | (swe.FLG_SIDEREAL if mode is not None else 0)
    # calc() consumes TT/ET; nominal UTC input comes from the same frozen leap table as Astropy.
    out=[]
    for jd in times(s).tt.jd:
        xx, returned = swe.calc(float(jd),swe.SUN,flags)
        assert returned & swe.FLG_MOSEPH
        if mode is not None:
            assert returned & swe.FLG_SIDEREAL
        out.append(int(xx[0]%360//30))
    return np.array(out)

def crossings(classifier, n, grid):
    vals=classifier(grid)
    changed=np.flatnonzero(vals[1:]!=vals[:-1])
    before, after=vals[changed], vals[changed+1]
    assert np.all((before+1)%n==after), (before,after)
    lo, hi=grid[changed].copy(),grid[changed+1].copy()
    while np.max(hi-lo)>0.25:
        mid=(lo+hi)/2
        v=classifier(mid)
        assert np.all((v==before)|(v==after))
        lower=v==before
        lo=np.where(lower,mid,lo); hi=np.where(lower,hi,mid)
    # Confirm independent bracketing at minute labels; use nearest minute and retain
    # sub-second brackets as generation evidence, not an asserted physical error bound.
    rows=[]
    for l,h,target in zip(lo,hi,after):
        point=(l+h)/2
        minute=int(point/60+0.5)*60
        d=datetime.fromtimestamp(minute,timezone.utc)
        rows.append(([d.year,d.month,d.day,d.hour,d.minute,int(target)], float(l),float(h)))
    prev=[x for x in rows if x[0][0]<2001]
    inside=[x for x in rows if 2001<=x[0][0]<=2050]
    following=[x for x in rows if x[0][0]>2050]
    assert prev and following
    for y in range(2001,2051):
        assert len([r for r,l,h in inside if r[0]==y])==n,(n,y)
    return [prev[-1]]+inside+[following[0]]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--emit",action="store_true")
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    # Daily scanning plus an independent half-day offset scan rules out missed
    # short visits in the sampled model; solar path has multi-day residence.
    grid=np.arange(START.timestamp(),END.timestamp()+1,86400.0)
    grid2=np.arange(START.timestamp()+43200,END.timestamp(),86400.0)
    classifiers=[("iau",constellation,13),("tropical",tropical,12),
                 ("sidereal-fagan-bradley",lambda s:swiss(s,0),12),
                 ("sidereal-lahiri",lambda s:swiss(s,1),12)]
    assert swe.get_ayanamsa_name(0).lower().startswith("fagan")
    assert swe.get_ayanamsa_name(1).lower().startswith("lahiri")
    series={}
    evidence={}
    for name, f, n in classifiers:
        a=crossings(f,n,grid)
        b=crossings(f,n,grid2)
        assert len(a)==len(b)
        for (r,l,h),(r2,l2,h2) in zip(a,b):
            assert r==r2 and abs((l+h)-(l2+h2))<1.0,(name,r,r2)
        series[name]=[x[0] for x in a]
        evidence[name]={"rows":len(a),"maximumBracketSeconds":max(h-l for _,l,h in a),
                        "dualScanAgreement":True}
        print("SERIES",name,evidence[name],flush=True)
    # Separate provider (Swiss Moshier) comparison for all 600 tropical entries.
    other=crossings(swiss,12,grid)
    def stamp(row):
        return datetime(*row[:5],tzinfo=timezone.utc).timestamp()
    deltas=[]
    for a,b in zip(series["tropical"],[x[0] for x in other]):
        assert a[-1]==b[-1]
        deltas.append(abs(stamp(a)-stamp(b))/60)
    assert max(deltas)<=3, max(deltas)
    evidence["tropicalSwissComparison"]={"count":len(deltas)-2,"maxMinutesIncludingEdges":max(deltas)}
    out={"schemaVersion":1,"version":"solar-2001-2050-r1","timeLabel":"modelledUTCMinute",
         "firstYear":2001,"lastYear":2050,"iauOrder":IAU,"series":series}
    raw=(json.dumps(out,sort_keys=True,separators=(",",":"))+"\n").encode()
    file=args.out/"solar.json"
    file.write_bytes(raw)
    report={"versions":{m:md.version(m) for m in ["astropy","pyerfa","numpy","pyswisseph","astropy-iers-data"]},
            "swisseph":swe.version,"sha256":hashlib.sha256(raw).hexdigest(),
            "bytes":len(raw),"evidence":evidence}
    report_raw=(json.dumps(report,sort_keys=True,indent=2)+"\n").encode()
    (args.out/"generation-report.json").write_bytes(report_raw)
    print("REPORT",json.dumps(report,sort_keys=True),flush=True)
    if args.emit:
        for name,data in [("solar",raw),("report",report_raw)]:
            b64=base64.b64encode(gzip.compress(data,mtime=0)).decode()
            for i in range(0,len(b64),3000):
                print("SOLAR_CHUNK",name,i,b64[i:i+3000])

if __name__=="__main__":
    main()
