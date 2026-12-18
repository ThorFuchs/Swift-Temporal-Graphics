#!/usr/bin/env python3
"""Qualification-only reproducible subset of DejaVu Sans 2.37, no icon artwork."""
import argparse, hashlib, json
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
SCALARS=sorted(set(range(0x2648,0x2654))|{0x25cf,0x25d0,0x25cb,0x25d1})
p=argparse.ArgumentParser()
p.add_argument("source",type=Path);p.add_argument("output",type=Path)
a=p.parse_args()
f=TTFont(a.source,recalcTimestamp=False)
assert f["name"].getDebugName(5)=="Version 2.37"
assert set(SCALARS)<=set(f.getBestCmap())
orig=a.source.read_bytes()
license_text=f["name"].getDebugName(13)
assert "Bitstream" in license_text and "Arev" in license_text
options=subset.Options()
options.layout_features=[]
options.name_IDs=["*"]
options.name_legacy=True
options.name_languages=["*"]
options.recalc_timestamp=False
options.hinting=False
s=subset.Subsetter(options=options)
s.populate(unicodes=SCALARS)
s.subset(f)
rename={1:"Temporal Astro Symbols",2:"Regular",3:"Temporal Astro Symbols 2.37 subset R2",4:"Temporal Astro Symbols Regular",6:"TemporalAstroSymbols-Regular",16:"Temporal Astro Symbols",17:"Regular",21:"Temporal Astro Symbols",22:"Regular"}
for n in f["name"].names:
    if n.nameID in rename:
        n.string=rename[n.nameID].encode(n.getEncoding())
f["head"].modified=f["head"].created
a.output.mkdir(exist_ok=True,parents=True)
font=a.output/"TemporalAstroSymbols-Regular.ttf"
f.save(font)
raw=font.read_bytes()
(a.output/"TemporalAstroSymbols-LICENSE.txt").write_text(license_text+"\n",encoding="utf-8")
obj={"schemaVersion":1,"file":font.name,"postScriptName":"TemporalAstroSymbols-Regular","version":"DejaVu Sans 2.37 subset R2","sha256":hashlib.sha256(raw).hexdigest(),"bytes":len(raw),"sourceSHA256":hashlib.sha256(orig).hexdigest(),"scalars":[f"U+{x:04X}" for x in SCALARS],"subsetTool":"fontTools "+__import__("fontTools").__version__}
(a.output/"astro-symbol-lock.json").write_text(json.dumps(obj,sort_keys=True,indent=2)+"\n")
print(obj)
