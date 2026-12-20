#!/usr/bin/env python3
"""Check the frozen R1 semantic/production plan. No image admission."""
import json,re,pathlib,collections
ROOT=pathlib.Path(__file__).resolve().parents[1]/"Design/Stickers/R1"
def load(n):
    def pairs(xs):
        d={}
        for k,v in xs:
            if k in d: raise ValueError(f"duplicate JSON key {k}")
            d[k]=v
        return d
    return json.loads((ROOT/n).read_text(encoding="utf-8"),object_pairs_hook=pairs,parse_constant=lambda x: (_ for _ in ()).throw(ValueError(x)))
def check(ok,message):
    if not ok: raise ValueError(message)
def unique(rows,key):
    result={r[key]:r for r in rows}
    check(len(result)==len(rows),f"duplicate {key}")
    return result
def validate(c,p,x):
    check(c["schemaVersion"]==c["revision"]==1 and c["status"]=="motif-plan-only" and c["assets"]==[], "catalog version/status")
    d=unique(c["domains"],"id");pk=unique(c["packs"],"id");m=unique(c["motifs"],"id");s=unique(c["collections"],"id")
    check((len(d),len(pk),len(m),len(s))==(6,30,360,4),"counts")
    check(set(s)=={"business-studio","editorial","illustrated","playful-3d"},"style identities")
    pack_counts=collections.Counter()
    motif_counts=collections.Counter()
    slug=re.compile(r"^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$")
    for did,dom in d.items():
        check(slug.fullmatch(did) and len(dom["packIDs"])==5,"domain shape")
        for pid in dom["packIDs"]:
            pack_counts[pid]+=1
            check(pid in pk and pk[pid]["domain"]==did,"pack parent")
    check(set(pack_counts)==set(pk) and set(pack_counts.values())=={1},"pack partition")
    for pid,pack in pk.items():
        check(slug.fullmatch(pid) and len(pack["motifIDs"])==12 and pack["defaultCollection"] in s and pack["scope"],"pack shape")
        for mid in pack["motifIDs"]:
            motif_counts[mid]+=1
            check(mid in m and m[mid]["primaryPack"]==pid,"motif parent")
    check(set(motif_counts)==set(m) and set(motif_counts.values())=={1},"motif partition")
    check(len({v["label"].casefold() for v in m.values()})==360,"duplicate labels")
    for mid,v in m.items():
        a,b=mid.split(".")
        check(a==v["primaryPack"] and slug.fullmatch(b) and v["visualBrief"] and v["label"],"motif shape")
        check(v["status"]=="planned" and v["assetIDs"]==[] and v["defaultCollection"]==pk[a]["defaultCollection"],"motif status/default")
        check(bool(v["searchTerms"]) and len(set(v["searchTerms"]))==len(v["searchTerms"]),"search")
    check(sum(v["defaultCollection"]=="business-studio" for v in m.values())==84,"business coverage")
    check(p["schemaVersion"]==p["catalogRevision"]==1 and p["status"]=="planned-no-assets","production version")
    def key(r):
        check(r["motif"] in m and r["collection"] in s and type(r["revision"]) is int and r["revision"]==1,"request refs")
        return (r["motif"],r["collection"],r["revision"])
    base=[key(r) for r in p["initialBaseCoverage"]]
    check(len(base)==360 and set(base)=={(mid,v["defaultCollection"],1) for mid,v in m.items()},"base coverage")
    prim=[]
    check(len(p["pilotGroups"])==5 and len({g["id"] for g in p["pilotGroups"]})==5,"pilot groups")
    for g in p["pilotGroups"]:
        check(g["format"]=="3x3" and len(g["entries"])==9,"pilot grid")
        for r in g["entries"]:
            check(m[r["motif"]]["primaryPack"]==g["pack"] and r["collection"]==g["collection"] and r["status"]=="planned","pilot grouping")
            prim.append((*key(r),g["id"]))
    requested=[(*key(r),r["batch"]) for r in p["requests"]]
    check(len(requested)==54 and len({k[:3] for k in requested})==54 and all(r["status"]=="planned" for r in p["requests"]),"pilot identities")
    check(set(prim)<=set(requested) and len(prim)==45,"primary pilot coverage")
    anchors=p["comparisonAnchors"]
    check(len(set(anchors))==3 and all({r[1] for r in requested if r[0]==a}==set(s) for a in anchors),"cross-style anchors")
    check(set(requested)-set(prim)=={(a,k,1,"P06") for a in anchors for k in s if (a,k,1) not in {r[:3] for r in prim}},"variant delta")
    cross=x["crosswalk"]
    flat=[a for v in cross.values() for a in v]
    check(len(cross)==12 and len(flat)==len(set(flat))==30 and set(flat)==set(pk),"historical crosswalk")
    return {"domains":len(d),"packs":len(pk),"motifs":len(m),"collections":len(s),"pilotRequests":len(requested),"baseRequests":len(base),"assetsAdmitted":0}
if __name__=="__main__":
    import copy
    c,p,x=[load(n) for n in ("catalog.json","production-plan.json","prior-pack-crosswalk.json")]
    receipt=validate(c,p,x)
    # Negative controls for actual cross-reference integrity.
    controls=[]
    for name in ("duplicate-motif","wrong-parent","missing-pilot-reference","duplicate-variant","missing-base","invented-admission","bad-crosswalk"):
        a,b,d=copy.deepcopy((c,p,x))
        if name=="duplicate-motif": a["motifs"][1]["id"]=a["motifs"][0]["id"]
        elif name=="wrong-parent": a["motifs"][0]["primaryPack"]="travel"
        elif name=="missing-pilot-reference": b["requests"][0]["motif"]="unknown.motif"
        elif name=="duplicate-variant": b["requests"][1]=copy.deepcopy(b["requests"][0])
        elif name=="missing-base": b["initialBaseCoverage"].pop()
        elif name=="invented-admission": a["assets"].append({"id":"fake"})
        else: d["crosswalk"]["Celebrations"].append("meetings")
        try: validate(a,b,d)
        except (ValueError,KeyError): controls.append(name)
        else: raise RuntimeError(f"accepted negative control {name}")
    print(json.dumps({"status":"PASS_STICKER_PLAN_STRUCTURE_ONLY",**receipt,"negativeControlsRejected":controls},sort_keys=True))
