"""Takes the pictures that LDtk made of the test levels, puts them over grey and makes them small, for the self-test:

    python tools/collect_pictures.py <folder where LDtk saved tiles.ldtk>
"""
import glob, json, os, shutil, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT, SRC = os.path.join(ROOT, "source", "GMLDtk_gml", "datafiles", "test"), sys.argv[1]
shutil.rmtree(OUT, ignore_errors=True)
os.makedirs(os.path.join(OUT, "ref"))
os.makedirs(os.path.join(OUT, "worlds"))
for f in glob.glob(os.path.join(SRC, "*.png")) + glob.glob(os.path.join(SRC, "*.ldtk")):
    shutil.copy(f, OUT)
for f in glob.glob(os.path.join(SRC, "worlds", "*.ldtkl")):
    shutil.copy(f, os.path.join(OUT, "worlds"))
refs = []
for f in sorted(glob.glob(os.path.join(SRC, "tiles", "png", "*.png"))):
    name = os.path.splitext(os.path.basename(f))[0]
    level, _, layer = name.partition("__")
    if name.endswith("-int") or level == "Faded" and not layer:
        continue
    im = Image.open(f).convert("RGBA")
    if name.endswith("_bg"):
        level, layer = name[:-3], "background"
        if not level.startswith("Repeat"):   # LDtk's export leaves out where the picture lies and its scale
            continue
    elif not layer and not level in ("Main", "Offsets"):
        continue
    if im.getchannel("A").getextrema()[1] == 0:
        continue
    grey = Image.new("RGBA", im.size, (128, 128, 128, 255))
    # LDtk writes colours that are already multiplied with the opacity
    px, gx = im.load(), grey.load()
    for y in range(im.height):
        for x in range(im.width):
            p, a = px[x, y], 1 - px[x, y][3] / 255
            gx[x, y] = tuple(min(255, round(c + 128 * a)) for c in p[:3]) + (255,)
    grey.convert("RGB").save(os.path.join(OUT, "ref", name + ".png"), optimize=True)
    refs.append({"picture": name, "level": level, "part": layer})
with open(os.path.join(OUT, "refs.json"), "w", newline="\n") as f:
    json.dump(refs, f, indent=0)
print(len(refs), "pictures")
