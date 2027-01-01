#!/usr/bin/env python3
"""Draws the painted window frames and arrows and writes them to Art/Frames as BLP textures.

    python3 tools/frames/build.py                  every look
    python3 tools/frames/build.py mage_2 mage_3    just these
    python3 tools/frames/build.py --png DIR ...    also keep the full-size PNGs in DIR

Needs numpy, Pillow, rsvg-convert and ImageMagick. Every shape is drawn here from scratch: one
file per look, on top of relief.py (lit metal, stone, gems and glows), frame.py (rails) and
kit.py (shared parts). UI/Frames.lua puts the five pieces of a look together in game. The
direction arrows are all in arrows.py; Waypoints.lua turns them.
"""
import os, struct, subprocess, sys, tempfile, time
from concurrent.futures import ProcessPoolExecutor, as_completed
os.environ.setdefault("SS", "3")  # render at three times the size, then scale down
os.environ["OMP_NUM_THREADS"] = "1"  # many pieces at once: ImageMagick's own threads would only fight
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
OUT = os.path.join(HERE, "..", "..", "Art", "Frames")
# Theme key (UI/ThemeData.lua) -> the file that draws it.
LOOKS = {
    "warrior_1": "warrior", "warrior_2": "fury", "warrior_3": "wprot",
    "paladin_1": "holy", "paladin_2": "prot_a", "paladin_2_horde": "prot_h", "paladin_3": "ret",
    "hunter_1": "beast", "hunter_2": "hunter", "hunter_3": "survival",
    "rogue_1": "rogue", "rogue_2": "combat", "rogue_3": "subtlety",
    "priest_1": "disc", "priest_2": "hpriest", "priest_3": "shadow",
    "shaman_1": "shaman", "shaman_2": "enh", "shaman_3": "rshaman",
    "mage_1": "arcane", "mage_2": "fire", "mage_3": "frost",
    "warlock_1": "affl", "warlock_2": "warlock", "warlock_3": "destro",
    "druid_1": "balance", "druid_2": "feral", "druid_3": "druid",
}
# Texture sizes: the game wants powers of two, so the 320 wide bottom piece is squeezed.
SIZES = {"corner": (256, 256), "top": (512, 256), "bottom": (256, 128), "edge_h": (512, 128), "edge_v": (128, 512)}
HALO = 1.3  # the arrow's halo texture is this much wider than the arrow (Waypoints.lua has the same)


def blp(im, path):
    """BLP2 with DXT5 blocks and a full set of mipmaps."""
    w, h = im.size
    levels = max(w, h).bit_length()
    with tempfile.TemporaryDirectory() as tmp:
        src, dds = os.path.join(tmp, "a.png"), os.path.join(tmp, "a.dds")
        im.save(src)
        subprocess.run(["magick", src, "-define", "dds:compression=dxt5", "-define", "dds:cluster-fit=true",
                        "-define", f"dds:mipmaps={levels - 1}", dds], check=True)
        data = open(dds, "rb").read()[128:]
    offsets, sizes, at = [0] * 16, [0] * 16, 0
    for i in range(levels):
        sizes[i] = max(1, ((w >> i) + 3) // 4) * max(1, ((h >> i) + 3) // 4) * 16
        offsets[i], at = 148 + 1024 + at, at + sizes[i]
    if at != len(data):
        raise ValueError(f"{path}: {len(data)} bytes of blocks, expected {at}")
    with open(path, "wb") as f:
        f.write(b"BLP2" + struct.pack("<IBBBBII", 1, 2, 8, 7, 1, w, h) + struct.pack("<16I", *offsets)
                + struct.pack("<16I", *sizes) + bytes(1024) + data)


def arrow(key, png):
    """The arrow, and a soft white outline of it that the game tints for the halo."""
    import arrows
    from PIL import Image, ImageFilter
    im = arrows.draw(key)
    if png:
        im.save(os.path.join(png, f"{key}_arrow.png"))
    blp(im, os.path.join(OUT, f"{key}_arrow.blp"))
    n = round(im.width / HALO)
    shape = Image.new("L", im.size, 0)
    shape.paste(im.getchannel("A").resize((n, n), Image.LANCZOS), ((im.width - n) // 2,) * 2)
    shape = shape.filter(ImageFilter.GaussianBlur(7)).point(lambda v: min(255, v * 1.15)).resize((64, 64), Image.LANCZOS)
    halo = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    halo.putalpha(shape)
    blp(halo, os.path.join(OUT, f"{key}_arrowglow.blp"))


def make(key, piece, png):
    from PIL import Image
    if piece == "arrow":
        return arrow(key, png)
    im = getattr(__import__(LOOKS[key]), piece)().convert("RGBA")
    if png:
        im.save(os.path.join(png, f"{key}_{piece}.png"))
    if im.size != SIZES[piece]:
        im = im.resize(SIZES[piece], Image.LANCZOS)
    blp(im, os.path.join(OUT, f"{key}_{piece}.blp"))


def main(args):
    png = None
    if "--png" in args:
        i = args.index("--png")
        png = os.path.abspath(args[i + 1])
        os.makedirs(png, exist_ok=True)
        del args[i:i + 2]
    keys = args or list(LOOKS)
    unknown = [k for k in keys if k not in LOOKS]
    if unknown:
        sys.exit("no such look: " + ", ".join(unknown))
    os.makedirs(OUT, exist_ok=True)
    start, failed = time.time(), 0
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) * 3 // 4)) as pool:
        jobs = {pool.submit(make, k, p, png): (k, p) for p in [*SIZES, "arrow"] for k in keys}
        for job in as_completed(jobs):
            if job.exception():
                failed += 1
                print("FAILED", *jobs[job], repr(job.exception()))
    size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print(f"{len(jobs) - failed} pieces in {time.time() - start:.0f} s; Art/Frames is {size / 1e6:.1f} MB")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
