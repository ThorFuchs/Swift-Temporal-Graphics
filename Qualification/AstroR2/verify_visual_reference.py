#!/usr/bin/env python3
"""Read-only comparison against the reviewed Astro R2 SVG/RGBA reference.

The same strict, stdlib-only PNG decoder as TG05 is used deliberately.
A changed backend or visual result requires a new reviewed reference;
this gate cannot rewrite its own expectations.
"""
import argparse
import json
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
COMMON = runpy.run_path(str(HERE.parent / "TG05" / "pixel_baseline.py"))
digest, pixels, need = (COMMON[key] for key in ("digest", "pixels", "need"))


def scan(directory):
    manifest_bytes = (directory / "manifest.json").read_bytes()
    entries = json.loads(manifest_bytes)
    manifest = {entry["id"]: entry for entry in entries}
    svg = {p.stem: p for p in (directory / "SVG").glob("*.svg")}
    png = {p.stem: p for p in (directory / "PNG").glob("*.png")}
    need(len(entries) == len(manifest) == 14, "Astro R2 manifest census")
    need(manifest.keys() == svg.keys() == png.keys(), "Astro R2 specimen census")
    specimens = {}
    for name in sorted(manifest):
        raster = pixels(png[name])
        need((raster["width"], raster["height"]) ==
             (manifest[name]["width"], manifest[name]["height"]),
             f"Astro R2 raster dimensions: {name}")
        specimens[name] = {"svg_sha256": digest(svg[name].read_bytes()), **raster}
    return {
        "raster_backend": (directory / "raster-backend.txt").read_text().strip(),
        "manifest_sha256": digest(manifest_bytes),
        "specimens": specimens,
    }


def check(directory, reference):
    expected = json.loads(reference.read_bytes())
    need(expected["revision"] == "Astro-R2-reviewed-reference-v1", "reference revision")
    actual = scan(directory)
    need(actual["raster_backend"] == expected["raster_backend"],
         "Astro R2 raster backend changed; review required")
    need(actual["manifest_sha256"] == expected["manifest_sha256"], "Astro R2 manifest drift")
    need(actual["specimens"].keys() == expected["specimens"].keys(), "Astro R2 reference census")
    changed = [name for name, result in actual["specimens"].items()
               if result != expected["specimens"][name]]
    need(not changed, "Astro R2 visual drift: " + ", ".join(changed))
    print("ASTRO_R2_REVIEWED_SVG_AND_RGBA=14/14")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--reference", type=Path, default=HERE / "reviewed-reference.json")
    args = parser.parse_args()
    check(args.directory, args.reference)
