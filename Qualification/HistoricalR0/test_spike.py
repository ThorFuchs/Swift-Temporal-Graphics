#!/usr/bin/env python3
"""Offline tests of the frozen, compact witness and reference selection."""
import copy
import gzip
import json
import pathlib
import unittest
from extract import select, eligible_statement, GREGORIAN
from probe import canonical, sha, PLAN

ROOT = pathlib.Path(__file__).parent

def read(name):
    return json.loads((ROOT / name).read_bytes())

class EditorialSpikeTest(unittest.TestCase):
    def setUp(self):
        self.strict = read("catalog.json")
        self.preview = read("preview-catalog.json")
        self.evidence = read("editorial-evidence.json")
        self.reviews = read("editorial-review.json")

    def test_hash_and_canonical(self):
        for name, value, digest in (
            ("catalog.json", self.strict, "catalogSHA256"),
            ("preview-catalog.json", self.preview, "previewCatalogSHA256"),
        ):
            self.assertEqual((ROOT / name).read_bytes(), canonical(value))
            self.assertEqual(sha(canonical(value)), self.evidence[digest])
        size = read("size-evidence.json")
        self.assertEqual(size["strictCandidates"], len(self.strict))
        self.assertEqual(size["previewCandidates"], len(self.preview))
        self.assertEqual(size["jsonBytes"], len(canonical(self.strict)))
        self.assertEqual(size["previewJSONBytes"], len(canonical(self.preview)))
        # Gzip stream header/implementation can vary; test measured uncompressed bytes exactly.
        self.assertEqual(gzip.decompress(gzip.compress(canonical(self.preview), mtime=0)), canonical(self.preview))

    def test_source_provenance(self):
        feed = read("feed-evidence.json")
        self.assertEqual([(r["language"], r["day"]) for r in feed["records"]], list(PLAN))
        self.assertTrue(all(r["status"] == "ok" for r in feed["records"]))
        sources = {r["source"]["url"]: r["source"]["sha256"] for r in feed["records"]}
        by_id = {r["id"]: r for r in self.reviews}
        observed = {r["id"]: r for r in self.evidence["observations"]}
        self.assertEqual(set(observed), set(by_id))
        self.assertEqual(len(observed), len(self.reviews))
        self.assertEqual({e["id"] for e in self.strict},
                         {r["id"] for r in observed.values() if r["status"] == "strictCandidate"})
        self.assertEqual({e["id"] for e in self.preview},
                         {r["id"] for r in observed.values()
                          if r["previewStatus"] == "primaryCorroboratedNotReleaseApproved"})
        for e in self.preview:
            r = observed[e["id"]]
            self.assertEqual(e["date"], r["date"])
            self.assertEqual(r["feedSHA256"], sources[r["feedURL"]])
            self.assertIsInstance(r["entityRevision"], int)
            self.assertTrue(r["source"].startswith("https://"))
            self.assertEqual(e["captions"], {lang: by_id[e["id"]][lang] for lang in ("de", "en")})
        # A conflicting date cannot enter even preview.
        self.assertNotIn("ramac-announcement-1956", {e["id"] for e in self.preview})

    def test_exact_and_no_faked_fallback(self):
        self.assertEqual(select(self.strict, "2026-07-20", exact=50), [])
        result = select(self.preview, "2026-07-20", exact=50, lang="de")
        self.assertEqual([(r["id"], r["yearsAgo"]) for r in result], [("viking1-mars-landing-1976", 50)])
        self.assertEqual(select(self.preview, "2026-07-20", exact=20), [])
        self.assertEqual(select(self.preview, "2026-07-21", exact=50), [])

    def test_language_link_fallback_is_explicit(self):
        result = select(self.preview, "2026-08-24", exact=20, lang="de")[0]
        self.assertEqual(result["id"], "iau-planet-definition-publication-2006")
        self.assertEqual(result["yearsAgo"], 20)
        self.assertEqual(result["articleLanguage"], "en")
        self.assertTrue(result["article"].startswith("https://en.wikipedia.org/"))

    def test_category_filters(self):
        self.assertEqual(select(self.preview, "2026-07-20", categories=("artsCulture",)), [])
        self.assertEqual(select(self.preview, "2026-12-17", categories=("technologyInvention",))[0]["id"],
                         "wright-flyer-first-flight-1903")

    def test_same_day_and_deterministic_order(self):
        first = select(self.preview, "2026-07-20", milestones=(50, 57), limit=2)
        second = select(list(reversed(self.preview)), "2026-07-20", milestones=(50, 57), limit=2)
        self.assertEqual(first, second)
        self.assertEqual([x["yearsAgo"] for x in first], [50, 57])
        self.assertEqual(len(select(self.preview, "2026-07-20", limit=1)), 1)
        self.assertEqual(select(self.preview, "2026-07-20", limit=0), [])

    def test_leap_day_and_future(self):
        self.assertEqual(select(self.preview, "2026-02-28"), [])
        self.assertEqual(select(self.preview, "2026-03-01"), [])
        self.assertEqual(select(self.preview, "2028-02-29", exact=88)[0]["id"], "mcdaniel-oscar-1940")
        self.assertEqual(select(self.preview, "1900-07-20"), [])
        with self.assertRaises(ValueError):
            select(self.preview, "2026-02-29")
        with self.assertRaises(ValueError):
            select(self.preview, "1599-07-20")

    def test_invalid_queries(self):
        for args in ({"exact": 0}, {"exact": 20, "milestones": (20,)},
                     {"milestones": (50, 50)}, {"lang": "fr"}, {"limit": -1}):
            with self.assertRaises(ValueError):
                select(self.preview, "2026-07-20", **args)

    def test_claim_precision_and_qualifiers(self):
        value = {"time": "+1976-07-20T00:00:00Z", "precision": 11,
                 "calendarmodel": GREGORIAN, "before": 0, "after": 0, "timezone": 0}
        s = {"rank": "normal", "mainsnak": {"datavalue": {"value": value}}}
        self.assertTrue(eligible_statement(s, "1976-07-20"))
        for key, wrong in (("precision", 9), ("calendarmodel", "http://www.wikidata.org/entity/Q1985786"),
                           ("before", 1), ("after", 1), ("timezone", 60), ("time", "+1976-07-21T00:00:00Z")):
            altered = copy.deepcopy(s)
            altered["mainsnak"]["datavalue"]["value"][key] = wrong
            self.assertFalse(eligible_statement(altered, "1976-07-20"))
        self.assertFalse(eligible_statement(dict(s, rank="deprecated"), "1976-07-20"))
        self.assertFalse(eligible_statement(dict(s, qualifiers={"P4241": ["scope"]}), "1976-07-20"))

    def test_frozen_statement_evidence(self):
        for r in self.evidence["observations"]:
            if r["status"] != "strictCandidate":
                continue
            c = [c for c in r["claims"] if c["id"] == r["statement"]]
            self.assertEqual(len(c), 1)
            c = c[0]
            self.assertTrue(eligible_statement({"rank": c["rank"], "qualifiers": c["qualifiers"],
                "mainsnak": {"datavalue": {"value": c["value"]}}}, r["date"]))

if __name__ == "__main__":
    unittest.main(verbosity=2)
