"""Writes the projects that the self-test loads. Afterwards LDtk has to save them (it works out the auto-layers and makes the pictures):

    python tools/make_test_levels.py [another folder to write to]
    node tools/ldtk_save.mjs <LDtk.exe> <folder>/tiles.ldtk <folder>/worlds.ldtk
"""
import os, random, sys
from PIL import Image, ImageDraw
from ldtk_file import Project

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "source", "GMLDtk_gml", "datafiles", "test")
os.makedirs(OUT, exist_ok=True)
rnd = random.Random(3)


def sheet(name, tile, across, down, spacing=0, padding=0, holes=0):
    """Tiles that look different from every side."""
    w, h = padding * 2 + across * (tile + spacing) - spacing, padding * 2 + down * (tile + spacing) - spacing
    im = Image.new("RGBA", (w, h), (255, 0, 255, 255 if spacing else 0))
    for i in range(across * down):
        x, y = padding + i % across * (tile + spacing), padding + i // across * (tile + spacing)
        c = tuple(rnd.randrange(60, 230) for _ in range(3))
        t = Image.new("RGBA", (tile, tile), c + (255,))
        d = ImageDraw.Draw(t)
        d.polygon([(0, 0), (tile // 2, 0), (0, tile // 2)], fill=(255, 255, 255, 255))
        d.rectangle([tile - 3, 2, tile - 2, tile // 2], fill=(20, 20, 30, 255))
        if holes and i % holes == holes - 1:
            d.rectangle([tile // 4, tile // 2, tile * 3 // 4, tile - 2], fill=(0, 0, 0, 0))
        im.paste(t, (x, y))
    im.save(os.path.join(OUT, name))
    return w, h


a = sheet("tiles.png", 16, 8, 8, 2, 1, 3)
b = sheet("big.png", 24, 4, 4, holes=2)
c = sheet("small.png", 8, 8, 4, holes=4)
back = Image.new("RGB", (50, 40), (40, 90, 120))
draw = ImageDraw.Draw(back)
for i in range(0, 50, 5):
    draw.line([(i, 0), (50 - i, 39)], fill=(90 + i * 3, 150, 200 - i * 2))
draw.rectangle([0, 0, 12, 8], fill=(250, 210, 90))
back.save(os.path.join(OUT, "back.png"))

# ---- tiles.ldtk: what is drawn ------------------------------------------------------------------------
p = Project(1, pictures="LayersAndLevels")
kinds = p.enum("Kind", {"Hard": (0x8090A0, None), "Soft": (0x60C060, None)})
A = p.tileset("Tiles", "tiles.png", *a, 16, 2, 1, {"Hard": [1, 2, 9], "Soft": [2]}, {5: "five", 6: "a\nb"}, kinds)
B = p.tileset("Big", "big.png", *b, 24)
C = p.tileset("Small", "small.png", *c, 8)
# LDtk remembers the pivot in the tile, so layers with different pivots disturb each other in its editor: each one gets a tileset of its own
B2, B3, C2, A2 = (p.tileset(n, f, *s, g, *m) for n, f, s, g, *m in (("Big2", "big.png", b, 24), ("Big3", "big.png", b, 24), ("Small2", "small.png", c, 8), ("Tiles2", "tiles.png", a, 16, 2, 1)))
over = p.layer("Over", "Tiles", A, displayOpacity=0.6, pxOffsetX=5, pxOffsetY=3)
big = p.layer("Big", "Tiles", B, tilePivotX=0.5, tilePivotY=0.5)
big2 = p.layer("Big2", "Tiles", B2, tilePivotX=1, tilePivotY=0.5)
same = p.layer("Same", "Tiles", A2, tilePivotX=0.5, tilePivotY=0.5)
small = p.layer("Small", "Tiles", C, tilePivotX=0.5, tilePivotY=0.5)
ground = p.layer("Ground", "IntGrid", A, [(1, "rock", "#806040", 0), (2, "grass", "#40A040", 1), (5, "water", "#4060C0", 1), (7, "", "#A0A0F0", 0)], ["natural"])
auto = p.layer("Auto", "AutoLayer", B3, source=ground, tilePivotX=0.5, tilePivotY=0.5)
auto2 = p.layer("Auto2", "AutoLayer", C2, source=ground)
plain = p.layer("Plain", "IntGrid", None, [(1, "one", "#FF0000"), (3, "three", "#00FF00")], gridSize=8)
base = p.layer("Base", "Tiles", A)
p.rules(ground, "Edges", [([10], [0, -1, 0, 0, 1, 0, 0, 0, 0], {"flipX": True}), ([11, 12], [0, 0, 0, -1, 1, 0, 0, 0, 0], {"flipX": True, "flipY": True}),
                          ([[24, 25, 32, 33]], [0, 0, 0, 0, 2, 0, 0, 0, 0], {"tileMode": "Stamp", "xModulo": 3, "yModulo": 2, "pivotX": 0.5, "pivotY": 1, "tileXOffset": 3})])
p.rules(ground, "Fill", [([1, 3, 4], [1], {"chance": 0.8}), ([13], [5], {"tileRandomXMin": -4, "tileRandomXMax": 5, "tileRandomYMin": -2, "tileRandomYMax": 6}),
                         ([20], [2], {"tileYOffset": -2}), ([21], [7], {"alpha": 0.5})])
p.rules(auto, "Big", [([1, 2, 5, 6], [0, -1, 0, 0, 1, 0, 0, 0, 0], {"checker": "Horizontal", "xModulo": 2, "flipX": True}), ([7], [5], {"flipY": True, "xModulo": 2, "yModulo": 2})])
p.rules(auto2, "Little", [([1, 2, 3], [2], {"flipX": True, "flipY": True})])


def content(w, h, seed, some=1.0):
    r = random.Random(seed)
    n = lambda k: int(k * some)
    grid = [[r.choice((0, 1, 1, 2, 5)) if r.random() < 0.6 * some else 0 for _ in range(w)] for _ in range(h)]
    t = {"Ground": grid, "Plain": [[r.choice((0, 0, 1, 3)) for _ in range(w * 2)] for _ in range(h * 2)],
         "Base": [(x, y, r.randrange(64), r.randrange(4)) for y in range(h) for x in range(w) if r.random() < 0.7 * some],
         "Same": [(x, y, r.randrange(64), r.randrange(4)) for y in range(0, h, 3) for x in range(0, w, 3) if r.random() < 0.3 * some],
         "Over": [] if some == 1 else [(r.randrange(w), r.randrange(h), r.randrange(64), r.randrange(4)) for _ in range(n(60))],
         "Big": [(x, y, r.randrange(16), r.randrange(4)) for y in range(0, h, 2) for x in range(0, w, 3) if r.random() < 0.3 * some],
         "Big2": [(x, y, r.randrange(16), r.randrange(4)) for y in range(1, h, 3) for x in range(1, w, 4) if r.random() < 0.4 * some],
         "Small": [(x, y, r.randrange(32), r.randrange(4)) for y in range(h) for x in range(w) if r.random() < 0.2 * some]}
    return t


p.level("Main", 0, 0, 330, 210, content(21, 14, 1))
m = content(21, 14, 2)
m["@Base"] = {"pxOffsetX": 20, "pxOffsetY": -7}
m["@Over"] = {"pxOffsetX": -9, "pxOffsetY": 12}
p.level("Faded", 800, 0, 320, 208, dict(content(20, 13, 3, 0.8), Ground=[[7, 0, 1, 7]] * 9))
p.level("Offsets", 400, 0, 320, 208, m, colour="#203050")
for i, (place, pivot) in enumerate((("Cover", (0.5, 0.5)), ("Contain", (1, 0.2)), ("CoverDirty", (0, 0)), ("Unscaled", (0.5, 0.75)), ("Repeat", (0.5, 0.5)), ("Repeat", (0.2, 1)))):
    p.level(place + str(i), i * 200, 300, 170, 120, {"Base": [(3, 3, 1)]}, picture="back.png", place=place, pivot=pivot)
p.level("Tiny", 0, 500, 32, 24, {"Base": [(1, 1, 4)]}, picture="back.png", place="Unscaled")
p.save(os.path.join(OUT, "tiles.ldtk"))

# ---- worlds.ldtk: what is loaded ----------------------------------------------------------------------
p = Project(2, worlds=True, external=True, colour="#102030")
A = p.tileset("Tiles", "tiles.png", *a, 16, 2, 1)
icons = p.tileset("Icons", None, 512, 1024, 16)
icons["embedAtlas"] = "LdtkIcons"
kinds = p.enum("Kind", {"Fire": (0xFF4020, p.rect(A, 3)), "Ice": (0x40A0FF, None)})
p.fields = [p.field("music", "String"), p.field("dark", "Bool", null=False, defaultOverride={"id": "V_Bool", "params": [True]}), p.field("sky", "Color")]
every = [p.field("whole", "Int"), p.field("part", "Float"), p.field("yes", "Bool", null=False), p.field("words", "String"), p.field("lines", "Text"), p.field("tint", "Color"),
         p.field("spot", "Point"), p.field("doc", "Path"), p.field("kind", "Enum", enum=kinds), p.field("friend", "EntityRef"), p.field("face", "Tile", tilesetUid=A["uid"]),
         p.field("wholes", "Int", True), p.field("path", "Point", True), p.field("friends", "EntityRef", True), p.field("kinds", "Enum", True, kinds), p.field("nothing", "Int"),
         p.field("none", "EntityRef"), p.field("score", "Int")]
box = p.entity("Box", 16, 16, "#FFAA00", every, tags=["heavy", "wood"], pivotX=0.5, pivotY=1, exportToToc=True)
wall = p.entity("Wall", 32, 16, "#8888AA", [], p.rect(A, 5), tags=["solid"], tileRenderMode="Repeat")
face = [p.entity(m, 40, 28, "#%02X8060" % (i * 40), [], p.rect(A, 6), tileRenderMode=m, nineSliceBorders=[4, 3, 5, 6] if m == "NineSlice" else [])
        for i, m in enumerate(("Stretch", "FitInside", "Repeat", "Cover", "FullSizeCropped", "FullSizeUncropped", "NineSlice"))]
round_ = p.entity("Round", 30, 20, "#33CC88", renderMode="Ellipse")
cross = p.entity("Cross", 20, 20, "#CC3388", renderMode="Cross")
things = p.layer("Things", "Entities", pxOffsetX=4)
solid = p.layer("Solid", "IntGrid", A, [(1, "wall", "#FFFFFF", 0), (2, "ledge", "#FFFF00", 0), (3, "ramp_up", "#00FFFF", 1), (4, "ramp_down", "#0000FF", 1), (7, "", "#FF00FF", 0)], ["ramps"])
back = p.layer("Back", "Tiles", A, parallaxFactorX=0.5, parallaxFactorY=0.25, parallaxScaling=False)
far = p.layer("Far", "Tiles", A, parallaxFactorX=0.5, parallaxFactorY=0.5)
p.rules(solid, "All", [([9], [1], {})])


def room(*rows):
    return [[int(c) if c != "." else 0 for c in r] for r in rows]


line, free = p.world("Line", "LinearHorizontal"), p.world("Map", "Free")
one, two, three = p.iid(), p.iid(), p.iid()
floor_ = room("1..............1", "1..............1", "1..............1", "1......22......1", "1..............1", "1....34........1", "1...3114.......1", "11111111111111.1")
p.level("First", -1, -1, 256, 128, {"Solid": floor_, "Back": [(x, 2, 8 + x) for x in range(16)], "Far": [(x, 3, 16 + x) for x in range(16)], "Things": [
    p.thing(box, 40, 64, {"whole": -7, "part": 2.5, "yes": True, "words": "héllo \"you\" ünï", "lines": "one\ntwo", "tint": "#112233", "spot": (3, 4), "doc": "sub/some.txt", "kind": "Ice",
                          "friend": two, "face": p.rect(A, 7), "wholes": [1, 2, 3], "path": [(1, 1), (2, 3)], "friends": [one, two, three], "kinds": ["Fire", "Ice"], "score": 12}, iid=one),
    p.thing(wall, 160, 32, width=64)]}, line, fields={"music": "calm", "sky": "#ABCDEF"})
p.level("Second", -1, -1, 128, 192, {"Solid": room("1.1", "...", "111"), "Things": [p.thing(box, 24, 32, {"words": "second", "friend": one}, 32, 24, two)]}, line, fields={"dark": False})
p.level("Third", -1, -1, 64, 64, {}, line)
p.level("Ground", 0, 0, 256, 128, {"Solid": floor_, "Things": [p.thing(f, 10 + i % 4 * 50, 10 + i // 4 * 36) for i, f in enumerate(face)] + [p.thing(round_, 160, 50), p.thing(cross, 200, 50)]}, free)
p.level("Right", 256, 0, 256, 128, {"Solid": floor_, "Things": [p.thing(box, 32, 32, {"words": "far"}, iid=three)]}, free)
p.level("Below", 0, 128, 512, 64, {"Solid": room("................................", "1111")}, free)
p.level("Sky", 64, -32, 128, 128, {"Solid": room("77")}, free, depth=1)
p.level("Alone", 5000, 5000, 64, 64, {}, free)
p.save(os.path.join(OUT, "worlds.ldtk"))
print("written to", OUT)
