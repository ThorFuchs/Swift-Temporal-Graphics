#!/usr/bin/env python3
"""Read the locked TrueType Unicode cmap without OS font substitution."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

CODES = set(range(0x1F311, 0x1F319)) | set(range(0x2648, 0x2654)) | {
    0x26CE, 0x25CB, 0x25CF, 0x25D0, 0x25D1
}
DEFAULT = Path(__file__).resolve().parents[2] / "Sources/TemporalSVG/Fonts"

def mapped(data, code):
    def u16(p): return struct.unpack_from(">H", data, p)[0]
    def u32(p): return struct.unpack_from(">I", data, p)[0]
    tables = {data[p:p+4]: (u32(p+8), u32(p+12))
              for p in range(12, 12 + 16*u16(4), 16)}
    cmap, size = tables[b"cmap"]
    for p in range(cmap+4, cmap+4+8*u16(cmap+2), 8):
        platform, encoding = u16(p), u16(p+2)
        if not (platform == 0 or (platform == 3 and encoding in (1, 10))):
            continue
        sub = cmap + u32(p+4)
        assert cmap <= sub < cmap+size
        fmt = u16(sub)
        if fmt == 4 and code <= 0xFFFF:
            n = u16(sub+6)//2
            end = sub+14
            start = end+2*n+2
            delta = start+2*n
            ranges = delta+2*n
            for i in range(n):
                if u16(start+2*i) <= code <= u16(end+2*i):
                    d, ro = u16(delta+2*i), u16(ranges+2*i)
                    if ro == 0:
                        glyph = (code+d)&0xFFFF
                    else:
                        glyph = u16(ranges+2*i+ro+2*(code-u16(start+2*i)))
                        glyph = (glyph+d)&0xFFFF if glyph else 0
                    if glyph:
                        return True
        elif fmt == 12:
            for i in range(u32(sub+12)):
                lo, hi, glyph = struct.unpack_from(">III", data, sub+16+i*12)
                if lo <= code <= hi and glyph + code-lo:
                    return True
    return False

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--font-dir", type=Path, default=DEFAULT)
    args = parser.parse_args()
    lock = json.loads((args.font_dir/"font-lock.json").read_text())
    for name in ("sans", "serif"):
        face = lock["faces"][name]
        data = (args.font_dir/face["file"]).read_bytes()
        assert len(data) == face["bytes"]
        assert hashlib.sha256(data).hexdigest() == face["sha256"]
        found = sorted(c for c in CODES if mapped(data,c))
        print(f"{name}: BASE_SCALAR_COVERAGE={len(found)}/{len(CODES)}; "
              f"covered={','.join(f'U+{c:04X}' for c in found)}")
        print(f"{name}: MISSING=" + ",".join(f"U+{c:04X}" for c in sorted(CODES-set(found))))
    print("LOCKED_FONT_CMAP_AUDIT=PASS (measurement only; not glyph admission)")

if __name__ == "__main__":
    main()
