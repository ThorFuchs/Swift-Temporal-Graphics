#!/usr/bin/env python3
"""Offline verification of the frozen R1A corpus, review decisions and selector."""
import copy
import datetime as dt
import json
import unittest
from collections import Counter
from build_bank import ROOT, R0, aggregate, canonical, classify, sha, select, validate_review

def read(name, root=ROOT):
    return json.loads((root / name).read_bytes())

def restore_claims(observation):
    return [{"id": c["id"], "rank": c["rank"],
             "mainsnak": {"datavalue": {"value": c["value"]}},
             "qualifiers": c["qualifiers"]} for c in observation["claims"]]

class BankTest(unittest.TestCase):
    def setUp(self):
        self.reviews = read("review-jan01-07.json")
        self.batch = read("batch-preview.json")
        self.bank = read("bank-preview.json")
        self.evidence = read("batch-evidence.json")
        self.coverage = read("coverage.json")
        self.observed = {r["id"]:r for r in self.evidence["observations"]}

    def test_exact_week_coverage(self):
        self.assertEqual(len(self.batch), 21)
        self.assertEqual(Counter(e["date"][5:] for e in self.batch), {f"01-{d:02}":3 for d in range(1,8)})
        self.assertEqual(len({e["category"] for e in self.batch}), 7)
        self.assertEqual(len(self.bank),31)
        self.assertEqual(len(self.coverage["bankCoverage"]),366)
        self.assertEqual(self.coverage["coveredMonthDays"],15)
        self.assertEqual(self.coverage["fullThreeEntryMonthDays"],7)
        self.assertEqual(self.coverage["publicationStatus"],"RESEARCH_ONLY")

    def test_bank_digests_and_aggregate(self):
        for name,value,key in [("batch-preview.json",self.batch,"batchSHA256"),("bank-preview.json",self.bank,"bankSHA256")]:
            raw = (ROOT/name).read_bytes()
            self.assertEqual(raw,canonical(value))
            self.assertEqual(sha(raw),self.evidence[key])
        self.assertEqual(aggregate(read("preview-catalog.json", R0),self.batch),self.bank)
        self.assertEqual(sha((R0/"preview-catalog.json").read_bytes()),self.evidence["priorPreviewSHA256"])
        self.assertEqual(self.coverage["bankJSONBytes"],len(canonical(self.bank)))
        self.assertEqual(self.coverage["batchJSONBytes"],len(canonical(self.batch)))

    def test_real_feed_witnesses(self):
        discovery = read("discovery-jan01-07.json")
        self.assertEqual(len(discovery["records"]),7)
        sources = {r["source"]["url"]:r["source"]["sha256"] for r in discovery["records"]}
        self.assertEqual(set(self.observed),{r["id"] for r in self.reviews})
        for r in self.observed.values():
            self.assertEqual(sources[r["feedURL"]],r["feedSHA256"])
            self.assertGreater(r["entityRevision"],0)
            self.assertTrue(r["source"].startswith("https://"))
            self.assertEqual(r["publicationStatus"],"researchOnly")

    def test_replay_review_classification(self):
        by_id = {e["id"]:e for e in self.batch}
        for r in self.reviews:
            validate_review(r)
            o = self.observed[r["id"]]
            event = by_id[r["id"]]
            status, reason, stmt = classify(r,restore_claims(o),event["articles"])
            self.assertEqual((status,reason,stmt),(o["status"],o["reason"],o["statement"]))
            self.assertEqual(event["dateBasis"],r["dateBasis"])
            self.assertEqual(event["captions"],{l:r[l] for l in ("en","de")})
        self.assertEqual(Counter(o["status"] for o in self.observed.values()),
                         {"strictCandidate":6,"institutionalDate":13,"adjudicatedInstitutionalDate":2})

    def test_changed_conflict_is_never_silently_admitted(self):
        r = next(r for r in self.reviews if r["id"] == "eris-discovery-2005")
        o = self.observed[r["id"]]
        claims = restore_claims(o)
        links = {"en":"https://en.wikipedia.org/wiki/Eris_(dwarf_planet)","de":"https://de.wikipedia.org/wiki/Eris_(Zwergplanet)"}
        self.assertEqual(classify(r,claims,links)[0],"adjudicatedInstitutionalDate")
        unreviewed = copy.deepcopy(r)
        del unreviewed["resolvedConflict"]
        self.assertEqual(classify(unreviewed,claims,links)[0],"hold")
        changed = copy.deepcopy(claims)
        changed[0]["mainsnak"]["datavalue"]["value"]["time"] = "+2003-10-22T00:00:00Z"
        self.assertEqual(classify(r,changed,links)[0],"hold")
        self.assertEqual(classify(r,[],links)[0],"hold")
        additional = copy.deepcopy(claims)
        extra = copy.deepcopy(claims[0])
        extra["id"] = "new-statement"
        additional.append(extra)
        self.assertEqual(classify(r,additional,links)[0],"hold")

    def test_no_incorrect_property_admission(self):
        r = next(r for r in self.reviews if r["id"] == "apple-incorporation-1977")
        wrong = dict(r,property="P571")
        with self.assertRaises(ValueError):validate_review(wrong)
        with self.assertRaises(ValueError):validate_review(dict(r,date="1977-01-08"))

    def test_no_duplicate_ids(self):
        with self.assertRaises(ValueError):aggregate(self.bank,[self.batch[0]])

    def test_anniversary_preview(self):
        q = select(self.bank,"2027-01-03",exact=50,lang="de")
        self.assertEqual([x["id"] for x in q],["apple-incorporation-1977"])
        self.assertEqual(q[0]["yearsAgo"],50)
        self.assertEqual(select(self.bank,"2026-01-03",exact=50),[])
        q = select(self.bank,"2026-01-05",categories=("artsCulture",),lang="de")
        self.assertEqual(q[0]["id"],"palais-garnier-inauguration-1875")

    def test_all_days_and_languages(self):
        for d in range(1,8):
            date = f"2027-01-{d:02}"
            for lang in ("en","de"):
                q = select(self.bank,date,limit=3,lang=lang)
                self.assertEqual(len(q),3)
                self.assertTrue(all(x["articleLanguage"] in ("en","de") for x in q))
                self.assertEqual(q,select(list(reversed(self.bank)),date,limit=3,lang=lang))
        self.assertEqual(select(self.bank,"2027-01-08",limit=3),[])

    def test_explicit_utc_date_and_leap_day(self):
        spirit = next(e for e in self.bank if e["id"]=="spirit-mars-landing-2004")
        self.assertEqual(spirit["dateBasis"],"utcDate")
        self.assertTrue(all("UTC" in t for t in spirit["captions"].values()))
        self.assertEqual(select(self.bank,"2026-02-28"),[])
        self.assertEqual(select(self.bank,"2028-02-29",exact=88)[0]["id"],"mcdaniel-oscar-1940")

if __name__ == "__main__":
    unittest.main(verbosity=2)
