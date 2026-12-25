"""把一张张图标拼成 assets/icons.png，新的用刚画的，没重画的从原来的大图里抄。
python3 icon_sheet.py 部分.json 小图目录
"""
import json
import os
import sys

from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
SHEET, ORDER = os.path.join(ROOT, "assets/icons.png"), os.path.join(ROOT, "tools/icon_order.txt")
SIZE, COLUMNS = 192, 20  # 和 scripts/art/icons.gd 一致
EDGE = 5  # 四周留空，缩小以后不会串到隔壁


def spot(i):
    return i % COLUMNS * SIZE, i // COLUMNS * SIZE


order = json.load(open(sys.argv[1]))["order"]
before = open(ORDER).read().split("\n")
old = Image.open(SHEET).convert("RGBA")
sheet = Image.new("RGBA", (COLUMNS * SIZE, -(-len(order) // COLUMNS) * SIZE))
lost = []
for i, key in enumerate(order):
    path = os.path.join(sys.argv[2], key.replace(":", "_") + ".png")
    if os.path.exists(path):
        inner = SIZE - EDGE * 2
        cell = Image.open(path).convert("RGBA").resize((inner, inner), Image.LANCZOS)
        solid = cell.getchannel("A")
        cell = cell.convert("RGB").filter(ImageFilter.UnsharpMask(1.0, 60, 0))
        cell.putalpha(solid)
        x, y = spot(i)
        sheet.paste(cell, (x + EDGE, y + EDGE))
    elif key in before and old.width == COLUMNS * SIZE:
        x, y = spot(before.index(key))
        sheet.paste(old.crop((x, y, x + SIZE, y + SIZE)), spot(i))
    else:
        lost.append(key)
if lost:
    sys.exit("还没画：" + " ".join(lost))
sheet.save(SHEET, optimize=True)
open(ORDER, "w").write("\n".join(order) + "\n")
print("图标 %d 个" % len(order))
