"""低多边形地面的色板：16×4 像素，一行一种地貌。改颜色只改这里，再跑一遍：python3 tools/art/palette.py"""
from pathlib import Path

from PIL import Image

# 列：0-3 岩层（暗到亮，乱着用），4-7 土（暗到亮），8 路肩沙，9 踩白的小路，10-11 柏油，12 黄线，13 白线，14 锈土，15 枯草
ROWS = [
    # 枯黄荒漠：锈红岩层配橙沙
    "8a4334 b0603c c98350 dfa873 ae6a42 bf7d4c cc8e5a d89f6a d9ae78 e8c796 6b5560 78626a e0a03c d9c9b2 9c5a38 bd9550",
    # 锈蚀工业城：灰紫底，砖红点缀
    "5c5058 75636a 8c7470 a58a78 6f6358 7f7262 8d8069 9b8d72 a89878 bfae8a 4d4a55 5a5661 cf9a3a c9c3b6 8a4a30 7d7a4a",
    # 极寒雪原：蓝灰岩配冷白雪
    "4f5d74 65758c 7f90a3 9aaab8 aebccb bccad6 ccd8e0 dde6ea b7c2ca e6ecec 4a5364 576072 c9a45a dfe6e8 6d6a72 93a29a",
    # 枯草坡：橄榄和麦色
    "6b5a4a 836d55 9a8263 b59b74 86794a 978850 a8965a b9a566 b39a68 d0b785 57525a 645e64 d6a03a d6cdb6 8a5a34 c4a24e",
]

out = Path(__file__).parents[2] / "assets/paint/palette.png"
image = Image.new("RGB", (16, len(ROWS)))
for y, row in enumerate(ROWS):
    for x, tone in enumerate(row.split()):
        image.putpixel((x, y), tuple(bytes.fromhex(tone)))
image.save(out)
print(out)
