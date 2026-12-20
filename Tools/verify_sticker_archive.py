#!/usr/bin/env python3
"""Verify the frozen sticker review snapshot offline. No runtime admission."""
import hashlib
import json
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "Design/Stickers"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check(ok, name):
    if not ok:
        raise ValueError(str(name))


class Gallery(HTMLParser):
    def __init__(self):
        super().__init__()
        self.images = []

    def handle_starttag(self, tag, attrs):
        if tag in ("img", "a"):
            path = dict(attrs)["src" if tag == "img" else "href"]
            if tag == "a" and path.startswith("https://github.com/"):
                return
            file = (BASE / path).resolve()
            check(BASE in file.parents and file.is_file(), path)
            if tag == "img":
                self.images.append(file)


def main():
    inventory = read(BASE / "inventory.json")
    records = inventory["files"]
    check(len(records) == len({r["path"] for r in records}) == 105, "inventory")
    images = set()
    for rec in records:
        file = (ROOT / rec["path"]).resolve()
        check(BASE in file.parents, file)
        raw = file.read_bytes()
        check(len(raw) == rec["bytes"], file)
        check(hashlib.sha256(raw).hexdigest() == rec["sha256"], file)
        if file.suffix == ".png":
            images.add(file)
    gallery = Gallery()
    gallery.feed((BASE / "Galerie.html").read_text(encoding="utf-8"))
    check(len(gallery.images) == 81 and set(gallery.images) == images, "gallery")
    production = BASE / "Production/R1"
    coverage = read(production / "Wave-05/request-coverage.json")["defaultVariants"]
    motifs = read(BASE / "R1/catalog.json")["motifs"]
    expected = {(m["id"], m["defaultCollection"]) for m in motifs}
    check(len(coverage) == len(expected) == 360, "default count")
    check({(v["motif"], v["collection"]) for v in coverage} == expected, "selectors")
    for item in coverage:
        check(item["references"], item["motif"])
        for ref in item["references"]:
            check((production / ref["file"]).resolve() in images, ref["file"])
    pilot = read(production / "P01/manifest.json")["assets"]
    example = read(BASE / "day-and-month.proposed.json")
    check(len(pilot) == 9, "P01")
    for attachment in example["stickers"]:
        check(attachment["sticker"] in [v["selector"] for v in pilot], attachment)
    print("Verified 105 source files, 81 gallery images and 360 requested variants.")


if __name__ == "__main__":
    main()
