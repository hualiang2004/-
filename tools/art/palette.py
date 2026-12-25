"""地面的色板：16 像素宽，一行一种地貌。改颜色只改这里，再跑一遍：python3 tools/art/palette.py
哪种地形用哪一行写在 scripts/world/lands.gd 的 row 里。"""
from pathlib import Path

from PIL import Image

# 列：0-3 岩层（暗到亮，乱着用），4-7 土（暗到亮），8 路肩沙，9 踩白的小路，10-11 柏油，12 黄线，13 白线，14 锈土，15 枯草
ROWS = [
    # 0 枯黄荒漠：锈红岩层配橙沙
    "8a4334 b0603c c98350 dfa873 ae6a42 bf7d4c cc8e5a d89f6a d9ae78 e8c796 6b5560 78626a e0a03c d9c9b2 9c5a38 bd9550",
    # 1 锈蚀工业城：灰紫底，砖红点缀
    "5c5058 75636a 8c7470 a58a78 6f6358 7f7262 8d8069 9b8d72 a89878 bfae8a 4d4a55 5a5661 cf9a3a c9c3b6 8a4a30 7d7a4a",
    # 2 极寒雪原：蓝灰岩配冷白雪
    "4f5d74 65758c 7f90a3 9aaab8 aebccb bccad6 ccd8e0 dde6ea b7c2ca e6ecec 4a5364 576072 c9a45a dfe6e8 6d6a72 93a29a",
    # 3 枯草坡：橄榄和麦色
    "6b5a4a 836d55 9a8263 b59b74 7b7d3e 919046 aba04e c2ae5a bb9d62 d8bc84 57525a 645e64 e0a03c d6cdb6 8a5a34 d0a746",
    # 4 松林：深苔绿，石头偏青
    "4a5256 5f6a68 78837a 94998a 4f6444 5c7248 6b814d 7c9054 94875c b8a878 4c4e58 595a64 d6a03a d2cdba 7a5a3c 93924e",
    # 5 桦树林：落了一地金叶子
    "6a5a50 84705c 9c876c b8a282 9a7038 ac8040 bf9148 d0a354 a98a58 cfb482 57505a 645c64 d6a03a d6cdb6 8f5a2e d9ac4c",
    # 6 焦林：灰紫的灰烬
    "3f3a44 524a54 675d64 7d7174 57505a 635b62 70676a 7e7473 7c7068 9a8c80 44414c 514d58 c08a3a bdb6ac 6e4334 8a7658",
    # 7 湖边和江滩：润一点的草绿
    "6a6458 827a68 9b917a b7ab90 6f7f45 7f8f4c 90a055 a2af60 b8a474 d6c495 55535a 626064 d6a03a d6cdb6 8a6a40 b7ad58",
    # 8 干草荒原：暖褐的沙土，成片锈黄的干草
    "6e5c50 84705f 9a846f ae9880 5a4432 694c36 7a5a3e 94704a a37b5c bd9674 5a5652 68635c d6a03a d6cdb6 8c5c40 8f6a44",
]

out = Path(__file__).parents[2] / "assets/paint/palette.png"
image = Image.new("RGB", (16, len(ROWS)))
for y, row in enumerate(ROWS):
    for x, tone in enumerate(row.split()):
        image.putpixel((x, y), tuple(bytes.fromhex(tone)))
image.save(out)
print(out)
