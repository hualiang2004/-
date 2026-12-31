"""地面的色板：16 像素宽，一行一种地貌。改颜色只改这里，再跑一遍：python3 tools/art/palette.py
哪种地形用哪一行写在 scripts/world/lands.gd 的 row 里。"""
from pathlib import Path

from PIL import Image

# 列：0-3 岩层（暗到亮，乱着用），4-7 土（暗到亮），8 路肩沙，9 踩白的小路，10-11 柏油，12 黄线，13 白线，14 锈土，15 枯草
ROWS = [
    # 0 枯黄荒漠：褪了色的红土配浅沙
    "74463a 99634a b5805e d0a684 7d5840 95704a a88558 bd9c6e bd9068 d6b48c 5e5a57 6b6764 d6a03a d6cdb6 8a5840 a08850",
    # 1 锈蚀城区：灰泥色的地，路边长杂草
    "5e5a52 757064 8f8878 a89f8c 48552e 5a673a 6c7848 868e5a 9c8a70 b6a68a 565554 636160 d2a040 d6d0c0 7e553e 7e7c4c",
    # 2 极寒雪原：灰蓝岩配冷白雪
    "56606c 6c7886 8894a0 a2aeb8 b2bec8 c2ced8 d0dae2 e0e8ec b4bcc2 e2e8ea 505860 5e666c c9a45a dfe6e8 6d6a72 9aa598",
    # 3 草坡：润的绿草，尖上带黄
    "6a5c4a 82705a 9c886a b8a280 3a5430 4a653a 5e7844 7c8c4c a08460 bea27a 595754 666462 d6a03a d6cdb6 80583a 868848",
    # 4 松林：深绿的林下草，褐色土路
    "4c544c 616a5c 7a806c 96967c 2a4430 365638 4a6a42 62804e 846c4e a48a66 555552 62625e d6a03a d2cdba 70503a 78804a",
    # 5 桦树林：黄绿的草上落着金叶子
    "6a5c50 84705c 9c886c b8a282 5a642e 6c7636 848842 a4984e 98805a bca278 575552 646260 d6a03a d6cdb6 80583a b08e3e",
    # 6 焦林：灰褐的灰烬
    "3e3a3a 544e4a 6a625a 807a70 4a4640 5a544c 6a6256 7c7464 6e645a 908474 4a4948 565452 c08a3a bdb6ac 664636 80745a",
    # 7 湖边和江滩：最润的绿
    "62605a 7a7264 948a74 b0a488 34502e 406036 547646 70884e a08c6a c0ac86 575654 646260 d6a03a d6cdb6 7c5c40 7e8648",
    # 8 干草荒原：暖褐的沙土，成片锈黄的干草
    "6e5c50 84705f 9a846f ae9880 5a4838 6a503c 7c6046 957650 a37b5c bd9674 5a5652 68635c d6a03a d6cdb6 886048 8f6e4a",
    # 9 毒雾沼泽：发黑的泥，苔藓绿里带点黄
    "45443a 5a584a 6f6b58 87816a 2e3a26 414d2e 566238 727a44 5a4e3a 7c6c4e 4a4a42 585850 a88f3a b4b298 5e5230 868046",
]

out = Path(__file__).parents[2] / "assets/paint/palette.png"
image = Image.new("RGB", (16, len(ROWS)))
for y, row in enumerate(ROWS):
    for x, tone in enumerate(row.split()):
        image.putpixel((x, y), tuple(bytes.fromhex(tone)))
image.save(out)
print(out)
