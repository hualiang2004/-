"""把 export.gd 写出来的高低、水和物件画成一张手绘样子的地图，给地图页当底图。

python3 paint.py 数据目录 输出目录
写出两张图，都盖住整张大地图：map.webp 是画好的地形，没去过的地方由游戏里的着色器盖住；
map_lines.webp 是黑底白线的马路和山脊，没去过的地方只看得到这个。
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

SCALE = 2  # 画的时候一米几个像素，最后缩到一米一个
INK = (38, 34, 36)

work, out = sys.argv[1:3]
info = json.load(open(os.path.join(work, "map.json")))
CORNER = np.array(info["corner"])
WIDE, DEEP = (int(v) for v in info["size"])
CELL = np.array(info["cell"])
COLUMNS, ROWS = info["columns"], info["rows"]
rng = np.random.default_rng(7)
dice = random.Random(7)


def spread(field, size):
    """放大到 size（宽、高），用平滑插值。"""
    return np.asarray(Image.fromarray(field.astype(np.float32), "F").resize(size, Image.BICUBIC))


def blur(field, radius):
    """高斯模糊，radius 是像素。"""
    reach = int(radius * 3) + 1
    wave = np.exp(-0.5 * (np.arange(-reach, reach + 1) / radius) ** 2)
    wave /= wave.sum()
    for axis in (0, 1):
        moved = np.moveaxis(np.pad(field, [(reach, reach) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis, 0)
        field = np.moveaxis(sum(w * moved[i:moved.shape[0] - 2 * reach + i] for i, w in enumerate(wave)), 0, axis)
    return field


def noise(step, layers=3):
    """一米一个点的随机起伏，大约 -1 到 1，step 是最大那层的格子有几米。"""
    total = np.zeros((DEEP, WIDE), np.float32)
    for i in range(layers):
        grid = max(2, round(step / 2 ** i))
        seed = rng.normal(size=(DEEP // grid + 3, WIDE // grid + 3)).astype(np.float32)
        total += spread(seed, (seed.shape[1] * grid, seed.shape[0] * grid))[grid:grid + DEEP, grid:grid + WIDE] * 0.55 ** i
    return total / 1.4


def ramp(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def over(base, ink, amount):
    return base + (np.asarray(ink, np.float32) - base) * amount[..., None]


# ---- 一米一个点：地色、明暗、等高线、水 ----

grain = int(info["grain"])
height = spread(np.fromfile(os.path.join(work, "height.bin"), "f4").reshape(DEEP // grain, WIDE // grain), (WIDE, DEEP))
water = spread(np.fromfile(os.path.join(work, "water.bin"), "f4").reshape(DEEP // grain, WIDE // grain), (WIDE, DEEP)) + noise(14, 2) * 1.2
cover = np.asarray(Image.open("assets/world/ground.png").convert("RGBA"), np.float32)[..., :3] / 255

# 地界不走直线：先把坐标推歪，再在相邻四格之间掺颜色。
ys, xs = np.mgrid[0:DEEP, 0:WIDE].astype(np.float32)
column = (xs + noise(90) * 26) / CELL[0] - 0.5
row = (ys + noise(90) * 26) / CELL[1] - 0.5
left, top = np.floor(column).astype(int), np.floor(row).astype(int)
right_part, low_part = ramp(0.36, 0.64, column - left), ramp(0.38, 0.62, row - top)
lands = np.array([[ord(info["cells"][y * COLUMNS + x]["land"]) for x in range(COLUMNS)] for y in range(ROWS)])
dirt, turf, lush = (np.zeros((128, 3), np.float32), np.zeros((128, 3), np.float32), np.zeros(128, np.float32))
for name, land in info["lands"].items():
    dirt[ord(name)], turf[ord(name)], lush[ord(name)] = rgb(land["dirt"]), rgb(land["turf"]), land["lush"]


def mix_cells(table):
    total = 0
    for dx, dy, part in ((0, 0, (1 - right_part) * (1 - low_part)), (1, 0, right_part * (1 - low_part)), (0, 1, (1 - right_part) * low_part), (1, 1, right_part * low_part)):
        kind = lands[np.clip(top + dy, 0, ROWS - 1), np.clip(left + dx, 0, COLUMNS - 1)]
        total = total + table[kind] * (part[..., None] if table.ndim == 2 else part)
    return total


grassy = np.clip(mix_cells(lush) * 0.55 + blur(cover[..., 1], 2.5) * 0.5 + noise(34) * 0.1, 0, 1)
paint = mix_cells(dirt) * (1 - grassy[..., None]) + mix_cells(turf) * grassy[..., None]
# 比游戏里亮一些、淡一些，像水彩铺在纸上。
paint = paint * 0.86 + np.array([196, 186, 160], np.float32) * 0.24
paint *= 1 + (noise(70) * 0.05 + noise(12, 2) * 0.025)[..., None]
paint = over(paint, (170, 140, 104), blur(cover[..., 0], 1.2) * 0.35)

soft = blur(height, 1.6)
slope_y, slope_x = np.gradient(soft)
light = np.clip((slope_x + slope_y) * 0.75, -1, 1)
lit, dark = np.clip(light, 0, 1), np.clip(-light, 0, 1)
paint = over(paint, (250, 236, 200), lit * 0.42)
paint = over(paint, (46, 42, 64), dark * 0.62)
steps = soft / 2.5
near = np.abs(steps - np.round(steps)) / np.maximum(np.hypot(slope_x, slope_y) / 2.5, 1e-4)
paint = over(paint, INK, np.clip(1.1 - near, 0, 1) * (soft > 1.6) * 0.26)

wet = ramp(-0.6, 0.6, water)
sea = over(np.broadcast_to(np.array([112, 172, 190], np.float32), paint.shape), (58, 118, 150), ramp(2, 22, water))
sea = sea * (1 + (noise(40) * 0.03)[..., None])
for far, amount in ((4.5, 0.55), (10.5, 0.34), (18, 0.2)):
    sea = over(sea, (214, 236, 238), np.clip(1.2 - np.abs(water - far), 0, 1) * amount)
paint = over(paint, (222, 206, 164), ramp(-7, -1, water) * 0.6)
paint = paint * (1 - wet[..., None]) + sea * wet[..., None]
paint = over(paint, (34, 62, 84), np.clip(1.3 - np.abs(water), 0, 1) * 0.8)

# ---- 放大一倍，画田、路、房子、树和山 ----

picture = Image.fromarray(np.clip(paint, 0, 255).astype(np.uint8)).resize((WIDE * SCALE, DEEP * SCALE), Image.BICUBIC)
pen = ImageDraw.Draw(picture, "RGBA")
lines = Image.new("L", picture.size, 0)
chalk = ImageDraw.Draw(lines)


def spot(x, z):
    return ((x - CORNER[0]) * SCALE, (z - CORNER[1]) * SCALE)


def shake(points, much):
    return [(x + dice.uniform(-much, much), y + dice.uniform(-much, much)) for x, y in points]


def stroke(canvas, points, ink, width):
    """直的两段在格子中间接头，那一头画圆；弯道两头都在格子边上，不用。"""
    canvas.line(points, fill=ink, width=width, joint="curve")
    if len(points) == 2:
        x, y = points[0]
        r = width / 2 - 0.5
        canvas.ellipse((x - r, y - r, x + r, y + r), fill=ink)


for x0, z0, x1, z1 in info["crops"]:
    a, b = spot(x0, z0), spot(x1, z1)
    pen.rectangle((*a, *b), fill=(206, 172, 88, 235), outline=(*INK, 200), width=2)
    for x in range(int(a[0]) + 6, int(b[0]) - 2, 8):
        pen.line(shake([(x, a[1] + 4), (x, b[1] - 4)], 1.0), fill=(142, 106, 50, 190), width=2)

WAYS = ((0, -1), (1, 0), (0, 1), (-1, 0))
roads = []
for index, cell in enumerate(info["cells"]):
    arms = cell["arms"]
    middle = CORNER + (np.array([index % COLUMNS, index // COLUMNS]) + 0.5) * CELL
    ends = [WAYS[i] for i in range(4) if arms[i]]
    if len(ends) == 2 and ends[0][0] * ends[1][0] + ends[0][1] * ends[1][1] == 0:
        turn = np.array(ends[0]) + np.array(ends[1])
        bend = info["bend"]
        line = [middle + (0, turn[1] * CELL[1] / 2)]
        line += [middle + turn * bend - np.array([math.cos(a) * turn[0], math.sin(a) * turn[1]]) * bend for a in np.linspace(0, math.pi / 2, 12)]
        line += [middle + (turn[0] * CELL[0] / 2, 0)]
        roads.append((cell["paved"], [spot(*at) for at in line]))
    else:
        roads += [(cell["paved"], [spot(*middle), spot(*(middle + np.array(way) * CELL / 2))]) for way in ends]
for layer in range(2):
    for paved, line in roads:
        if layer == 0:
            stroke(pen, line, (*INK, 255) if paved else (112, 82, 54, 255), 25 if paved else 19)
        else:
            stroke(pen, line, (232, 216, 176, 255) if paved else (196, 160, 112, 255), 17 if paved else 12)
        stroke(chalk, line, 255, 18 if paved else 12)

ROOFS = ((178, 92, 70), (150, 106, 82), (120, 126, 134), (186, 150, 104), (104, 122, 128))
for corners in info["roofs"]:
    shape = [spot(*at) for at in corners]
    tone = dice.choice(ROOFS)
    pen.polygon([(x + 6, y + 7) for x, y in shape], fill=(30, 24, 34, 110))
    pen.polygon(shape, fill=tone, outline=INK, width=3)
    a, b, c, d = (np.array(at) for at in shape)
    if np.hypot(*(b - a)) < np.hypot(*(c - b)):
        a, b, c, d = b, c, d, a
    # 屋脊：亮的一半和暗的一半。
    pen.polygon([tuple((a + d) / 2), tuple((b + c) / 2), tuple(c), tuple(d)], fill=(30, 24, 34, 60))
    pen.line([tuple((a + d) / 2), tuple((b + c) / 2)], fill=(*INK, 200), width=2)

# 树挑着画，太密就糊成一片。
taken = set()
trees = []
dice.shuffle(info["trees"])
for kind, x, z in info["trees"]:
    gap = 5.0 if kind == "bush" else 9.0
    key = (int(x // gap), int(z // gap), kind == "bush")
    index = min(ROWS - 1, int((z - CORNER[1]) // CELL[1])) * COLUMNS + min(COLUMNS - 1, int((x - CORNER[0]) // CELL[0]))
    if key in taken or kind == "bush" and dice.random() < 0.4:
        continue
    taken.add(key)
    trees.append((z, x, kind, info["cells"][index]["land"]))
PINE = {"S": ((206, 222, 230), (128, 158, 172)), "N": ((74, 112, 78), (42, 72, 58)), "M": ((96, 122, 82), (62, 84, 66))}
LEAF = {"B": ((196, 170, 78), (146, 118, 52)), "F": ((112, 146, 82), (72, 104, 62)), "J": ((176, 148, 84), (124, 98, 58)), "X": ((170, 146, 90), (122, 96, 62))}
for z, x, kind, land in sorted(trees):
    px, py = spot(x, z)
    size = dice.uniform(0.85, 1.15)
    if kind == "bush":
        tone = LEAF.get(land, ((112, 134, 82), (78, 100, 62)))
        if land in "SD":
            continue
        r = 3.6 * size
        pen.ellipse((px - r, py - r * 0.8, px + r, py + r * 0.8), fill=(*tone[1], 220))
    elif land == "D":
        tall = 15 * size
        for reach, turn in ((1, 0), (0.55, 5), (0.7, -4)):
            pen.line([(px + turn * 0.2, py - tall * reach * 0.4), (px + turn, py - tall * reach)], fill=(*INK, 235), width=2)
        pen.line([(px, py), (px, py - tall)], fill=(*INK, 235), width=3)
    elif kind == "pine" or land == "S":
        lit_tone, dark_tone = PINE.get(land, ((92, 126, 84), (58, 86, 66)))
        tall, half = 20 * size, 7.5 * size
        pen.ellipse((px - half, py - 3, px + half + 5, py + 4), fill=(30, 24, 34, 80))
        pen.polygon([(px - half, py), (px, py - tall), (px + half, py)], fill=lit_tone, outline=INK, width=2)
        pen.polygon([(px + 1, py - 2), (px + 1, py - tall + 4), (px + half - 2, py - 2)], fill=dark_tone)
    else:
        lit_tone, dark_tone = LEAF.get(land, ((116, 148, 88), (74, 106, 66)))
        r = 7.6 * size
        pen.ellipse((px - r + 3, py - r * 0.4, px + r + 5, py + r + 1), fill=(30, 24, 34, 80))
        pen.ellipse((px - r, py - r, px + r, py + r), fill=INK)
        r -= 1.8
        pen.ellipse((px - r, py - r, px + r, py + r), fill=dark_tone)
        pen.ellipse((px - r, py - r, px + r * 0.5, py + r * 0.4), fill=lit_tone)

# 山脊：一座挨一座的山头，隧道那里留口子。
peaks = []
ridge = [CORNER + (np.array(at) + 0.5) * CELL for at in info["ridge"]]
gate = CORNER + (np.array(info["tunnel"]) + 0.5) * CELL
ridge = [np.array([ridge[0][0], CORNER[1]])] + ridge + [np.array([CORNER[0] + WIDE, ridge[-1][1]])]
for a, b in zip(ridge, ridge[1:]):
    far = float(np.hypot(*(b - a)))
    down = abs(b[1] - a[1]) > abs(b[0] - a[0])
    for i in range(int(far // 17)):
        at = a + (b - a) * ((i + 0.5) * 17 / far)
        if down:
            # 竖着的一段两座两座错开，不然叠成一条锯齿。
            at = at + ((i % 2 - 0.5) * 30, 0)
        if abs(at[0] - gate[0]) > 17 or abs(at[1] - gate[1]) > 30:
            peaks.append((at[1] + dice.uniform(-5, 5), at[0] + dice.uniform(-3, 3), dice.uniform(0.8, 1.25)))
for z, x, size in sorted(peaks):
    px, py = spot(x, z + 12)
    tall, half = 58 * size, 34 * size
    top_at = (px + dice.uniform(-5, 5), py - tall)
    west, east = (px - half, py), (px + half, py)
    ledge = (px + half * 0.12, py - tall * 0.5)
    snowy = z < CORNER[1] + CELL[1] * 3.2
    pen.polygon([west, (px - half * 0.4, py - tall * 0.55), top_at, (px + half * 0.55, py - tall * 0.45), east], fill=(168, 158, 142))
    pen.polygon([top_at, (px + half * 0.55, py - tall * 0.45), east, (px + half * 0.1, py), ledge], fill=(104, 96, 100))
    if snowy:
        pen.polygon([top_at, (px - half * 0.3, py - tall * 0.68), (px - half * 0.08, py - tall * 0.6), (px + half * 0.06, py - tall * 0.7), (px + half * 0.3, py - tall * 0.7)], fill=(236, 242, 244))
    for i in range(4):
        start = (px + half * (0.22 + i * 0.16), py - tall * (0.62 - i * 0.14))
        pen.line([start, (start[0] + half * 0.12, py - tall * 0.05)], fill=(*INK, 130), width=2)
    outline = [west, (px - half * 0.4, py - tall * 0.55), top_at, (px + half * 0.55, py - tall * 0.45), east]
    pen.line(outline, fill=INK, width=4, joint="curve")
    chalk.polygon(outline, fill=0)
    chalk.line(outline, fill=150, width=5, joint="curve")

done = np.asarray(picture.resize((WIDE, DEEP), Image.LANCZOS), np.float32)
# 纸纹，还有往四边压暗一点。
done = done * (1 + (rng.normal(size=(DEEP, WIDE)).astype(np.float32) * 0.012 + noise(5, 1) * 0.008)[..., None])
Image.fromarray(np.clip(done, 0, 255).astype(np.uint8)).save(os.path.join(out, "map.webp"), quality=88, method=6)
lines.resize((WIDE, DEEP), Image.LANCZOS).convert("RGB").save(os.path.join(out, "map_lines.webp"), quality=70, method=6)
print("画好了：", ", ".join("%s %d KB" % (name, os.path.getsize(os.path.join(out, name)) // 1024) for name in ("map.webp", "map_lines.webp")))
