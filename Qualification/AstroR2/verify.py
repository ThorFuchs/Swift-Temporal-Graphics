#!/usr/bin/env python3
"""Independent resource/outline/scene evidence, no platform font fallback."""
import argparse, hashlib, json, math, runpy
from pathlib import Path
import xml.etree.ElementTree as ET
P=Path(__file__).parent
ROOT=P.parents[1]
F=ROOT/"Sources/TemporalSVG/Fonts"
EXPECTED=set(range(0x2648,0x2654))|{0x25CB,0x25CF,0x25D0,0x25D1}
def font(fontdir, audit):
    lock=json.loads((fontdir/"astro-symbol-lock.json").read_bytes())
    raw=(fontdir/lock["file"]).read_bytes()
    assert len(raw)==lock["bytes"]==19132
    assert hashlib.sha256(raw).hexdigest()==lock["sha256"]=="1e2d277752718b3e378dd14cf3ecb56b4f0b3be26466d00f65530f2997c30c6e"
    mapped=runpy.run_path(str(audit))["mapped"]
    assert {int(x[2:],16) for x in lock["scalars"]}==EXPECTED
    assert all(mapped(raw,c) for c in EXPECTED)
    assert not mapped(raw,0x26ce)
    license_text=(fontdir/"TemporalAstroSymbols-LICENSE.txt").read_text()
    assert "Bitstream" in license_text and "Arev" in license_text
    return lock
def verify(d,lock):
    entries=json.loads((d/"manifest.json").read_bytes())
    assert len(entries)==14 and len({e["id"] for e in entries})==14
    assert {p.stem for p in (d/"SVG").glob("*.svg")}=={e["id"] for e in entries}
    refs={}
    for e in entries:
        x=ET.parse(d/"SVG"/(e["id"]+".svg")).getroot()
        w,h=float(x.attrib["width"]),float(x.attrib["height"])
        assert (w,h)==(e["width"],e["height"]) and x.attrib["role"]=="img"
        roles={}
        glyphs=[]
        for node in x:
            local=node.tag.split("}")[-1]
            if local=="title":continue
            assert local in {"path","rect"},local
            role=node.attrib["data-role"]
            roles.setdefault(role,[]).append(node)
            if local=="path":
                font=node.attrib["data-font"]
                assert font in {"NotoSans-Regular","NotoSerif-Regular","TemporalAstroSymbols-Regular"}
                x0,y0,iw,ih=map(float,node.attrib["data-ink-box"].split())
                assert all(math.isfinite(a) for a in [x0,y0,iw,ih])
                assert x0>=-1e-6 and y0>=-1e-6 and x0+iw<=w+1e-6 and y0+ih<=h+1e-6
                assert node.attrib["d"] and node.attrib["aria-label"]
                if role=="astro-event-glyph":
                    assert font=="TemporalAstroSymbols-Regular" and node.attrib["data-font-sha256"]==lock["sha256"]
                    assert len(node.attrib["aria-label"])==1 and ord(node.attrib["aria-label"]) in EXPECTED
                    glyphs.append(node)
                else:
                    assert font!="TemporalAstroSymbols-Regular"
            else:
                x0,y0,iw,ih=(float(node.attrib[k]) for k in ["x","y","width","height"])
                assert x0>=0 and y0>=0 and x0+iw<=w+1e-6 and y0+ih<=h+1e-6
        assert len(glyphs)==e["glyphs"]
        if e["kind"]=="annual":
            assert len(roles["astro-month-label"])==12 and len(roles["astro-track-heading"])==6
            assert len(roles.get("astro-event-label",[]))+len(roles.get("astro-event-date",[]))==e["events"]
        else:
            assert len(roles["astro-event-label"])==e["events"]==len(roles["astro-source-time"])
            assert len(roles["astro-event-date"])==2*e["events"]
        if e["id"].startswith("agenda-iau-"):
            assert any(n.attrib.get("aria-label","").endswith("Oph") for n in roles["astro-event-label"])
        refs[e["id"]]=hashlib.sha256((d/"SVG"/(e["id"]+".svg")).read_bytes()).hexdigest()
    print(json.dumps({"status":"PASS","specimens":len(entries),"hashes":refs},sort_keys=True))

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("directory",type=Path,nargs="?")
    parser.add_argument("--font-dir",type=Path,default=F)
    parser.add_argument("--audit",type=Path,default=ROOT/"Qualification/AstroUnicode/audit_fonts.py")
    a=parser.parse_args()
    lock=font(a.font_dir,a.audit)
    print("ASTRO_OUTLINE_FONT_CMAP=PASS 16/16")
    if a.directory: verify(a.directory,lock)
if __name__=="__main__":main()
