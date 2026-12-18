#!/usr/bin/env python3
"""Independent TG07 civil-day/label/outline/paint and PNG qualification."""
import calendar, datetime as dt, json, pathlib, struct, sys
import xml.etree.ElementTree as ET
from collections import Counter
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"Qualification/TG05"))
from qualify import TOKENS,FONTS,NS,need,near,inside,nums,contrast,path_bounds,verify_fonts,sha
F=TOKENS["foundation"]; S=F["space"]; T=F["type"]; L=F["layout"]
profiles={"day-card":("structure","highlight","annotation"),"day-folio":("structure","highlight","annotation","content"),
          "week-strip":("structure","highlight","annotation"),"week-grid":("structure","highlight","annotation","content")}
d0=dt.date(2026,12,16);w0=dt.date.fromisocalendar(2026,51,1)
E={}
for p,modes in profiles.items():
    for m in modes:
        for t in TOKENS["themes"]:
            E[f"{p}-{m}-{t}"]=(p,m,t,"en_US","horizontal",d0 if p.startswith("day") else w0,None if p.startswith("day") else "2026-W51")
            if p=="week-strip": E[f"{p}-vertical-{m}-{t}"]=(p,m,t,"en_US","vertical",w0,"2026-W51")
E.update({
    "edge-leap-de":("day-folio","content","editorial","de_DE","horizontal",dt.date(2024,2,29),None),
    "edge-display-us":("week-strip","highlight","botanical","en_US","horizontal",dt.date(2026,12,27),None),
    "edge-iso53-gb":("week-grid","content","modernist","en_GB","horizontal",dt.date.fromisocalendar(2020,53,1),"2020-W53"),
    "edge-display-de":("week-strip","annotation","midnight","de_DE","horizontal",dt.date(2026,12,27),None),
    "edge-fr-grid":("week-grid","content","editorial","fr_FR","horizontal",dt.date(2024,2,26),None),
    "edge-leap-fr":("day-card","structure","monochrome","fr_FR","horizontal",dt.date(2024,2,29),None)
})
SIZES={"day-card":(480,440),"day-folio":(960,420),"week-strip":(1100,420),"week-grid":(1240,470)}
def eq(a,b): return len(a)==len(b) and all(near(x,y) for x,y in zip(a,b))
def rect(a): return tuple(float(a[k]) for k in ("x","y","width","height"))
def merged(a,b,k): return (a[0]+k,a[1]+k,b[0]+b[2]-a[0]-2*k,b[1]+b[3]-a[1]-2*k)
def localized_check(label,date,role,locale,isday):
    text=label.casefold().rstrip(".")
    if role=="day-number": return label==str(date.day)
    if locale.startswith("en_"):
        expected=(calendar.day_name[date.weekday()] if isday else calendar.day_abbr[date.weekday()]) if role=="weekday-label" else (f"{calendar.month_name[date.month]} {date.year}" if isday else calendar.month_abbr[date.month])
        return text==expected.casefold()
    # Independently expected words for the six bounded localized fixtures.
    if role=="weekday-label":
        names={"de_DE":["montag","dienstag","mittwoch","donnerstag","freitag","samstag","sonntag"],
               "fr_FR":["lundi","mardi","mercredi","jeudi","vendredi","samedi","dimanche"]}[locale]
        want=names[date.weekday()]
        if isday:return text==want
        return len(text)>=2 and want.startswith(text)
    names={"de_DE":{1:"januar",2:"februar",12:"dezember"},
           "fr_FR":{2:"février",3:"mars"}}[locale]
    want=names[date.month]
    if isday:return text==f"{want} {date.year}"
    return len(text)>=2 and want.startswith(text)
def geometry(p,o,w,h):
    margin=L["margin"];inset=S["md"];gap=S["sm"];width=w-2*margin;height=h-2*margin
    if p.startswith("day"):
        fw=width if p=="day-card" else (width-S["lg"])/3
        face=(margin,margin,fw,height)
        hero=T["hero"]*(2 if p=="day-card" else 1.5)
        mon=(margin+inset,margin+inset,fw-2*inset,T["period"]*1.5)
        num=(mon[0],mon[1]+mon[3]+gap,mon[2],hero*1.5)
        wd=(mon[0],num[1]+num[3]+gap,mon[2],T["period"]*1.5)
        body=None;divider=None
        if p=="day-folio":
            x=margin+fw+S["lg"];divider=(x-S["lg"]/2,margin,F["stroke"]["hairline"],height)
            body=(x+inset,margin+inset,margin+width-x-2*inset,height-2*inset)
        return [(face,wd,num,mon,body,(T["period"],hero,T["period"]))],divider
    top=margin+L["header"];avail=h-top-L["footer"];v=o=="vertical"
    fw=width if v else (width-6*gap)/7
    fh=(avail-6*gap)/7 if v else avail
    panels=[]
    for i in range(7):
        x=margin+(0 if v else i*(fw+gap));y=top+(i*(fh+gap) if v else 0)
        face=(x,y,fw,fh)
        wd=(x+inset,y+inset,fw-2*inset,T["subtitle"]*1.5)
        num=(wd[0],wd[1]+wd[3]+S["xs"],wd[2],T["title"]*1.5)
        mon=(wd[0],num[1]+num[3]+S["xs"],wd[2],T["weekday"]*1.5)
        body=None
        if p=="week-grid":
            by=mon[1]+mon[3]+gap;body=(wd[0],by,wd[2],y+fh-inset-by)
        panels.append((face,wd,num,mon,body,(T["subtitle"],T["title"],T["weekday"])))
    return panels,None

def qualify(directory):
    verify_fonts()
    d=pathlib.Path(directory);m=json.loads((d/"manifest.json").read_text());entries=m["entries"]
    need(m["revision"]=="TG07-R0" and len(entries)==len(E) and {e["id"] for e in entries}==E.keys(),"fixture census")
    need({p.stem for p in (d/"SVG").glob("*.svg")}==E.keys(),"SVG census")
    total=outlined=0;contrasts=[];hashes={};mode_geometry={}
    for e in entries:
        name=e["id"];p,mode,th,loc,orientation,start,iso=E[name];theme=TOKENS["themes"][th]
        isday=p.startswith("day");count=1 if isday else 7
        days=[start+dt.timedelta(days=i) for i in range(count)];dates=[x.isoformat() for x in days]
        w,h=(650,1350) if orientation=="vertical" else SIZES[p]
        need((e["profile"],e["mode"],e["theme"],e["locale"],e["orientation"],e["dates"],e.get("isoWeek"),e["firstWeekday"],e["width"],e["height"])==
             ("calendar."+p,mode,th,loc,orientation,dates,iso,(start.weekday()+1)%7+1,w,h),name+" manifest")
        panels,divider=geometry(p,orientation,w,h)
        index={v:i for i,v in enumerate(dates)}
        selected={dates[0] if isday else dates[3]} if mode=="highlight" else set()
        runs=[(0,1),(5,6)] if mode=="highlight" and not isday else []
        ranged={dates[i] for a,b in runs for i in range(a,b+1)}
        expected_ranges=[merged(panels[a][0],panels[b][0],S["xs"]/4) for a,b in runs]
        expected_marks=({dates[0]:["accent","warm","secondary"]} if isday else
                        {dates[0]:["accent"],dates[3]:["accent","warm","secondary"],dates[6]:["warm","secondary"]}) if mode=="annotation" else {}
        expected_body={}
        if mode=="content":
            if isday:expected_body={dates[0]:["Frühlingsnotiz","Ein ruhiger Tag","Kalenderblatt"] if loc=="de_DE" else ["Winter exhibition","Opening of the collection","Gallery notes"]}
            else:expected_body=({dates[0]:["Musée","Exposition"],dates[3]:["Réunion","À confirmer"],dates[6]:["Lecture"]} if loc=="fr_FR" else
                              {dates[0]:["Museum","Notes"],dates[3]:["Exhibition","Opening"],dates[6]:["Walk"]})
        path=d/"SVG"/(name+".svg");hashes[name]=sha(path);root=ET.parse(path).getroot()
        need(root.tag==NS+"svg" and nums(root.attrib["viewBox"])==[0,0,w,h] and float(root.attrib["width"])==w and float(root.attrib["height"])==h,name+" viewport")
        need(root.find(NS+"title") is not None and bool(root.find(NS+"title").text),name+" title")
        roles=Counter(); labels={}; numbers=[]; actual_ranges=[]; singles=[]; marks={}; bodies={}
        for node in root:
            a=node.attrib; tag=node.tag.removeprefix(NS)
            if tag=="title":continue
            need(tag in ("rect","path","circle","polygon") and not list(node) and not any(k.startswith("on") or "href" in k or k=="style" for k in a),name+" static SVG")
            role=a["data-role"];roles[role]+=1;anchor=a.get("data-date");fill=a["fill"]
            if anchor is not None:need(anchor in index,name+" unexpected date anchor")
            ix=index.get(anchor); panel=panels[ix] if ix is not None else None
            if tag=="path":
                # Outline geometry is independently reconstructed from actual glyph curves.
                x,b=nums(a["data-origin"]);size=float(a["data-font-size"])
                lo,bot,hi,top=path_bounds(a["d"]);real=(x+lo,b-top,hi-lo,top-bot)
                need(eq(real,nums(a["data-ink-box"])) and inside(real,(0,0,w,h)) and a["transform"]==f"translate({a['data-origin']}) scale(1 -1)",name+" glyph bounds")
                display=False;bg=theme["paper"];text=a["aria-label"]
                if role in ("weekday-label","day-number","date-month-label"):
                    need(panel is not None,name+" unanchored date label")
                    j={"weekday-label":0,"day-number":1,"date-month-label":2}[role]
                    need(size==panel[5][j] and inside(real,panel[j+1]) and localized_check(text,days[ix],role,loc,isday),name+" localized day label "+repr(text))
                    want=theme["ink"] if j==1 and days[ix].weekday()<5 else theme["muted"]
                    need(fill==want and (anchor,role) not in labels,name+" date label paint/census")
                    display=j==1;labels[anchor,role]=(x,b,size,text)
                    if j==1:numbers.append(anchor)
                    if anchor in selected or anchor in ranged:bg=theme["accentSoft"]
                elif role=="period-title":
                    need(not isday and anchor is None and size==T["title"] and fill==theme["ink"] and inside(real,(L["margin"],L["margin"],w-2*L["margin"],T["title"]*1.5)),name+" title ink")
                    need(text==root.find(NS+"title").text and str(days[0].year) in text and str(days[-1].year) in text,name+" localized interval year")
                    display=True
                elif role=="week-identity":
                    need(iso is not None and anchor is None and text==iso and a.get("data-iso-week")==iso and size==T["subtitle"] and fill==theme["muted"],name+" ISO identity")
                    need(inside(real,(L["margin"],L["margin"]+T["title"]*1.5+S["xs"],w-2*L["margin"],T["subtitle"]*1.5)),name+" ISO placement")
                elif role=="content-body":
                    need(panel is not None and panel[4] is not None and anchor in expected_body,name+" body admission")
                    body=panel[4];j=len(bodies.setdefault(anchor,[]));bodies[anchor].append(text)
                    need(j<len(expected_body[anchor]) and text==expected_body[anchor][j],name+" supplied body")
                    display=isday and j==0
                    wanted=T["period"] if display else T["body"] if isday else T["caption"]
                    y=body[1] if j==0 else body[1]+T["period"]*1.5+S["sm"]+(j-1)*T["body"]*1.5 if isday else body[1]+j*T["caption"]*1.5
                    need(size==wanted and fill==theme["ink"] and inside(real,(body[0],y,body[2],wanted*1.5)),name+" body bounds")
                else:need(False,name+" unadmitted path role")
                font=FONTS["serif"] if display and theme["fontDisplay"].startswith("Noto Serif") else FONTS["sans"]
                need(a["data-font"]==font["postScriptName"] and a["data-font-sha256"]==font["sha256"],name+" font identity")
                c=contrast(fill,bg);need(c>=4.5,name+" text contrast");contrasts.append(c);outlined+=1
            elif tag=="rect":
                box=rect(a);sw=float(a["stroke-width"])/2
                need(inside((box[0]-sw,box[1]-sw,box[2]+2*sw,box[3]+2*sw),(0,0,w,h)),name+" rect bounds")
                if role=="surface":need(eq(box,(0,0,w,h)) and fill==theme["paper"],name+" paper")
                elif role=="highlight-range":
                    need(anchor is None and fill==theme["accentSoft"] and a["stroke"]==theme["accent"],name+" range paint")
                    actual_ranges.append(box)
                elif role=="highlight-single":
                    need(anchor in selected and eq(box,merged(panel[0],panel[0],S["xs"])) and fill==theme["accentSoft"] and a["stroke"]==theme["accent"],name+" single")
                    singles.append(anchor)
                elif role=="cell-divider":
                    if anchor is None:need(divider is not None and eq(box,divider) and fill==theme["rule"],name+" divider")
                    else:need(not isday and eq(box,merged(panel[0],panel[0],S["xs"]/4)) and a["stroke"]==theme["rule"] and fill=="none",name+" panel")
                else:need(False,name+" unadmitted rect role")
            else:
                need(anchor in expected_marks and panel is not None,name+" marker date")
                mark=a["aria-label"];j=len(marks.setdefault(anchor,[]));marks[anchor].append(mark);want=expected_marks[anchor]
                need(j<len(want) and mark==want[j],name+" marker order")
                fx,fy,fw,fh=panel[0];r=S["xs"];span=len(want)*2*r+(len(want)-1)*S["xs"]
                cx=fx+(fw-span)/2+r+j*(2*r+S["xs"]);cy=fy+fh-S["sm"]-r
                if mark=="accent":
                    need(tag=="circle" and role=="annotation-dot" and eq(tuple(float(a[k]) for k in ("cx","cy","r")),(cx,cy,r)),name+" dot")
                else:
                    t=F["stroke"]["normal"]
                    local=[(0,-r),(r,0),(0,r),(-r,0)] if mark=="warm" else [(-t,-r),(t,-r),(t,-t),(r,-t),(r,t),(t,t),(t,r),(-t,r),(-t,t),(-r,t),(-r,-t),(-t,-t)]
                    points=[tuple(map(float,q.split(","))) for q in a["points"].split()]
                    need(tag=="polygon" and role=="annotation-glyph" and len(points)==len(local) and all(eq(q,(cx+dx,cy+dy)) for q,(dx,dy) in zip(points,local)),name+" glyph")
                need(fill==theme[mark] and contrast(fill,theme["paper"])>=3,name+" marker contrast")
                need(inside((cx-r,cy-r,2*r,2*r),panel[0]) and all(panel[z][1]+panel[z][3]<=cy-r+1e-4 for z in (1,2,3)),name+" marker separation")
        need(numbers==dates and len(labels)==3*count,name+" day coverage")
        need(roles["surface"]==1 and roles["period-title"]==(0 if isday else 1) and roles["week-identity"]==(1 if iso else 0),name+" title census")
        need(roles["cell-divider"]==(1 if p=="day-folio" else 0 if isday else 7),name+" panel census")
        need(len(actual_ranges)==len(expected_ranges) and all(eq(a,b) for a,b in zip(actual_ranges,expected_ranges)) and sorted(singles)==sorted(selected),name+" highlight census")
        need(marks==expected_marks and bodies==expected_body,name+" annotation/body census")
        if not name.startswith("edge-"):
            key=(p,orientation,th)
            need(mode_geometry.setdefault(key,labels)==labels,name+" within-theme label geometry drift across modes")
        total+=count
    report={"revision":"TG07-R0","native_svg":len(entries),"profiles":4,"locales":4,"day_anchors":total,
            "outlined_labels":outlined,"minimum_text_contrast":min(contrasts),"geometry_groups":len(mode_geometry),
            "visual_review":"PENDING","svg_sha256":hashes}
    (d/"qualification.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:v for k,v in report.items() if k!="svg_sha256"},sort_keys=True))
def raster(directory):
    d=pathlib.Path(directory)
    entries=json.loads((d/"manifest.json").read_text())["entries"]
    need({p.stem for p in (d/"PNG").glob("*.png")}==E.keys(),"PNG census")
    for e in entries:
        raw=(d/"PNG"/(e["id"]+".png")).read_bytes()
        need(raw[:8]==b"\x89PNG\r\n\x1a\n" and raw[12:16]==b"IHDR" and len(raw)>1000 and struct.unpack(">II",raw[16:24])==(e["width"],e["height"]),e["id"]+" PNG header")
    print(f"DAY_WEEK_RASTER_PNG={len(entries)}/{len(E)}")
if __name__=="__main__":
    if len(sys.argv)==2:qualify(sys.argv[1])
    elif len(sys.argv)==3 and sys.argv[1]=="--raster":raster(sys.argv[2])
    else:raise SystemExit("qualify.py DIRECTORY | --raster DIRECTORY")
