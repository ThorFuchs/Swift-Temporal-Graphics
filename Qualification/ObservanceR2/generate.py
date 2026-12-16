#!/usr/bin/env python3
"""Offline deterministic R2 edition. No downloaded holiday database."""
import argparse, json
from datetime import date, timedelta
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2] / "Sources/TemporalCalendarPresets/Resources"
REV = "observance-r2-2024-2028-v1"
AS_OF = "2026-12-16"
YEARS = range(2024, 2029)
# Frozen Gregorian Easter dates; independently checked by verify.py.
EASTER = dict(zip(YEARS, ["03-31","04-20","04-05","03-28","04-16"]))
CH_RIGHTS = "https://www.fedlex.admin.ch/eli/cc/1993/1798_1798_1798/de?version=20250701"
def row(id, label, date_rule):
    return id, label, date_rule
def fixed(id, label, mmdd):
    return row(id,label,mmdd)
def moving(id,label,offset):
    return row(id,label,offset)
def saturday(start):
    return ("saturday", start)
def pack(id,country,language,label,source,rights,attribution,rules,subdivisions=(),coverage="nationalOnly"):
    return dict(id=id,country=country,language=language,label=label,source=dict(url=source,rightsURL=rights,attribution=attribution,license="Own projection of factual calendar rules; no third-party calendar database copied"),rules=rules,subdivisions=list(subdivisions),coverage=coverage)
AT=pack("at-national","AT","de-AT","Österreich – bundesweite Feiertage nach ARG § 7",
"https://www.ris.bka.gv.at/eli/bgbl/1983/144/P7/NOR40213419","https://www.ris.bka.gv.at/eli/bgbl/1936/111/P7/NOR12024408",
"ARG § 7(2), version effective 2019; excludes local and personal holidays.",[
fixed("new-year","Neujahr","01-01"),fixed("epiphany","Heilige Drei Könige","01-06"),moving("easter-monday","Ostermontag",1),fixed("labour","Staatsfeiertag","05-01"),moving("ascension","Christi Himmelfahrt",39),moving("whit-monday","Pfingstmontag",50),moving("corpus-christi","Fronleichnam",60),fixed("assumption","Mariä Himmelfahrt","08-15"),fixed("national-day","Nationalfeiertag","10-26"),fixed("all-saints","Allerheiligen","11-01"),fixed("immaculate-conception","Mariä Empfängnis","12-08"),fixed("christmas","Weihnachten","12-25"),fixed("boxing","Stephanstag","12-26")])
CH=pack("ch-federal-only","CH","de-CH","Schweiz – ausschließlich Bundesfeiertag",
"https://www.ch.ch/de/arbeit/arbeitszeit/ferien--feiertage-und-arbeitsabwesenheiten/",CH_RIGHTS,
"Federal holiday only; no inference about cantonal or communal holidays.",[fixed("national-day","Bundesfeiertag","08-01")])
ZH=pack("ch-zh-cantonwide","CH","de-CH","Zürich – kantonsweite gesetzliche Feiertage",
"https://www.zh.ch/de/wirtschaft-arbeit/arbeitsbedingungen/arbeitsssicherheit-gesundheitsschutz/arbeits-ruhezeiten/feiertage.html",CH_RIGHTS,
"RLG § 1(1)(b), nine days; includes federal holiday; no local days or ordinary Sundays.",[
fixed("new-year","Neujahrstag","01-01"),moving("good-friday","Karfreitag",-2),moving("easter-monday","Ostermontag",1),fixed("labour","Tag der Arbeit","05-01"),moving("ascension","Auffahrt",39),moving("whit-monday","Pfingstmontag",50),fixed("national-day","Bundesfeiertag","08-01"),fixed("christmas","Weihnachtstag","12-25"),fixed("boxing","Stephanstag","12-26")],["CH-ZH"],"statewideOnly")
IT=pack("it-national","IT","it-IT","Italia – festività nazionali, senza ricorrenze locali",
"https://presidenza.governo.it/ufficio_cerimoniale/cerimoniale/giornate.html","https://www.normattiva.it/eli/id/1941/07/16/041U0633/CONSOLIDATED/20260915",
"National dates plus Easter Sunday; law 151/2025 adds 4 October from 2026; no local patron saints or ordinary Sundays.",[
fixed("new-year","Capodanno","01-01"),fixed("epiphany","Epifania","01-06"),moving("easter","Pasqua",0),moving("easter-monday","Pasquetta",1),fixed("liberation","Festa della Liberazione","04-25"),fixed("labour","Festa del Lavoro","05-01"),fixed("republic","Festa della Repubblica","06-02"),fixed("assumption","Ferragosto","08-15"),fixed("all-saints","Ognissanti","11-01"),fixed("immaculate-conception","Immacolata Concezione","12-08"),fixed("christmas","Natale","12-25"),fixed("boxing","Santo Stefano","12-26")])
SE=pack("se-national","SE","sv-SE","Sverige – namngivna allmänna helgdagar",
"https://www.riksdagen.se/sv/dokument-och-lagar/dokument/svensk-forfattningssamling/lag-1989253-om-allmanna-helgdagar_sfs-1989-253/","https://data.riksdagen.se/dokument/sfs-1960-729.html",
"SFS 1989:253, named holidays excluding ordinary Sundays and customary eves.",[
fixed("new-year","Nyårsdagen","01-01"),fixed("epiphany","Trettondedag jul","01-06"),moving("good-friday","Långfredagen",-2),moving("easter","Påskdagen",0),moving("easter-monday","Annandag påsk",1),fixed("labour","Första maj","05-01"),moving("ascension","Kristi himmelsfärdsdag",39),moving("whit-sunday","Pingstdagen",49),fixed("national-day","Nationaldagen","06-06"),row("midsummer","Midsommardagen",saturday("06-20")),row("all-saints","Alla helgons dag",saturday("10-31")),fixed("christmas","Juldagen","12-25"),fixed("boxing","Annandag jul","12-26")])
NO=pack("no-national","NO","nb-NO","Norge – navngitte hellig- og høytidsdager",
"https://www.arbeidstilsynet.no/regelverk/lover/lov-om-1-og-17-mai/","https://lovdata.no/dokument/NL/lov/2018-06-15-40",
"Law on 1 and 17 May plus Helligdagsfred law § 2; no ordinary Sundays or eves. See design source ledger.",[
fixed("new-year","Nyttårsdag","01-01"),moving("maundy-thursday","Skjærtorsdag",-3),moving("good-friday","Langfredag",-2),moving("easter","Første påskedag",0),moving("easter-monday","Andre påskedag",1),fixed("labour","Arbeidernes dag","05-01"),fixed("national-day","Grunnlovsdagen","05-17"),moving("ascension","Kristi himmelfartsdag",39),moving("whit-sunday","Første pinsedag",49),moving("whit-monday","Andre pinsedag",50),fixed("christmas","Første juledag","12-25"),fixed("boxing","Andre juledag","12-26")])
DK=pack("dk-national","DK","da-DK","Danmark – almindelige navngivne helligdage",
"https://workindenmark.dk/media/srelzvlu/wcag-welcome-to-denmark-2023-lille.pdf","https://www.retsinformation.dk/eli/lta/2023/1093/pdf",
"Core named holiday dates; BEK 270/2023 removes Store Bededag from 2024. Excludes ordinary Sundays, Palm Sunday, eves, Constitution Day and special bank closures; Denmark proper only.",[
fixed("new-year","Nytårsdag","01-01"),moving("maundy-thursday","Skærtorsdag",-3),moving("good-friday","Langfredag",-2),moving("easter","Påskedag",0),moving("easter-monday","Anden påskedag",1),moving("ascension","Kristi himmelfartsdag",39),moving("whit-sunday","Pinsedag",49),moving("whit-monday","Anden pinsedag",50),fixed("christmas","Juledag","12-25"),fixed("boxing","Anden juledag","12-26")])
FI=pack("fi-national","FI","fi-FI","Suomi – kirkolliset ja valtakunnalliset juhlapäivät",
"https://almanakka.helsinki.fi/fi/liputus-ja-juhlapaivat/","https://www.finlex.fi/files/extra/statute-book-of-finland-pdf/fin/2005/20050136.pdf",
"Named church and national holiday facts; excludes eves, flag-only days, regional holidays and protected name-day lists.",[
fixed("new-year","Uudenvuodenpäivä","01-01"),fixed("epiphany","Loppiainen","01-06"),moving("good-friday","Pitkäperjantai",-2),moving("easter","Pääsiäispäivä",0),moving("easter-monday","Toinen pääsiäispäivä",1),fixed("labour","Vappu","05-01"),moving("ascension","Helatorstai",39),moving("whit-sunday","Helluntai",49),row("midsummer","Juhannuspäivä",saturday("06-20")),row("all-saints","Pyhäinpäivä",saturday("10-31")),fixed("independence","Itsenäisyyspäivä","12-06"),fixed("christmas","Joulupäivä","12-25"),fixed("boxing","Tapaninpäivä","12-26")])
PACKS=[AT,CH,ZH,IT,SE,NO,DK,FI]
def project(y,p):
    def day(rule):
        if isinstance(rule,int): return date.fromisoformat(f"{y}-{EASTER[y]}")+timedelta(days=rule)
        if isinstance(rule,tuple):
            d=date.fromisoformat(f"{y}-{rule[1]}")
            return d+timedelta(days=(5-d.weekday())%7)
        return date.fromisoformat(f"{y}-{rule}")
    rules=list(p["rules"])
    if p["id"]=="it-national" and y>=2026:
        rules.append(fixed("saint-francis","San Francesco d’Assisi","10-04"))
    events=[dict(id=id,day=day(rule).isoformat(),label=label,nominalDay=None,occurrence="onDate") for id,label,rule in rules]
    return {**{k:v for k,v in p.items() if k!="rules"},"kind":"publicHoliday","basis":"ruleProjection","events":sorted(events,key=lambda e:(e["day"],e["id"]))}
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--check",action="store_true")
    args=parser.parse_args()
    out=ROOT/"R2"
    if not args.check: out.mkdir(exist_ok=True)
    def write(name,obj):
        payload=json.dumps(obj,ensure_ascii=False,separators=(",",":"))+"\n"
        target=out/name
        if args.check:
            if target.read_bytes()!=payload.encode(): raise SystemExit(f"Replay mismatch: {target}")
        else: target.write_text(payload,encoding="utf-8")
    ids=None
    for y in YEARS:
        old=json.loads((ROOT/"R1"/f"observances-{y}.json").read_text())
        old.update(revision=REV,asOf=AS_OF)
        old["presets"] += [project(y,p) for p in PACKS]
        ids=[p["id"] for p in old["presets"]]
        write(f"observances-{y}.json",old)
    write("manifest.json",dict(schemaVersion=1,revision=REV,asOf=AS_OF,years=list(YEARS),presetIDs=ids))
if __name__=="__main__": main()
