#!/usr/bin/env python3
"""Compare reviewed TG05 SVG bytes and decoded RGB(A) pixels.

Strict, noninterlaced 8-bit RGB/RGBA PNG subset emitted by the qualified
librsvg backend. No dependency on PNG compression or auxiliary metadata.
A backend change or mismatch requires an explicit new reviewed baseline.
"""
import hashlib, json, pathlib, struct, sys, zlib

def need(ok, what):
    if not ok:
        raise AssertionError(what)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def paeth(a, b, c):
    p = a+b-c
    da, db, dc = abs(p-a), abs(p-b), abs(p-c)
    return a if da <= db and da <= dc else b if db <= dc else c

def pixels(path):
    data = path.read_bytes()
    need(data[:8] == b"\x89PNG\r\n\x1a\n", "PNG signature")
    pos, header, blocks, ended = 8, None, [], False
    while pos < len(data):
        n = struct.unpack_from(">I", data, pos)[0]
        kind, payload = data[pos+4:pos+8], data[pos+8:pos+8+n]
        need(pos+12+n <= len(data), "truncated PNG")
        need(zlib.crc32(kind+payload) & 0xffffffff == struct.unpack_from(">I",data,pos+8+n)[0], "PNG CRC")
        pos += n+12
        if kind == b"IHDR":
            need(header is None and not blocks and n == 13, "PNG header")
            header = struct.unpack(">IIBBBBB",payload)
        elif kind == b"IDAT":
            need(header is not None, "PNG header missing")
            blocks.append(payload)
        elif kind == b"IEND":
            need(n == 0 and pos == len(data), "PNG end")
            ended = True
            break
        elif kind == b"tRNS":
            raise AssertionError("unadmitted transparency metadata")
        elif kind[0] & 32 == 0:
            raise AssertionError("unadmitted critical PNG chunk")
    need(header is not None and blocks and ended, "PNG census")
    w,h,depth,color,comp,filt,interlace = header
    need(0 < w <= 4096 and 0 < h <= 4096 and (depth,comp,filt,interlace)==(8,0,0,0)
         and color in (2,6), "unsupported PNG profile")
    bpp = 3 if color == 2 else 4
    stride = w*bpp
    raw = zlib.decompress(b"".join(blocks))
    need(len(raw) == h*(stride+1), "PNG scanline length")
    prev = bytearray(stride)
    hs = hashlib.sha256(struct.pack(">II",w,h))
    for y in range(h):
        start = y*(stride+1)
        mode=raw[start]
        row=bytearray(raw[start+1:start+1+stride])
        need(mode <= 4, "PNG filter")
        if mode:
            for x in range(stride):
                a = row[x-bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x-bpp] if x >= bpp else 0
                predictor = a if mode == 1 else b if mode == 2 else (a+b)//2 if mode == 3 else paeth(a,b,c)
                row[x]=(row[x]+predictor)&255
        if bpp == 3:
            rgba=bytearray(b"\xff"*(w*4))
            rgba[0::4],rgba[1::4],rgba[2::4]=row[0::3],row[1::3],row[2::3]
        else:
            rgba=row
        hs.update(rgba)
        prev=row
    return {"width":w,"height":h,"rgba_sha256":hs.hexdigest()}

def scan(directory):
    d=pathlib.Path(directory)
    svg={p.stem:digest(p.read_bytes()) for p in (d/"SVG").glob("*.svg")}
    png={p.stem:pixels(p) for p in (d/"PNG").glob("*.png")}
    need(len(svg)==40 and svg.keys()==png.keys(), "TG05 baseline census")
    return {"raster_backend":(d/"raster-backend.txt").read_text().strip(),
            "specimens":{name:{"svg_sha256":svg[name],**png[name]} for name in sorted(svg)}}

def check(directory,reference):
    actual=scan(directory)
    expected=json.loads(pathlib.Path(reference).read_text())
    need(actual["raster_backend"]==expected["raster_backend"], "renderer changed; visual requalification required")
    need(actual["specimens"].keys()==expected["specimens"].keys(),"baseline ID drift")
    mismatches=[name for name,entry in actual["specimens"].items() if entry != expected["specimens"][name]]
    need(not mismatches,"TG05 visual baseline drift: "+", ".join(mismatches))
    print("TG05_REVIEWED_SVG_AND_RGBA=40/40")

if __name__=="__main__":
    if len(sys.argv)==3:
        check(sys.argv[1],sys.argv[2])
    else:
        raise SystemExit("pixel_baseline.py DIRECTORY REFERENCE.json")
