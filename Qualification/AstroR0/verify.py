#!/usr/bin/env python3
"""Offline independent check of transcribed USNO references and public IDs.
No network, no astronomical calculation, no claim of provider authenticity.
"""
import datetime as dt
import hashlib
import json
import pathlib
import re
from collections import Counter

root=pathlib.Path(__file__).resolve().parents[2]
fixtures=root/"Tests/TemporalAstronomyTests/Fixtures"
manifest=json.loads((fixtures/"usno-manifest.json").read_text())["fixtures"]
assert {x["kind"] for x in manifest}=={"lunarPhases","earthOrbit"}
assert len(manifest)==2
# Independent transcription of the HTML table, in phase-column format
# rather than the API's chronological representation. Blank Jan N/Q cells
# represent the preceding calendar year; May has a second Full Moon.
table=[
 ("-","-","01-03 10:03","01-10 15:48"),
 ("01-18 19:52","01-26 04:47","02-01 22:09","02-09 12:43"),
 ("02-17 12:01","02-24 12:27","03-03 11:38","03-11 09:38"),
 ("03-19 01:23","03-25 19:18","04-02 02:12","04-10 04:51"),
 ("04-17 11:52","04-24 02:32","05-01 17:23","05-09 21:10"),
 ("05-16 20:01","05-23 11:11","05-31 08:45","06-08 10:00"),
 ("06-15 02:54","06-21 21:55","06-29 23:56","07-07 19:29"),
 ("07-14 09:43","07-21 11:05","07-29 14:36","08-06 02:21"),
 ("08-12 17:37","08-20 02:46","08-28 04:18","09-04 07:51"),
 ("09-11 03:27","09-18 20:44","09-26 16:49","10-03 13:25"),
 ("10-10 15:50","10-18 16:12","10-26 04:12","11-01 20:28"),
 ("11-09 07:02","11-17 11:48","11-24 14:53","12-01 06:08"),
 ("12-09 00:52","12-17 05:42","12-24 01:28","12-30 18:59"),
]
phase_names=("New Moon","First Quarter","Full Moon","Last Quarter")
expected_moon=sorted((dt.datetime.fromisoformat("2026-"+v.replace(" ","T")),phase_names[i])
                     for row in table for i,v in enumerate(row) if v!="-")
expected_orbit=[(dt.datetime.fromisoformat("2026-"+v),kind) for v,kind in [
 ("01-03T17:15","Perihelion"),("03-20T14:46","Equinox"),("06-21T08:24","Solstice"),
 ("07-06T17:30","Aphelion"),("09-23T00:05","Equinox"),("12-21T20:50","Solstice")]]
assert len(expected_moon)==50 and len(expected_orbit)==6
for entry in manifest:
    raw=(fixtures/entry["file"]).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==entry["sha256"]
    assert entry["representation"]=="transcribedReferenceFixture"
    assert entry["reportedScale"]=="universalTimeUnspecified"
    assert entry["retrievedOn"]=="2026-12-16"
    data=json.loads(raw)
    assert data["year"]==entry["year"]==2026 and data["apiversion"]==entry["apiVersion"]=="4.0.1"
    if entry["kind"]=="lunarPhases":
        rows=data["phasedata"];field="phase";wanted=expected_moon
        assert data["numphases"]==50
    else:
        rows=data["data"];field="phenom";wanted=expected_orbit
        assert data["tz"]==0 and data["dst"] is False
    actual=[]
    for row in rows:
        h,m=map(int,row["time"].split(":"))
        actual.append((dt.datetime(row["year"],row["month"],row["day"],h,m),row[field]))
    assert actual==wanted,entry["kind"]
    assert all(a[0]<b[0] for a,b in zip(actual,actual[1:]))
    print(f"USNO_{entry['kind']}={len(actual)}/{len(wanted)} SHA256={entry['sha256']}")
registry=json.loads((fixtures/"sidereal-registry.json").read_text())
assert registry["referenceCommit"]=="e28c26536716e03c4530c93d08996e8d1fbb6a23"
assert registry["referenceHeaderBlob"]=="6c5baff92c64c64da6447c7b8044efe6ffd1480e"
assert registry["libraryVersion"]=="2.10.04"
assert registry["documentationVersion"]=="3.01.00"
entries=registry["entries"]
assert [e["id"] for e in entries]==list(range(47))
assert len({e["symbol"] for e in entries})==47
# Numeric identity cross-check to the pinned public interface.
assert entries[0]["symbol"]=="SE_SIDM_FAGAN_BRADLEY"
assert entries[1]["symbol"]=="SE_SIDM_LAHIRI"
assert entries[43]["symbol"]=="SE_SIDM_LAHIRI_1940"
assert entries[46]["symbol"]=="SE_SIDM_LAHIRI_ICRC"
swift=(root/"Sources/TemporalAstronomy/SiderealConvention.swift").read_text()
assert [(n,int(i)) for n,i in re.findall(r"^    case (\w+) = (\d+)$",swift,re.M)]==[(e["swiftCase"],e["id"]) for e in entries]
assert re.findall(r'^        "(SE_SIDM_[A-Z0-9_]+)"',swift,re.M)==[e["symbol"] for e in entries]
print("SIDEREAL_IDENTITIES=47/47")
# Standard IAU abbreviations, independently enumerated from IAU reference.
iau="And Ant Aps Aqr Aql Ara Ari Aur Boo Cae Cam Cnc CVn CMa CMi Cap Car Cas Cen Cep Cet Cha Cir Col Com CrA CrB Crv Crt Cru Cyg Del Dor Dra Equ Eri For Gem Gru Her Hor Hya Hyi Ind Lac Leo LMi Lep Lib Lup Lyn Lyr Men Mic Mon Mus Nor Oct Oph Ori Pav Peg Per Phe Pic Psc PsA Pup Pyx Ret Sge Sgr Sco Scl Sct Ser Sex Tau Tel Tri TrA Tuc UMa UMi Vel Vir Vol Vul".split()
assert len(iau)==len(set(iau))==88
src=(root/"Sources/TemporalAstronomy/CelestialProjection.swift").read_text().split("public enum ZodiacSector")[0]
actual=re.findall(r'= "([A-Z][A-Za-z]{2})"',src)
assert sorted(actual)==sorted(iau)
print("IAU_IDENTITIES=88/88")
print("ASTRO_R0_REFERENCE_FIXTURES=PASS")
