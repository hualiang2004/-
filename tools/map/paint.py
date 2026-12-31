"""把 export.gd 写出来的高低、水和物件画成一张等高线地图，给地图页当底图。

python3 paint.py 数据目录 输出目录
写出两张图，都盖住整张大地图：map.webp 是画好的地形，没去过的地方由游戏里的着色器盖住；
map_lines.webp 是黑底白线的马路和山脊的等高线，没去过的地方只看得到这个。
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

SCALE = 4  # 画的时候一米几个像素
SHARP = 2048  # 最后存成多大
INK = (30, 22, 8)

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
# 地图不是方的，空着的格子照最近的那一格上色，反正去不了，游戏里一直盖着。
lands = np.array([[ord(min(info["cells"], key=lambda cell: (cell["at"][0] - x) ** 2 + (cell["at"][1] - y) ** 2)["land"]) for x in range(COLUMNS)] for y in range(ROWS)])
dirt, turf, lush = (np.zeros((128, 3), np.float32), np.zeros((128, 3), np.float32), np.zeros(128, np.float32))
for name, land in info["lands"].items():
    dirt[ord(name)], turf[ord(name)], lush[ord(name)] = rgb(land["dirt"]), rgb(land["turf"]), land["lush"]


def mix_cells(table):
    total = 0
    for dx, dy, part in ((0, 0, (1 - right_part) * (1 - low_part)), (1, 0, right_part * (1 - low_part)), (0, 1, (1 - right_part) * low_part), (1, 1, right_part * low_part)):
        kind = lands[np.clip(top + dy, 0, ROWS - 1), np.clip(left + dx, 0, COLUMNS - 1)]
        total = total + table[kind] * (part[..., None] if table.ndim == 2 else part)
    return total


# 山脊在游戏里是一道过不去的墙，这里当成一条真的山堆上去，等高线自己就密了。隧道那里留个豁口。
ridge = [CORNER + (np.array(at) + 0.5) * CELL for at in info["ridge"]]
gate = CORNER + (np.array(info["tunnel"]) + 0.5) * CELL
ridge = [np.array([ridge[0][0], CORNER[1] - 60])] + ridge + [np.array([CORNER[0] + WIDE + 60, ridge[-1][1]])]
bent_x, bent_y = xs + CORNER[0] + noise(110) * 24, ys + CORNER[1] + noise(110) * 24
away = np.full((DEEP, WIDE), 1e6, np.float32)
for a, b in zip(ridge, ridge[1:]):
    way = b - a
    along = np.clip(((bent_x - a[0]) * way[0] + (bent_y - a[1]) * way[1]) / (way @ way), 0, 1)
    away = np.minimum(away, np.hypot(bent_x - a[0] - along * way[0], bent_y - a[1] - along * way[1]))
wall = np.exp(-(away / 27) ** 2) * (30 + noise(46) * 11)
wall *= ramp(12, 40, np.hypot(xs + CORNER[0] - gate[0], (ys + CORNER[1] - gate[1]) * 0.45))
# 平地上也有一点起伏，不然大片大片没有线。
rough = blur(height, 2.2) + wall + noise(120, 4) * 2.6 + noise(38, 3) * 0.7

# ---- 上色：低处深褐，高处浅黄，各处只带一点自己的颜色 ----

high = np.clip(rough / 30, 0, 1) ** 0.75
paint = np.array([66, 51, 20], np.float32) + (np.array([172, 154, 112], np.float32) - np.array([66, 51, 20], np.float32)) * high[..., None]
grassy = np.clip(mix_cells(lush) * 0.6 + noise(34) * 0.12, 0, 1)
own = mix_cells(dirt) * (1 - grassy[..., None]) + mix_cells(turf) * grassy[..., None]
paint = paint * 0.76 + own * 0.24 * (0.55 + 0.6 * high[..., None])
paint *= 1 + (noise(70) * 0.07 + noise(9, 2) * 0.03)[..., None]

slope_y, slope_x = np.gradient(rough)
light = np.clip((slope_x + slope_y) * 0.55, -1, 1)
paint = over(paint, (226, 206, 150), np.clip(light, 0, 1) * 0.22)
paint = over(paint, (18, 12, 6), np.clip(-light, 0, 1) * 0.5)

wet = ramp(-0.6, 0.6, water)
sea = over(np.broadcast_to(np.array([72, 98, 108], np.float32), paint.shape), (44, 68, 82), ramp(2, 24, water))
sea = sea * (1 + (noise(30) * 0.05)[..., None])
paint = over(paint, (24, 18, 8), ramp(-9, -1, water) * 0.45)
paint = paint * (1 - wet[..., None]) + sea * wet[..., None]

# ---- 放大，画等高线、树林、田、房子和路 ----

BIG = (WIDE * SCALE, DEEP * SCALE)


def contours(field, step, width):
    """等高线，返回 0 到 1 的深浅。width 是线有几个像素宽。"""
    rows, cols = np.gradient(field)
    part = field / step
    return np.clip(width * 0.5 + 0.5 - np.abs(part - np.round(part)) / np.maximum(np.hypot(rows, cols) / step, 1e-5), 0, 1)


large = spread(rough, BIG)
dry = 1 - spread(wet, BIG)
paint = np.asarray(Image.fromarray(np.clip(paint, 0, 255).astype(np.uint8)).resize(BIG, Image.BICUBIC), np.float32)
paint = over(paint, INK, contours(large, 2.0, 1.8) * dry * 0.62)
paint = over(paint, INK, contours(large, 10.0, 3.4) * dry * 0.5)
paint = over(paint, (150, 178, 180), np.clip(2.4 - np.abs(spread(water, BIG)) * SCALE, 0, 1) * 0.55)
picture = Image.fromarray(np.clip(paint, 0, 255).astype(np.uint8))
pen = ImageDraw.Draw(picture, "RGBA")
# 没去过的地方：山脊的等高线淡淡的，马路再画上去。
chalk_field = contours(large, 6.0, 3.0) * np.clip(spread(wall, BIG) / 9, 0, 1) * 105
lines = Image.fromarray(chalk_field.astype(np.uint8))
chalk = ImageDraw.Draw(lines)
del paint, large, dry, chalk_field


def spot(x, z):
    return ((x - CORNER[0]) * SCALE, (z - CORNER[1]) * SCALE)


# 树林是一片一片深色的碎点，不一棵棵画。
dice.shuffle(info["trees"])
for kind, x, z in info["trees"]:
    if kind == "bush" and dice.random() < 0.6:
        continue
    px, py = spot(x + dice.uniform(-3, 3), z + dice.uniform(-3, 3))
    size = dice.uniform(5, 11) if kind != "bush" else dice.uniform(3, 5)
    blot = [(px + math.cos(t) * size * dice.uniform(0.45, 1.15), py + math.sin(t) * size * dice.uniform(0.45, 1.15)) for t in np.linspace(0, math.tau, 8)[:-1]]
    pen.polygon(blot, fill=(26, 24, 8, 120))

for x0, z0, x1, z1 in info["crops"]:
    a, b = spot(x0, z0), spot(x1, z1)
    for x in range(int(a[0]) + 8, int(b[0]) - 4, 14):
        pen.line([(x + dice.uniform(-2, 2), a[1] + dice.uniform(0, 14)), (x + dice.uniform(-2, 2), b[1] - dice.uniform(0, 14))], fill=(196, 164, 88, 120), width=4)

for corners in info["roofs"]:
    # 缩小一点、各歪各的，不然一个镇子就是一张棋盘。
    shape = np.array([spot(*at) for at in corners])
    middle, turn = shape.mean(axis=0) + (dice.uniform(-16, 16), dice.uniform(-16, 16)), dice.uniform(-0.45, 0.45)
    spin = np.array([[math.cos(turn), math.sin(turn)], [-math.sin(turn), math.cos(turn)]])
    shape = [tuple(at) for at in (shape - shape.mean(axis=0)) @ spin * dice.uniform(0.5, 0.72) + middle]
    pen.polygon(shape, fill=(40, 30, 12, 170))
    pen.line(shape + shape[:2], fill=(170, 146, 92, 130), width=3)

# 路是细细的一条，带一点点手画的弯。偏得不超过几米，图标还是落在路上。
sway = [noise(75, 2) * 6, noise(75, 2) * 6]


def trace(points):
    """沿着一串点每几米取一个，再推歪一点。points 是世界里的位置。"""
    result = []
    for a, b in zip(points, points[1:]):
        a, b = np.array(a, float), np.array(b, float)
        count = max(1, int(np.hypot(*(b - a)) // 4))
        for i in range(count + 1):
            at = a + (b - a) * i / count
            x, y = (int(np.clip(v, 0, most - 1)) for v, most in zip(at - CORNER, (WIDE, DEEP)))
            result.append(spot(at[0] + sway[0][y, x], at[1] + sway[1][y, x]))
    return result


def stroke(canvas, points, ink, width):
    canvas.line(points, fill=ink, width=width, joint="curve")
    for x, y in (points[0], points[-1]):
        r = width / 2 - 0.5
        canvas.ellipse((x - r, y - r, x + r, y + r), fill=ink)


WAYS = ((0, -1), (1, 0), (0, 1), (-1, 0))
roads = []
for cell in info["cells"]:
    arms = cell["arms"]
    middle = CORNER + (np.array(cell["at"]) + 0.5) * CELL
    ends = [WAYS[i] for i in range(4) if arms[i]]
    if len(ends) == 2 and ends[0][0] * ends[1][0] + ends[0][1] * ends[1][1] == 0:
        turn = np.array(ends[0]) + np.array(ends[1])
        bend = info["bend"]
        line = [middle + (0, turn[1] * CELL[1] / 2)]
        line += [middle + turn * bend - np.array([math.cos(a) * turn[0], math.sin(a) * turn[1]]) * bend for a in np.linspace(0, math.pi / 2, 12)]
        line += [middle + (turn[0] * CELL[0] / 2, 0)]
        roads.append((cell["paved"], trace(line)))
    else:
        roads += [(cell["paved"], trace([middle, middle + np.array(way) * CELL / 2])) for way in ends]
for paved, line in roads:
    stroke(pen, line, (30, 22, 8, 150), 25 if paved else 17)
for paved, line in roads:
    stroke(pen, line, (214, 192, 126, 255) if paved else (176, 146, 88, 255), 14 if paved else 8)
    stroke(chalk, line, 255 if paved else 190, 11 if paved else 7)

done = np.asarray(picture.resize((SHARP, round(SHARP * DEEP / WIDE)), Image.LANCZOS), np.float32)
done = done * (1 + rng.normal(size=done.shape[:2]).astype(np.float32)[..., None] * 0.012)
Image.fromarray(np.clip(done, 0, 255).astype(np.uint8)).save(os.path.join(out, "map.webp"), quality=84, method=6)
lines.resize((SHARP, round(SHARP * DEEP / WIDE)), Image.LANCZOS).convert("RGB").save(os.path.join(out, "map_lines.webp"), quality=70, method=6)
print("画好了：", ", ".join("%s %d KB" % (name, os.path.getsize(os.path.join(out, name)) // 1024) for name in ("map.webp", "map_lines.webp")))
