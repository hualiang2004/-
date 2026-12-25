"""画 assets/paint/leaves.png 里的三种叶簇：左上灌木枝，右上松枝，左下阔叶。右下角的草叶和蕨是现成的，不动。
python3 tools/art/leaves.py
深浅存成灰，颜色由模型的顶点给。"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

BIG = 2048  # 先画大再缩小，边才顺
out = Path(__file__).parents[2] / "assets/paint/leaves.png"
sheet = Image.open(out).convert("RGBA")
rng = random.Random(5)


def leaf(pen, x, y, turn, long, wide, tone):
    """一片叶子：两头尖，半边亮半边暗。"""
    c, s = math.cos(turn), math.sin(turn)
    for side, shift in ((1, 14), (-1, -14)):
        edge = [(0, 0)] + [(long * t, side * wide * math.sin(math.pi * t ** 0.8)) for t in (0.15, 0.35, 0.55, 0.75, 0.9)] + [(long, 0)]
        gray = max(0, min(255, tone + shift))
        pen.polygon([(x + a * c - b * s, y + a * s + b * c) for a, b in edge], fill=(gray, gray, gray, 255))


def stick(pen, a, b, wide, tone):
    pen.line([a, b], fill=(tone, tone, tone, 255), width=wide)


def sprigs(pen):
    """灌木：从下面散开的细枝，枝上密密的小叶，外面的亮。"""
    foot = (BIG * 0.5, BIG * 0.97)
    ends = []
    for i in range(26):
        way = math.radians(-90 + (i - 12.5) * 5.6 + rng.uniform(-3, 3))
        far = BIG * rng.uniform(0.60, 0.86) * (1.0 - abs(i - 12.5) / 34)
        ends.append((way, far))
    rng.shuffle(ends)
    for way, far in ends:
        stick(pen, foot, (foot[0] + math.cos(way) * far * 0.9, foot[1] + math.sin(way) * far * 0.9), 9, 70)
        for k in range(34):
            t = 0.22 + 0.78 * k / 33
            x, y = foot[0] + math.cos(way) * far * t, foot[1] + math.sin(way) * far * t
            for side in (-1, 1):
                leaf(pen, x, y, way + side * rng.uniform(0.35, 1.0), rng.uniform(75, 125), rng.uniform(11, 18), int(70 + 130 * t + rng.uniform(-28, 28)))


def fir(pen):
    """松枝：中间一根，两边斜着的小枝，枝上一根根针。"""
    foot, top = BIG * 0.97, BIG * 0.05
    for k in range(20):
        t = k / 19
        y = foot + (top - foot) * (0.10 + 0.86 * t)
        reach = BIG * 0.46 * (1 - t) ** 0.75 * (0.55 + 0.45 * min(1, t * 5)) + 60
        for side in (-1, 1):
            way = math.radians(-90 + side * (62 - 22 * t))
            for j in range(26):
                q = j / 25
                x, z = BIG * 0.5 + math.cos(way) * reach * q, y + math.sin(way) * reach * q + 90 * q * q
                for flip in (-1, 1):
                    leaf(pen, x, z, way + flip * rng.uniform(0.35, 0.65), rng.uniform(80, 120), 8, int(75 + 110 * q + rng.uniform(-25, 25)))
    stick(pen, (BIG * 0.5, foot), (BIG * 0.5, top + 90), 20, 60)


def broad(pen):
    """阔叶：一团叶子，里面的先画、暗，外面的后画、亮。"""
    for k in range(420):
        t = k / 419
        turn = rng.uniform(0, math.tau)
        far = BIG * 0.40 * math.sqrt(rng.random()) * (0.75 + 0.25 * math.sin(turn * 5))
        leaf(pen, BIG * 0.5 + math.cos(turn) * far, BIG * 0.5 + math.sin(turn) * far, turn + rng.uniform(-0.9, 0.9), rng.uniform(150, 220), rng.uniform(36, 52), int(70 + 130 * t + rng.uniform(-20, 20)))


for paint, place in ((sprigs, (0, 0)), (fir, (512, 0)), (broad, (0, 512))):
    big = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    paint(ImageDraw.Draw(big))
    small = big.resize((512, 512), Image.LANCZOS)
    # 透明的地方也填上叶子的灰，缩小看时边上才不会发黑。
    shape = small.getchannel("A")
    solid = Image.composite(small.convert("RGB"), Image.new("RGB", small.size, (120, 120, 120)), shape.point(lambda a: 255 if a > 40 else 0))
    solid.putalpha(shape)
    sheet.paste(solid, place)
sheet.save(out)
