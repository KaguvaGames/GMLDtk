"""Draws the pixel art of the demo and writes its LDtk project, whose levels are saved as separate files:

    python tools/make_demo_levels.py [another folder to write to]
    node tools/ldtk_save.mjs <LDtk.exe> source/GMLDtk_gml/datafiles/levels/hills.ldtk

The second line lets LDtk work out the auto-layers. Everything is drawn here: nobody else's art. Needs Pillow.
Running it again throws away changes made in LDtk.
"""
import math, os, random, shutil, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ldtk_file import Project

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "source", "GMLDtk_gml", "datafiles", "levels")
os.makedirs(OUT, exist_ok=True)
rnd = random.Random(5)
T, COLS = 16, 8
EARTH, EARTH2, EARTH3 = (126, 82, 62), (110, 68, 54), (144, 98, 72)
GRASS, GRASS2, GRASS3 = (98, 178, 84), (72, 146, 74), (142, 208, 100)
WOOD, WOOD2, WOOD3 = (176, 122, 74), (136, 88, 56), (206, 154, 98)
WALL, WALL2, WALL3 = (66, 56, 78), (56, 46, 68), (78, 68, 92)
DARK, GOLD, GOLD2 = (46, 36, 52), (250, 206, 84), (206, 148, 48)
sheet = Image.new("RGBA", (COLS * T, 9 * T), (0, 0, 0, 0))


def put(n, im):
    sheet.paste(im, (n % COLS * T, n // COLS * T))


def new(w=T, h=T, fill=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), fill if len(fill) == 4 else fill + (255,))


def earth(seed):
    r, im = random.Random(seed), new(fill=EARTH)
    for _ in range(14):
        im.putpixel((r.randrange(T), r.randrange(T)), r.choice((EARTH2, EARTH2, EARTH3)) + (255,))
    x, y = r.randrange(3, 12), r.randrange(3, 12)
    ImageDraw.Draw(im).line((x, y, x + 2, y), fill=EARTH3)
    return im


def grass_depth(x):
    return 4 + round(1.2 * math.sin(x * math.pi / 4) + 0.8 * math.sin(x * math.pi / 2 + 1))


# 0-15: earth. Bit 1: earth above, 2: to the right, 4: below, 8: to the left
for m in range(16):
    im = earth(m)
    for a in range(T):
        for k in range(8):
            if not m & 4 and k < 2:
                im.putpixel((a, T - 1 - k), (DARK if k == 0 else EARTH2) + (255,))
            if not m & 8 and k < 2:
                im.putpixel((k, a), (DARK if k == 0 else EARTH2) + (255,))
            if not m & 2 and k < 2:
                im.putpixel((T - 1 - k, a), (DARK if k == 0 else EARTH2) + (255,))
    if not m & 1:
        for x in range(T):
            for y in range(grass_depth(x)):
                im.putpixel((x, y), (GRASS3 if y == 0 else GRASS if y < grass_depth(x) - 1 else GRASS2) + (255,))
    put(m, im)
# 16-19: dark corners where the earth has a dent: above right, below right, below left, above left
for i, (x, y) in enumerate(((T - 2, 0), (T - 2, T - 2), (0, T - 2), (0, 0))):
    im = new()
    ImageDraw.Draw(im).rectangle((x, y, x + 1, y + 1), fill=(GRASS2 if y == 0 else DARK) + (255,))
    put(16 + i, im)
# 20, 21: slopes
up = new()
e = earth(77)
for x in range(T):
    for y in range(T - 1 - x, T):
        d = y - (T - 1 - x)
        up.putpixel((x, y), GRASS3 + (255,) if d == 0 else GRASS + (255,) if d < grass_depth(x) - 1 else GRASS2 + (255,) if d < grass_depth(x) else e.getpixel((x, y)))
put(20, up)
put(21, up.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
# 22: a ledge of planks. 23: a moving platform
im = new()
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 15, 4), fill=WOOD)
d.line((0, 0, 15, 0), fill=WOOD3)
d.line((0, 5, 15, 5), fill=WOOD2)
d.line((7, 0, 7, 4), fill=WOOD2)
d.rectangle((3, 6, 4, 9), fill=WOOD2)
put(22, im)
im = new()
d = ImageDraw.Draw(im)
d.rectangle((0, 0, 15, 7), fill=(112, 124, 150))
d.line((0, 0, 15, 0), fill=(176, 188, 210))
d.line((0, 7, 15, 7), fill=(64, 70, 96))
d.line((0, 0, 0, 7), fill=(64, 70, 96))
for x in (4, 11):
    d.point((x, 3), fill=(210, 220, 236))
put(23, im)
# 24-27: tufts of grass, 28-29: flowers, 30: a mushroom, 31: a stone
for i in range(4):
    r, im = random.Random(i + 30), new()
    for x in range(2, 14):
        h = r.randrange(0, 6)
        for y in range(h):
            im.putpixel((x, T - 1 - y), (GRASS3 if y == h - 1 else GRASS2 if x % 2 else GRASS) + (255,))
    put(24 + i, im)
for i, c in enumerate(((240, 112, 128), (250, 226, 120))):
    im = new()
    d = ImageDraw.Draw(im)
    d.line((8, 15, 8, 10), fill=GRASS2)
    d.point((10, 12), fill=GRASS)
    d.rectangle((7, 6, 9, 10), fill=c)
    d.rectangle((6, 7, 10, 9), fill=c)
    d.point((8, 8), fill=(255, 255, 255))
    put(28 + i, im)
im = new()
d = ImageDraw.Draw(im)
d.rectangle((7, 11, 9, 15), fill=(236, 222, 200))
d.ellipse((3, 5, 13, 13), fill=(204, 70, 72))
d.rectangle((3, 11, 13, 13), fill=(0, 0, 0, 0))
d.rectangle((7, 11, 9, 15), fill=(236, 222, 200))
d.point([(6, 8), (10, 7), (8, 10)], fill=(255, 238, 228))
put(30, im)
im = new()
d = ImageDraw.Draw(im)
d.ellipse((3, 9, 13, 18), fill=(132, 134, 152))
d.arc((3, 9, 13, 18), 190, 300, fill=(176, 180, 198))
put(31, im)
# 32-35: the wall at the back of the cave, 36-39: hanging roots and crystals
for i in range(4):
    r, im = random.Random(i + 50), new(fill=WALL)
    d = ImageDraw.Draw(im)
    for _ in range(3 + i):
        x, y = r.randrange(T - 4), r.randrange(T - 3)
        d.rectangle((x, y, x + r.randrange(2, 5), y + 1), fill=r.choice((WALL2, WALL3)))
    put(32 + i, im)
for i in range(2):
    r, im = random.Random(i + 60), new()
    for x in range(3, 14, 3):
        for y in range(r.randrange(3, 12)):
            im.putpixel((x + (y // 3) % 2, y), (EARTH2 if y % 4 else GRASS2) + (255,))
    put(36 + i, im)
for i, c in enumerate(((116, 214, 236), (206, 134, 240))):
    im = new()
    d = ImageDraw.Draw(im)
    for x, h, w in ((4, 7, 2), (8, 12, 2), (12, 6, 1)):
        d.polygon([(x - w, 15), (x - w, 15 - h + 2), (x, 15 - h), (x + w, 15 - h + 2), (x + w, 15)], fill=c)
        d.line((x - w, 15, x - w, 15 - h + 2), fill=(255, 255, 255))
    put(38 + i, im)
# 40: a sign, 41: a coin, 42: where the hero starts
im = new()
d = ImageDraw.Draw(im)
d.rectangle((7, 9, 8, 15), fill=WOOD2)
d.rectangle((1, 2, 14, 9), fill=WOOD)
d.rectangle((1, 2, 14, 9), outline=WOOD2)
for y, x in ((4, 11), (6, 9)):
    d.line((4, y, x, y), fill=WOOD2)
put(40, im)
im = new()
d = ImageDraw.Draw(im)
d.ellipse((3, 2, 12, 13), fill=GOLD, outline=GOLD2)
d.line((7, 5, 7, 10), fill=GOLD2)
d.point([(5, 5), (5, 6)], fill=(255, 246, 200))
put(41, im)
im = new()
d = ImageDraw.Draw(im)
d.line((4, 1, 4, 15), fill=WOOD2)
d.polygon([(5, 1), (13, 4), (5, 8)], fill=(230, 90, 90))
put(42, im)
# 48, 56: a door, two tiles high
im = new(T, T * 2)
d = ImageDraw.Draw(im)
d.ellipse((0, 0, 15, 20), fill=(104, 100, 122))
d.rectangle((0, 10, 15, 31), fill=(104, 100, 122))
d.ellipse((2, 2, 13, 20), fill=WOOD2)
d.rectangle((2, 11, 13, 31), fill=WOOD2)
for x in (3, 6, 9, 12):
    d.line((x, 6, x, 31), fill=WOOD)
d.rectangle((10, 18, 11, 19), fill=GOLD)
sheet.paste(im, (0, 6 * T))
# 50, 51, 58, 59 ...: a round tree of 3 x 3 tiles
im = new(T * 3, T * 3)
d = ImageDraw.Draw(im)
d.rectangle((21, 28, 27, 47), fill=WOOD2)
d.line((22, 28, 22, 47), fill=WOOD)
for x, y, r, c in ((24, 18, 17, GRASS2), (14, 22, 11, GRASS2), (34, 22, 11, GRASS2), (22, 15, 13, GRASS), (13, 20, 7, GRASS), (32, 19, 7, GRASS), (18, 10, 6, GRASS3)):
    d.ellipse((x - r, y - r * 0.9, x + r, y + r * 0.9), fill=c)
sheet.paste(im, (2 * T, 6 * T))
sheet.save(os.path.join(OUT, "hills.png"), optimize=True)

# mountains far away, in tiles too: 20 x 6 of them
far = new(320, 96)
d = ImageDraw.Draw(far)
for k, (c, base, tall) in enumerate((((132, 158, 200), 30, 22), ((108, 138, 180), 52, 18), ((92, 130, 150), 72, 10))):
    for x in range(320):
        a = x * math.tau / 320
        y = base - tall * (0.5 * math.sin(a * (2 + k) + k * 2) + 0.32 * math.sin(a * (5 + k * 2) + 1) + 0.18 * abs(math.sin(a * 8 + k)))
        d.line((x, y, x, 95), fill=c)
        if k == 0 and y < 20:
            d.line((x, y, x, y + (20 - y) * 0.6), fill=(224, 234, 246))
far.save(os.path.join(OUT, "far.png"), optimize=True)
# the sky, as the background picture of levels
sky = Image.new("RGB", (64, 128))
for y in range(128):
    k = y / 127
    for x in range(64):
        sky.putpixel((x, y), tuple(int(a + (b - a) * k) // 4 * 4 for a, b in zip((96, 162, 226), (222, 232, 226))))
sky.save(os.path.join(OUT, "sky.png"), optimize=True)

p = Project(8, external=True, grid=T, colour="#20182A", level_colour="#2A2236")
A = p.tileset("Hills", "hills.png", sheet.width, sheet.height, T)
F = p.tileset("Far", "far.png", 320, 96, T)
p.fields = [p.field("title", "String")]
plain = {"fillOpacity": 0, "lineOpacity": 0}   # only their pictures
start = p.entity("Start", 16, 16, "#FF6060", [], p.rect(A, 42), pivotX=0.5, pivotY=1)
coin = p.entity("Coin", 16, 16, "#FFD050", [p.field("worth", "Int", null=False, defaultOverride={"id": "V_Int", "params": [1]})], p.rect(A, 41), pivotX=0.5, pivotY=0.5, exportToToc=True, **plain)
sign = p.entity("Sign", 16, 16, "#C09060", [p.field("words", "Text")], p.rect(A, 40), pivotX=0.5, pivotY=1, **plain)
door = p.entity("Door", 16, 32, "#A07850", [p.field("target", "EntityRef", symmetricalRef=True, allowedRefs="OnlySame")], p.rect(A, 48, 1, 2), pivotX=0.5, pivotY=1, **plain)
plat = p.entity("Platform", 48, 8, "#9098B0", [p.field("path", "Point", True, editorDisplayMode="PointPath"), p.field("speed", "Float", null=False, defaultOverride={"id": "V_Float", "params": [32]})],
                {**p.rect(A, 23), "h": 8}, tileRenderMode="Repeat", tags=["solid"], **plain)
things = p.layer("Things", "Entities")
ground = p.layer("Ground", "IntGrid", A, [(1, "earth", "#7E523E", 1), (2, "slope_up", "#62B254", 1), (3, "slope_down", "#48924A", 1), (4, "ledge", "#CE9A62", 0)], ["land"])
plants = p.layer("Plants", "AutoLayer", A, source=ground)
trees = p.layer("Trees", "Tiles", A)
wall = p.layer("Wall", "IntGrid", A, [(1, "wall", "#42384E")])
hills = p.layer("Mountains", "Tiles", F, parallaxFactorX=0.6, parallaxFactorY=0.6, parallaxScaling=False)
LAND, NONE = 2000, -1000001
out = {"outOfBoundsValue": 1}
rules = [([16 + i], [LAND if k in b else 1 if k == 4 else -LAND if k == a else 0 for k in range(9)], out) for i, (a, b) in enumerate(((2, (1, 5)), (8, (7, 5)), (6, (7, 3)), (0, (1, 3))))]
p.rules(ground, "Corners", rules)
rules = [([m], [0, LAND if m & 1 else -LAND, 0, LAND if m & 8 else -LAND, 1, LAND if m & 2 else -LAND, 0, LAND if m & 4 else -LAND, 0], out) for m in range(16)]
p.rules(ground, "Earth", rules + [([20], [2], {}), ([21], [3], {}), ([22], [4], {})])
top = [0, 0, 0, 0, NONE, 0, 0, 1, 0]
p.rules(plants, "On the ground", [([28, 29, 31], top, {"chance": 0.12, "breakOnMatch": True}), ([24, 25, 26, 27], top, {"chance": 0.55, "flipX": True})])
p.rules(plants, "Below it", [([36, 37], [0, 1, 0, 0, NONE, 0, 0, 0, 0], {"chance": 0.3})])
p.rules(wall, "Wall", [([32, 33, 34, 35], [1], {})])


def land(w, h, heights, holes=(), ceiling=None):
    """heights: how much earth there is in each column, given as (column, height) with slopes between."""
    g = [[0] * w for _ in range(h)]
    tall, last = [], heights[0][1]
    want = dict(heights)
    goal = last
    for x in range(w):
        goal = want.get(x, goal)
        if x > 0 and last != goal:
            last += 1 if goal > last else -1
        tall.append(last)
    for x in range(w):
        for y in range(h - tall[x], h):
            g[y][x] = 1
        if x + 1 < w and tall[x + 1] > tall[x]:
            g[h - tall[x] - 1][x] = 2
        if x > 0 and tall[x - 1] > tall[x]:
            g[h - tall[x] - 1][x] = 3 if g[h - tall[x] - 1][x] == 0 else 1
        if ceiling:
            for y in range(ceiling[x % len(ceiling)]):
                g[y][x] = 1
    for x0, x1, y0, y1, v in holes:
        for x in range(x0, x1):
            for y in range(y0, y1):
                g[y][x] = v
    return g


def mountains(w, h):
    return [(x, y + h - 9, min(y, 5) * 20 + x % 20, 0) for x in range(w) for y in range(9)]


def tree(x, y):
    return [(x + i, y - 3 + j, (6 + j) * COLS + 2 + i) for i in range(3) for j in range(3)]


def tops(g):
    """For each column the first row that is solid."""
    return [next((y for y in range(len(g)) if g[y][x] in (1, 2, 3)), len(g)) for x in range(len(g[0]))]


cave_door, ruin_door, words = p.iid(), p.iid(), "Hold jump to jump higher"
at = lambda e, x, y, **f: p.thing(e, x * T + T // 2, y * T, {k: v for k, v in f.items() if k not in ("iid",)}, iid=f.get("iid"))
coins = lambda *places: [p.thing(coin, x * T + 8, y * T + 8, {"worth": 5 if len(q) else 1}) for x, y, *q in places]

m = land(44, 18, [(0, 9), (2, 4), (12, 7), (18, 4), (29, 4), (36, 6)], [(26, 29, 13, 18, 0), (7, 11, 8, 9, 4), (20, 24, 10, 11, 4), (21, 23, 7, 8, 4)])
t = tops(m)
p.level("Meadow", 0, 0, 704, 288, {"Ground": m, "Mountains": mountains(44, 18), "Trees": tree(3, t[4]) + tree(17, t[19]) + tree(31, t[32]),
        "Things": [at(start, 5, t[5]), at(sign, 8, t[8], words="Arrows or A and D to run, SPACE to jump"), at(sign, 24, t[24], words="Down here is a cave of its own: another level, in a file of its own")]
        + coins((8, 7), (9, 7), (10, 7), (14, 8), (15, 8), (20, 9), (21, 6, 5), (22, 6, 5), (23, 9), (27, 12), (27, 14), (33, 9), (39, 9), (40, 9))},
        picture="sky.png", place="Cover", fields={"title": "The meadow"})
c = land(56, 18, [(0, 14), (3, 3), (16, 5), (22, 5), (26, 3), (33, 3), (44, 5), (48, 9), (53, 14)], [(10, 13, 0, 3, 0), (18, 22, 9, 10, 4), (28, 40, 15, 17, 0), (29, 32, 15, 16, 0)], [3, 3, 4, 4, 3, 2, 3, 3, 4, 3, 3, 2, 3])
for x in range(10, 13):
    c[0][x] = c[1][x] = c[2][x] = c[3][x] = 0
for y in range(18):
    c[y][0] = c[y][55] = 1   # walls at both ends
t = [next(y for y in range(8, 18) if c[y][x] in (1, 2, 3)) for x in range(56)]
back = [[1] * 56 for _ in range(18)]
p.level("Cave", 256, 288, 896, 288, {"Ground": c, "Wall": back,
        "Things": [at(sign, 25, t[25], words="The bridge moves along the points that were set in LDtk"), p.thing(plat, 27 * T, 14 * T, {"path": [(33, 14), (37, 10)], "speed": 40}),
                   at(door, 46, t[46], target=ruin_door, iid=cave_door)]
        + coins((6, 13), (7, 13), (18, 8), (19, 8), (20, 8), (21, 8), (31, 11), (34, 11), (36, 8, 5), (42, 11))}, fields={"title": "The cave"})
r = land(34, 18, [(0, 6), (6, 3), (14, 5), (20, 3), (27, 6), (31, 10)], [(9, 13, 11, 12, 4), (13, 17, 8, 9, 4), (18, 22, 5, 6, 4), (24, 27, 7, 8, 4)])
t = tops(r)
p.level("Hilltop", 704, 0, 544, 288, {"Ground": r, "Mountains": mountains(34, 18), "Trees": tree(22, t[23]) + tree(7, t[8]),
        "Things": [at(door, 28, t[28], target=cave_door, iid=ruin_door), at(sign, 4, t[4], words="Doors know each other: an EntityRef field, even into another level")]
        + coins((10, 10), (11, 10), (14, 7), (15, 7), (19, 4, 5), (20, 4, 5), (25, 6), (26, 6))}, picture="sky.png", place="Cover", fields={"title": "The hilltop"})
p.save(os.path.join(OUT, "hills.ldtk"))
print("written to", OUT)
