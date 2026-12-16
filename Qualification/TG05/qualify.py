#!/usr/bin/env python3
"""Independent TG05 outline verifier. No Swift calls, browser or font fallback."""
import calendar, datetime, hashlib, json, math, pathlib, re, struct, sys, xml.etree.ElementTree as ET, zlib
from collections import Counter
ROOT = pathlib.Path(__file__).resolve().parents[2]
A0 = ROOT / "Atlas/A0"
TOKENS = json.loads((ROOT / "Design/Tokens/atlas-tokens.json").read_text())
FONTDIR = ROOT / "Sources/TemporalSVG/Fonts"
FONTS = json.loads((FONTDIR / "font-lock.json").read_text())["faces"]
NS = "{http://www.w3.org/2000/svg}"
EPS = 1e-4
def need(test, message):
    if not test: raise AssertionError(message)
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def near(a,b): return abs(a-b) <= EPS
def inside(box,outer):
    x,y,w,h = box; a,b,c,d = outer
    return w>=0 and h>=0 and x>=a-EPS and y>=b-EPS and x+w<=a+c+EPS and y+h<=b+d+EPS
def nums(s): return list(map(float,s.split()))
def lum(hexcolor):
    c = [int(hexcolor[i:i+2],16)/255 for i in (1,3,5)]
    return sum(k*(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x,k in zip(c,(.2126,.7152,.0722)))
def contrast(a,b):
    lo,hi=sorted([lum(a),lum(b)])
    return (hi+.05)/(lo+.05)
def path_bounds(data):
    # Independent exact extrema for the absolute M/L/Q/C/Z subset emitted
    # by the native exporter (including quadratic TrueType curves).
    tokens = re.findall(r"[MLQCZ]|[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?",data)
    need(re.sub(r"\s+","",data)=="".join(tokens),"unparsed path")
    coords=[]; current=None; start=None; i=0
    def add(p): coords.append(p)
    def eval_curve(p,t):
        work=list(p)
        while len(work)>1: work=[(1-t)*a+t*b for a,b in zip(work,work[1:])]
        return work[0]
    def roots(p):
        if len(p)==3:
            d=p[0]-2*p[1]+p[2]
            return [(p[0]-p[1])/d] if abs(d)>1e-14 else []
        if len(p)==4:
            a=-p[0]+3*p[1]-3*p[2]+p[3]; b=2*(p[0]-2*p[1]+p[2]); c=p[1]-p[0]
            if abs(a)<1e-14: return [-c/b] if abs(b)>1e-14 else []
            disc=b*b-4*a*c
            return [(-b-math.sqrt(disc))/(2*a),(-b+math.sqrt(disc))/(2*a)] if disc>=0 else []
        return []
    while i<len(tokens):
        op=tokens[i]; i+=1
        need(op in "MLQCZ" and len(op)==1,"path opcode")
        if op=="Z":
            need(start is not None,"close without move")
            add(start); current=start; continue
        n={"M":2,"L":2,"Q":4,"C":6}[op]
        values=[float(v) for v in tokens[i:i+n]]; i+=n
        need(len(values)==n and all(math.isfinite(v) for v in values),"invalid path coordinates")
        p=list(zip(values[::2],values[1::2]))
        if op=="M": current=start=p[0]; add(current); continue
        need(current is not None,"path missing move")
        curve=[current]+p
        add(current); add(p[-1])
        for axis in (0,1):
            for t in roots([pt[axis] for pt in curve]):
                if 0<t<1: add(tuple(eval_curve([pt[k] for pt in curve],t) for k in (0,1)))
        current=p[-1]
    need(bool(coords),"empty path")
    xs=[p[0] for p in coords]; ys=[p[1] for p in coords]
    return min(xs),min(ys),max(xs),max(ys)

def verify_fonts():
    for item in FONTS.values():
        p=FONTDIR/item["file"]
        need(p.stat().st_size==item["bytes"] and sha(p)==item["sha256"],"font identity mismatch")
    print("FONT_LOCK=2/2")

def qualify(directory):
    verify_fonts()
    d=pathlib.Path(directory)
    man=json.loads((d/"manifest.json").read_text()); entries=man["entries"]
    expected={f"{p}-{m}-{t}" for t in TOKENS["themes"] for p,modes in [("grid",("structure","highlight","annotation")),("folio",("structure","highlight","annotation","content"))] for m in modes}
    expected|={"edge-four-rows","edge-six-rows","edge-leap-year","edge-sunday-first","edge-german-print"}
    need(len(entries)==40 and {e["id"] for e in entries}==expected,"specimen census")
    need({p.stem for p in (d/"SVG").glob("*.svg")}==expected,"SVG file census")
    font_hashes={v["postScriptName"]:v["sha256"] for v in FONTS.values()}
    a0_by_name={e["id"]:e for e in json.loads((A0/"manifest.json").read_text())["entries"]}
    a0_pairs=[]; geometry={}; total_anchors=0; total_paths=0; contrasts=[]; hashes={}
    selected={7,8,9,16,24,25,26}; body={4:["Museum"],9:["Book fair"],16:["Exhibition","opening"],24:["Winter","concert"],25:["Family"],26:["Walk"]}
    annotations={4:["accent"],9:["accent"],16:["accent","warm","secondary"],24:["accent"],25:["accent"],26:["accent"]}
    for e in entries:
        name=e["id"]; theme=TOKENS["themes"][e["theme"]]; f=TOKENS["foundation"]; w,h=e["width"],e["height"]
        if not name.startswith("edge-"):
            profile,mode,color=name.split("-")
            need((e["profile"],e["mode"],e["theme"],e["year"],e["month"],w,h)==("calendar.month-"+profile,mode,color,2026,12,800,480 if profile=="grid" else 590),"incorrect primary request")
        else:
            edge={"edge-four-rows":(2021,2,4,28),"edge-six-rows":(2020,8,6,31),"edge-leap-year":(2024,2,5,29),"edge-sunday-first":(2026,12,5,31),"edge-german-print":(2026,12,5,31)}
            need((e["year"],e["month"],e["rows"],e["days"])==edge[name],"incorrect edge request")
        weeks=calendar.Calendar(firstweekday=0 if e["firstWeekday"]=="monday" else 6).monthdayscalendar(e["year"],e["month"])
        flat=[x for week in weeks for x in week]
        need(len(weeks)==e["rows"] and sum(bool(x) for x in flat)==e["days"],name+" date projection")
        expected_dates={datetime.date(e["year"],e["month"],x).isoformat():i for i,x in enumerate(flat) if x}
        margin=f["layout"]["margin"]; top=margin+f["layout"]["header"]; cw=(w-2*margin)/7; ch=(h-top-f["layout"]["footer"])/len(weeks)
        def cell(date): 
            i=expected_dates[date]; return margin+(i%7)*cw,top+(i//7)*ch,cw,ch
        path=d/"SVG"/(name+".svg"); hashes[name]=sha(path); root=ET.parse(path).getroot()
        need(root.tag==NS+"svg" and nums(root.attrib["viewBox"])==[0,0,w,h],name+" viewport")
        need(float(root.attrib["width"])==w and float(root.attrib["height"])==h,name+" intrinsic viewport")
        daylabels={}; contents={}; marks={}; roles=Counter(); ranges=[]
        for el in root:
            tag=el.tag.removeprefix(NS); a=el.attrib
            need(tag in ("title","rect","circle","polygon","path"),name+" foreign or font-dependent element")
            need(not any(k.startswith("on") or "href" in k.lower() for k in a),name+" active markup")
            if tag=="title": continue
            role=a["data-role"]; roles[role]+=1; date=a.get("data-date")
            if date: need(date in expected_dates,name+" phantom date")
            fill=a.get("fill")
            if fill not in (None,"none"): need(fill in theme.values(),name+" non-token paint")
            if tag=="path":
                font=a["data-font"]; need(font_hashes.get(font)==a["data-font-sha256"],name+" font provenance")
                size=float(a["data-font-size"]); need(size>=f["type"]["minimum"],name+" undersized text")
                x,y=nums(a["data-origin"]); need(a["transform"]==f"translate({a['data-origin'].split()[0]} {a['data-origin'].split()[1]}) scale(1 -1)",name+" outline transform")
                xmin,ymin,xmax,ymax=path_bounds(a["d"])
                real=(x+xmin,y-ymax,xmax-xmin,ymax-ymin)
                need(all(near(v,q) for v,q in zip(real,nums(a["data-ink-box"]))),name+" ink bounds mismatch")
                need(inside(real,(0,0,w,h)),name+" clipped glyph")
                if date: need(inside(real,cell(date)),name+" text outside anchor cell")
                elif role=="period-title": need(inside(real,(margin,margin,w-2*margin,f["layout"]["header"]-f["space"]["xl"])),name+" title region")
                elif role=="weekday-label": need(inside(real,(margin,top-f["space"]["xl"],w-2*margin,f["space"]["xl"])),name+" weekday region")
                else: need(False,name+" unadmitted unanchored text")
                bg=theme["accentSoft"] if date and e["mode"]=="highlight" and int(date[-2:]) in selected else theme["paper"]
                c=contrast(fill,bg); need(c>=4.5,name+" text contrast"); contrasts.append(c)
                if role=="day-number":
                    need(date not in daylabels and a["aria-label"]==str(int(date[-2:])),name+" date label identity")
                    daylabels[date]=(x,y,size)
                elif role=="content-body": contents.setdefault(int(date[-2:]),[]).append(a["aria-label"])
                total_paths+=1
            elif tag=="rect":
                box=tuple(float(a[k]) for k in ("x","y","width","height")); sw=float(a["stroke-width"])/2
                need(inside((box[0]-sw,box[1]-sw,box[2]+2*sw,box[3]+2*sw),(0,0,w,h)),name+" rect outside canvas")
                if date: need(inside(box,cell(date)),name+" rect outside cell")
                if role=="highlightRange" or role=="highlight-range": ranges.append(box)
            elif tag=="circle":
                x,y,r=map(float,(a["cx"],a["cy"],a["r"]))
                need(inside((x-r,y-r,2*r,2*r),cell(date)),name+" circle outside cell")
                marks.setdefault(int(date[-2:]),[]).append(a["aria-label"])
                need(contrast(fill,theme["paper"])>=3,name+" marker contrast")
            else:
                points=[tuple(map(float,p.split(","))) for p in a["points"].split()]
                need(len(points) in (4,12),name+" annotation shape")
                need(all(inside((x,y,0,0),cell(date)) for x,y in points),name+" polygon outside cell")
                marks.setdefault(int(date[-2:]),[]).append(a["aria-label"])
                need(contrast(fill,theme["paper"])>=3,name+" marker contrast")
        need(set(daylabels)==set(expected_dates),name+" missing/duplicate days")
        need(roles["weekday-label"]==7 and roles["period-title"]==1,name+" heading census")
        need(roles["highlight-single"]==(1 if e["mode"]=="highlight" else 0),name+" selection")
        need(len(ranges)==(2 if e["mode"]=="highlight" else 0),name+" range segment census")
        if ranges:
            for box,start,end in zip(ranges,(7,24),(9,26)):
                a=cell(datetime.date(2026,12,start).isoformat()); b=cell(datetime.date(2026,12,end).isoformat())
                inset=f["space"]["xs"]/2
                want=(a[0]+inset,a[1]+inset,b[0]+b[2]-a[0]-2*inset,a[3]-2*inset)
                need(all(near(x,y) for x,y in zip(box,want)),name+" range projection")
        need(marks==(annotations if e["mode"]=="annotation" else {}),name+" ordered annotation meaning")
        need(contents==(body if e["mode"]=="content" else {}),name+" content meaning")
        if not name.startswith("edge-"):
            baseline=geometry.setdefault(e["profile"],daylabels)
            need(daylabels==baseline,name+" mode/theme day geometry drift")
            ref=None
            if name=="grid-structure-editorial": ref="calendar-month-grid"
            elif name.startswith("grid-highlight-"): ref="calendar-month-grid-highlight-"+e["theme"]
            elif name=="grid-annotation-editorial": ref="calendar-month-grid-annotation"
            elif name=="folio-content-editorial": ref="calendar-month-folio"
            if ref:
                original=ET.parse(A0/a0_by_name[ref]["file"]).getroot()
                anchors={a.get("data-date") for a in original.iter() if a.get("data-date")}
                need(anchors==set(daylabels) and nums(original.attrib["viewBox"])==[0,0,w,h],name+" A0 semantic/reference-size parity")
                a0_pairs.append(ref)
        total_anchors+=len(daylabels)
    report={"revision":"TG05-R0","native_svg":len(entries),"date_anchors":total_anchors,"outlined_labels":total_paths,
            "a0_semantic_and_viewport_pairs":len(a0_pairs),"min_text_contrast":min(contrasts),"font_lock":"2/2",
            "visual_review":"PENDING","svg_sha256":hashes}
    (d/"qualification.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:v for k,v in report.items() if k!="svg_sha256"},sort_keys=True))

def raster(directory):
    # librsvg is independent of the CoreText shaping/export backend. Parse
    # real PNG headers and a single PDF media box; manual visual review remains.
    d=pathlib.Path(directory); entries=json.loads((d/"manifest.json").read_text())["entries"]
    for e in entries:
        p=d/"PNG"/(e["id"]+".png"); raw=p.read_bytes()
        need(raw[:8]==b"\x89PNG\r\n\x1a\n" and raw[12:16]==b"IHDR","PNG header")
        w,h=struct.unpack(">II",raw[16:24])
        need(abs(w-e["width"])<=1 and abs(h-e["height"])<=1 and len(raw)>1000,"PNG dimension or unexpectedly tiny image")
    pdf=(d/"edge-german-print.pdf").read_bytes()
    need(pdf.startswith(b"%PDF-"),"PDF header")
    media=json.loads((d/"pdf-media-box.json").read_text())
    need(media["page_count"]==1,"PDF page count")
    w,h=media["width_points"],media["height_points"]
    need(abs(w-841.8898)<0.2 and abs(h-595.2756)<0.2,"PDF physical size")
    report={"raster_png":len(entries),"print_pdf_page_points":[w,h],"physical_mapping":"96 design units per inch; 72 PDF points per inch","visual_review":"PENDING"}
    (d/"raster-qualification.json").write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,sort_keys=True))

if __name__=="__main__":
    if len(sys.argv)==2 and sys.argv[1]=="--fonts": verify_fonts()
    elif len(sys.argv)==2: qualify(sys.argv[1])
    elif len(sys.argv)==3 and sys.argv[1]=="--raster": raster(sys.argv[2])
    else: raise SystemExit("qualify.py --fonts | DIRECTORY | --raster DIRECTORY")
