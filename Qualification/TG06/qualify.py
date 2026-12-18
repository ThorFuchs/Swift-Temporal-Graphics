#!/usr/bin/env python3
"""Independent calendar, outline, placement and raster qualification of TG06.

The fixture contract below is fixed independently of the Swift manifest.
Uses Python calendar/date arithmetic, A0 tokens and the TG05 Bezier verifier.
"""
import calendar, datetime as dt, json, math, pathlib, struct, sys
import xml.etree.ElementTree as ET
from collections import Counter
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"Qualification/TG05"))
from qualify import TOKENS,FONTS,NS,need,near,inside,nums,contrast,path_bounds,verify_fonts,sha

PROFILES={"multi-month":(2026,11,3),"quarter":(2026,10,3),
          "half-year":(2026,7,6),"year":(2024,1,12)}
MODES=("structure","highlight","annotation")
EXPECTED={f"{p}-{m}-{t}":(p,m,t,*v,"en_US","monday")
          for p,v in PROFILES.items() for m in MODES for t in TOKENS["themes"]}
EXPECTED.update({"edge-sunday-first":("year","structure","botanical",2021,1,12,"de_DE","sunday"),
                 "edge-two-months":("multi-month","annotation","modernist",2020,8,2,"en_US","monday"),
                 "edge-five-months":("multi-month","highlight","midnight",2023,11,5,"en_US","monday")})
F=TOKENS["foundation"]; S=F["space"]; T=F["type"]; L=F["layout"]
def same_box(a,b):
    return len(a)==len(b) and all(near(x,y) for x,y in zip(a,b))
def rect(a):
    return tuple(float(a[k]) for k in ("x","y","width","height"))
def month_coords(y,m,n):
    return [(v//12,v%12+1) for v in range(y*12+m-1,y*12+m-1+n)]
def fmt(y,m): return f"{y:04d}-{m:02d}"

def qualify(directory):
    verify_fonts()
    d=pathlib.Path(directory)
    man=json.loads((d/"manifest.json").read_text())
    entries=man["entries"]
    need(man["revision"]=="TG06-R0","revision")
    need(len(entries)==len(EXPECTED) and {e["id"] for e in entries}==EXPECTED.keys(),"fixture census")
    need({p.stem for p in (d/"SVG").glob("*.svg")}==EXPECTED.keys(),"SVG census")
    geometry={}; total=labels=0; contrasts=[]; hashes={}
    for e in entries:
        name=e["id"]
        profile,mode,th,y,m,n,locale,first=EXPECTED[name]
        theme=TOKENS["themes"][th]
        need((e["profile"],e["mode"],e["theme"],e["startYear"],e["startMonth"],e["monthCount"],e["locale"],e["firstWeekday"])==
             ("calendar."+profile,mode,th,y,m,n,locale,first),name+" manifest")
        cols=min(3,n); rows=(n+cols-1)//cols
        w,h=900,{1:410,2:680,3:940,4:1200}[rows]
        need((e["width"],e["height"])==(w,h),name+" viewport")
        margin=L["margin"]; gap=S["lg"]; hh=T["title"]*1.5+gap
        fw=(w-2*margin-(cols-1)*gap)/cols
        fh=(h-margin-hh-L["footer"]-(rows-1)*gap)/rows
        titleh=T["period"]*1.5; weekdayh=T["weekday"]*1.5; offset=titleh+weekdayh+S["xs"]
        cw=fw/7; ch=(fh-offset)/6
        months=month_coords(y,m,n)
        regions={}; weekday_regions=[]; daycells={}; all_days=[]; slots=[]
        for i,(yy,mm) in enumerate(months):
            fx=margin+i%cols*(fw+gap); fy=margin+hh+i//cols*(fh+gap)
            month=fmt(yy,mm)
            regions[month]=(fx,fy,fw,titleh)
            weekday_regions += [(fx+c*cw,fy+titleh,cw,weekdayh) for c in range(7)]
            days=[dt.date(yy,mm,k) for k in range(1,calendar.monthrange(yy,mm)[1]+1)]
            start=(days[0].weekday()+(first=="sunday"))%7
            padded=[None]*start+days+[None]*(42-start-len(days)); cells=[]
            for j,day in enumerate(padded):
                cell=(fx+j%7*cw,fy+offset+j//7*ch,cw,ch)
                cells.append((day,cell))
                if day is not None: daycells[day.isoformat()]=cell; all_days.append(day)
            slots.append(cells)
        need(e["days"]==len(all_days),name+" day count")
        selected={all_days[10],all_days[-10]} if mode=="highlight" else set()
        seam=dt.date(y,m,calendar.monthrange(y,m)[1])
        ranges=[(all_days[0]-dt.timedelta(days=1),all_days[1]),
                (seam-dt.timedelta(days=1),seam+dt.timedelta(days=2)),
                (all_days[-2],all_days[-1]+dt.timedelta(days=1))] if mode=="highlight" else []
        ranged={day for day in all_days if any(a<=day<=b for a,b in ranges)}
        want_marks={all_days[0].isoformat():["accent"],all_days[10].isoformat():["accent","warm","secondary"],
                    all_days[-1].isoformat():["warm","secondary"]} if mode=="annotation" else {}
        want_ranges=[]
        for cells in slots:
            for row in range(6):
                col=0
                while col<7:
                    day,cell=cells[row*7+col]
                    if day not in ranged: col+=1; continue
                    a=col; col+=1
                    while col<7 and cells[row*7+col][0] in ranged: col+=1
                    x,z,_,_=cell; inset=S["xs"]/4
                    want_ranges.append((x+inset,z+inset,cw*(col-a)-2*inset,ch-2*inset))
        p=d/"SVG"/(name+".svg")
        hashes[name]=sha(p)
        root=ET.parse(p).getroot()
        need(root.tag==NS+"svg" and nums(root.attrib["viewBox"])==[0,0,w,h] and
             float(root.attrib["width"])==w and float(root.attrib["height"])==h,name+" SVG root")
        roles=Counter(); numbers={}; actual_months=[]; actual_ranges=[]; actual_singles=[]; marks={}
        all_rects=[]; marker_boxes={}; number_boxes={}
        for node in root:
            a=node.attrib; tag=node.tag.removeprefix(NS)
            if tag=="title": continue
            need(tag in ("rect","path","circle","polygon") and not list(node),name+" static primitive")
            need(not any(k.startswith("on") or "href" in k or k=="style" for k in a),name+" active attributes")
            role=a["data-role"]; roles[role]+=1; anchor=a.get("data-date")
            fill=a["fill"]
            if anchor is not None: need(anchor in daycells,name+" invalid civil anchor")
            if tag=="path":
                need(role in ("period-title","facet-title","weekday-label","day-number"),name+" path role")
                font=FONTS["serif"] if role in ("period-title","facet-title") and theme["fontDisplay"].startswith("Noto Serif") else FONTS["sans"]
                need(a["data-font"]==font["postScriptName"] and a["data-font-sha256"]==font["sha256"],name+" font identity")
                x,b=nums(a["data-origin"]); size=float(a["data-font-size"])
                lo,bot,hi,top=path_bounds(a["d"])
                real=(x+lo,b-top,hi-lo,top-bot)
                need(same_box(real,nums(a["data-ink-box"])) and inside(real,(0,0,w,h)),name+" actual path bounds")
                expected_transform=f"translate({a['data-origin']}) scale(1 -1)"
                need(a["transform"]==expected_transform,name+" transform")
                bg=theme["paper"]
                if role=="day-number":
                    need(anchor is not None and anchor not in numbers,name+" duplicate or missing anchor")
                    day=dt.date.fromisoformat(anchor); cell=daycells[anchor]
                    expected_color=theme["muted"] if day.weekday()>=5 else theme["ink"]
                    number=(cell[0]+S["xs"]/2,cell[1]+S["xs"]/2,cw-S["xs"],T["smallDay"]*1.5)
                    need(size==T["smallDay"] and a["aria-label"]==str(day.day) and fill==expected_color and inside(real,number),name+" day typography")
                    numbers[anchor]=(x,b,size); number_boxes[anchor]=real
                    if day in selected or day in ranged: bg=theme["accentSoft"]
                elif role=="facet-title":
                    month=a["data-month"]; actual_months.append(month)
                    need(anchor is None and month in regions and size==T["period"] and fill==theme["ink"] and inside(real,regions[month]),name+" facet heading")
                    if locale=="en_US":
                        yy,mm=map(int,month.split("-"))
                        expected=calendar.month_name[mm]+(f" {yy}" if months[0][0]!=months[-1][0] else "")
                        need(a["aria-label"]==expected,name+" month title")
                elif role=="weekday-label":
                    i=roles[role]-1
                    need(anchor is None and i<len(weekday_regions) and inside(real,weekday_regions[i]) and size==T["weekday"] and fill==theme["muted"],name+" weekday placement")
                    if locale=="en_US":
                        labels_order=("Mon","Tue","Wed","Thu","Fri","Sat","Sun")
                        need(a["aria-label"]==labels_order[(i-(first=="sunday"))%7],name+" weekday label")
                else:
                    need(anchor is None and size==T["title"] and fill==theme["ink"] and inside(real,(margin,margin,w-2*margin,T["title"]*1.5)),name+" heading")
                c=contrast(fill,bg); need(c>=4.5,name+" text contrast");contrasts.append(c);labels+=1
            elif tag=="rect":
                box=rect(a); sw=float(a["stroke-width"])/2
                need(inside((box[0]-sw,box[1]-sw,box[2]+2*sw,box[3]+2*sw),(0,0,w,h)),name+" rect bounds")
                if role=="surface":
                    need(same_box(box,(0,0,w,h)) and fill==theme["paper"],name+" paper")
                elif role=="cell-divider":
                    i=roles[role]-1
                    need(i<n,name+" extra divider")
                    yy,mm=months[i];fx,fy,_,_=regions[fmt(yy,mm)]
                    need(same_box(box,(fx,fy+offset-F["stroke"]["hairline"],fw,F["stroke"]["hairline"])) and fill==theme["rule"],name+" divider")
                elif role=="highlight-range":
                    actual_ranges.append(box)
                    need(anchor is None and fill==theme["accentSoft"] and a["stroke"]==theme["accent"],name+" range paint")
                elif role=="highlight-single":
                    need(anchor is not None and dt.date.fromisoformat(anchor) in selected,name+" single anchor")
                    x,z,_,_=daycells[anchor]; inset=S["xs"]/2
                    need(same_box(box,(x+inset,z+inset,cw-2*inset,ch-2*inset)) and fill==theme["accentSoft"] and a["stroke"]==theme["accent"],name+" single geometry")
                    actual_singles.append(anchor)
                else: need(False,name+" rectangle role")
            else:
                need(anchor in want_marks,name+" unexpected marker")
                mark=a["aria-label"]
                j=len(marks.setdefault(anchor,[])); marks[anchor].append(mark)
                need(j<len(want_marks[anchor]) and mark==want_marks[anchor][j],name+" marker order")
                x,z,_,_=daycells[anchor]; r=S["xs"]/2; count=len(want_marks[anchor])
                span=count*2*r+(count-1)*S["xs"]
                cx=x+(cw-span)/2+r+j*(2*r+S["xs"]); cy=z+ch-S["xs"]-r
                if mark=="accent":
                    need(tag=="circle" and role=="annotation-dot" and same_box(tuple(float(a[k]) for k in ("cx","cy","r")),(cx,cy,r)),name+" dot")
                else:
                    points=[tuple(map(float,q.split(","))) for q in a["points"].split()]
                    t=min(F["stroke"]["normal"],r/2)
                    local=[(0,-r),(r,0),(0,r),(-r,0)] if mark=="warm" else [(-t,-r),(t,-r),(t,-t),(r,-t),(r,t),(t,t),(t,r),(-t,r),(-t,t),(-r,t),(-r,-t),(-t,-t)]
                    need(tag=="polygon" and role=="annotation-glyph" and len(points)==len(local) and all(same_box(p,(cx+dx,cy+dy)) for p,(dx,dy) in zip(points,local)),name+" marker shape")
                need(fill==theme[mark] and contrast(fill,theme["paper"])>=3,name+" marker contrast")
                marker_boxes.setdefault(anchor,[]).append((cx-r,cy-r,2*r,2*r))
        need(list(numbers)==[day.isoformat() for day in all_days],name+" exact chronological coverage")
        need(actual_months==[fmt(*q) for q in months],name+" month identity")
        need(roles["weekday-label"]==7*n and roles["cell-divider"]==n and roles["period-title"]==roles["surface"]==1,name+" structure census")
        need(len(actual_ranges)==len(want_ranges) and all(same_box(a,b) for a,b in zip(actual_ranges,want_ranges)),name+" range projection")
        need(sorted(actual_singles)==sorted(day.isoformat() for day in selected),name+" single selection census")
        need(marks==want_marks,name+" marker census")
        for day,boxes in marker_boxes.items():
            nbox=number_boxes[day]
            need(all(inside(b,daycells[day]) and nbox[1]+nbox[3]<=b[1]+1e-4 for b in boxes),name+" marker/number separation")
        if not name.startswith("edge-"):
            base=geometry.setdefault(profile,numbers)
            need(base==numbers,name+" role geometry drift across theme or mode")
        total+=len(numbers)
    report={"revision":"TG06-R0","profiles":4,"native_svg":len(entries),"date_anchors":total,
            "outlined_labels":labels,"minimum_text_contrast":min(contrasts),"geometry_profiles":len(geometry),
            "visual_review":"PENDING","svg_sha256":hashes}
    (d/"qualification.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:v for k,v in report.items() if k!="svg_sha256"},sort_keys=True))

def raster(directory):
    d=pathlib.Path(directory)
    files=list((d/"PNG").glob("*.png"))
    entries=json.loads((d/"manifest.json").read_text())["entries"]
    need(len(files)==len(entries) and {p.stem for p in files}==EXPECTED.keys(),"PNG census")
    for e in entries:
        raw=(d/"PNG"/(e["id"]+".png")).read_bytes()
        need(raw[:8]==b"\x89PNG\r\n\x1a\n" and raw[12:16]==b"IHDR" and len(raw)>1000,"PNG signature")
        need(struct.unpack(">II",raw[16:24])==(e["width"],e["height"]),e["id"]+" PNG dimensions")
    print(f"FACET_RASTER_PNG={len(files)}/63")

if __name__=="__main__":
    if len(sys.argv)==2: qualify(sys.argv[1])
    elif len(sys.argv)==3 and sys.argv[1]=="--raster": raster(sys.argv[2])
    else: raise SystemExit("qualify.py DIRECTORY | --raster DIRECTORY")
