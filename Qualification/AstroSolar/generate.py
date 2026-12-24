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
from erfa import ErfaWarning, nut06a, p06e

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

# Published zero points: (reference epoch as TT Julian date, ayanamsha there in
# degrees, whether that value includes nutation). See Design/Astro-R1C-Solar-Ingress.md.
SIDEREAL = {
    # Fagan/Allen: mean longitude of the vernal point 335d57m28.64s at B1950.0.
    "sidereal-fagan-bradley": (2433282.42345905, 24+2/60+31.36/3600, False),
    # Indian Calendar Reform Committee, 1955: true longitude 23d15m00s of the
    # initial point on 21 March 1956, 0h.
    "sidereal-lahiri": (2435553.5, 23.25, True),
}

def precession(jd):
    # IAU 2006 general precession in longitude since J2000.0, in degrees.
    return np.degrees(p06e(jd,0.0)[12])

def nutation(jd):
    return np.degrees(nut06a(jd,0.0)[0])

def sidereal(s, name):
    epoch, value, includes_nutation = SIDEREAL[name]
    mean = value-(nutation(epoch) if includes_nutation else 0)
    t = times(s)
    jd = t.tt.jd
    lon = get_sun(t).transform_to(GeocentricTrueEcliptic(equinox=t,obstime=t)).lon.degree
    ayanamsha = mean+precession(jd)-precession(epoch)+nutation(jd)
    return ((np.asarray(lon)-ayanamsha)%360//30).astype(int)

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
                 ("sidereal-fagan-bradley",lambda s:sidereal(s,"sidereal-fagan-bradley"),12),
                 ("sidereal-lahiri",lambda s:sidereal(s,"sidereal-lahiri"),12)]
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
    out={"schemaVersion":1,"version":"solar-2001-2050-r2","timeLabel":"modelledUTCMinute",
         "firstYear":2001,"lastYear":2050,"iauOrder":IAU,"series":series}
    raw=(json.dumps(out,sort_keys=True,separators=(",",":"))+"\n").encode()
    file=args.out/"solar.json"
    file.write_bytes(raw)
    report={"versions":{m:md.version(m) for m in ["astropy","pyerfa","numpy","astropy-iers-data"]},
            "sha256":hashlib.sha256(raw).hexdigest(),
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
