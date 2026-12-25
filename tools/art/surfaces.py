"""把 Poly Haven 的照片材质（CC0）抹成手绘质感，拼成一张 assets/paint/surfaces.webp，给地面、树皮、木板、岩石共用。
python3 tools/art/surfaces.py <放原图的文件夹>
原图取 2K 的 <名字>_diff_2k、_nor_gl_2k、_ao_2k，去掉末尾的 _2k 放进同一个文件夹；polyhaven.com 上不去时，GitHub 的 zuujis-cc0/polyhaven-textures-* 有一份。
每格的红绿是法线，蓝是深浅，平均刚好一半；颜色由色板和顶点给，所以一套材质各种地貌都能用。"""
import sys
from pathlib import Path

import cv2
import numpy as np

# [原图, 抹掉多少细碎, 深浅对比, 法线多强]，次序就是贴图数组的层号，着色器里按号取
LAYERS = [
    ("dirt_floor", 9, 0.75, 1.0),        # 0 沙土
    ("withered_grass", 5, 0.90, 0.9),    # 1 枯草地
    ("asphalt_02", 7, 0.70, 0.7),        # 2 柏油
    ("rock_face_03", 9, 0.95, 1.2),      # 3 岩石
    ("palm_tree_bark", 7, 1.00, 1.3),    # 4 丝兰树皮
    ("raw_plank_wall", 7, 0.80, 1.0),    # 5 木板
    ("white_plaster_02", 9, 0.90, 0.8),  # 6 灰泥、水泥
    ("rusty_metal_02", 7, 0.70, 0.7),    # 7 掉漆的铁皮
]
SIZE = 1024
PAD = 64


def smooth(image, size):
    """只留大块的形状和硬边，磨掉照片里的颗粒。四周先接上一圈，抹完还能无缝拼接。"""
    wide = cv2.copyMakeBorder(image, PAD, PAD, PAD, PAD, cv2.BORDER_WRAP)
    wide = cv2.medianBlur(wide, 5)
    wide = cv2.bilateralFilter(wide, size, 40, size)
    return cv2.bilateralFilter(wide, size, 30, size)[PAD:-PAD, PAD:-PAD]


def cell(folder, name, size, contrast, bump):
    read = lambda kind: cv2.resize(cv2.imread(str(folder / f"{name}_{kind}.jpg")), (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    tone = smooth(cv2.cvtColor(read("diff"), cv2.COLOR_BGR2GRAY), size).astype(np.float32)
    tone *= 0.55 + 0.45 * smooth(cv2.cvtColor(read("ao"), cv2.COLOR_BGR2GRAY), size) / 255.0
    if name == "palm_tree_bark":  # 左半边有个大疤，铺开了很显眼，用干净的右半边对折
        tone = np.concatenate([tone[:, ::-1][:, :SIZE // 2], tone[:, SIZE // 2:]], axis=1)
    # 去掉一大片一大片的明暗，铺开了才看不出重复。
    wide = cv2.copyMakeBorder(tone, 256, 256, 256, 256, cv2.BORDER_WRAP)
    broad = cv2.GaussianBlur(cv2.resize(wide, None, fx=0.25, fy=0.25), (0, 0), 40)
    broad = cv2.resize(broad, (SIZE + 512, SIZE + 512))[256:-256, 256:-256]
    tone = (tone / np.maximum(broad, 1.0) - 1.0) * contrast
    value = np.clip(0.5 + 0.5 * tone, 0.0, 1.0)
    value += 0.5 - value.mean()
    normal = smooth(read("nor_gl"), size).astype(np.float32) / 127.5 - 1.0
    if name == "palm_tree_bark":
        left = normal[:, ::-1][:, :SIZE // 2] * (1, 1, -1)
        normal = np.concatenate([left, normal[:, SIZE // 2:]], axis=1)
    across, up = [np.clip(normal[..., i] * bump, -1.0, 1.0) * 0.5 + 0.5 for i in (2, 1)]
    return np.stack([value, up, across], axis=-1)  # OpenCV 是蓝绿红


folder = Path(sys.argv[1])
cells = [cell(folder, *layer) for layer in LAYERS]
sheet = np.concatenate([np.concatenate(cells[i:i + 4], axis=1) for i in (0, 4)], axis=0)
out = Path(__file__).parents[2] / "assets/paint/surfaces.webp"
cv2.imwrite(str(out), (np.clip(sheet, 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])
print(out, out.stat().st_size)
