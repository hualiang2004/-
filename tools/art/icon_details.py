"""图标专用的模型。游戏里拿来当图标的那几个方块太简单，补给、材料、工具、属性在这里重新做，
WHOLE 是整个换掉，MORE 是在原来的模型上再加东西。大小随意，icon_paint.py 会自动撑满格子。坐标和游戏一样，Y 朝上。
"""
import math

import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

from icon_paint import (BALL, BARK, BOX, BRICK, CLOTH, CONE, GEM, GLASS, GLOW, LEAF, METAL, PAINT, PLAIN, PRINT, ROD, ROUND, RUBBER, SKIN, SLAB,
    SOFT, STONE, WEDGE, WOOD, shape_box, shape_pillow, shape_turned)

RED, ORANGE, YELLOW, BLUE = (0.78, 0.13, 0.09), (0.93, 0.43, 0.10), (0.95, 0.70, 0.14), (0.18, 0.38, 0.72)
WHITE, CREAM, BLACK = (0.88, 0.88, 0.86), (0.86, 0.79, 0.64), (0.10, 0.10, 0.11)
STEEL, DARK, BRASS, COPPER = (0.66, 0.68, 0.71), (0.26, 0.27, 0.30), (0.86, 0.62, 0.24), (0.78, 0.42, 0.24)
TIMBER, DARK_TIMBER, LEATHER = (0.62, 0.42, 0.24), (0.38, 0.25, 0.16), (0.46, 0.27, 0.15)
OLIVE, ROCK, CLOTH_RED, DENIM = (0.36, 0.42, 0.22), (0.50, 0.46, 0.42), (0.70, 0.22, 0.17), (0.28, 0.38, 0.55)


def _spin(turn):
    if isinstance(turn, Matrix):
        return [c for row in turn.to_3x3() for c in row]
    # Godot 的欧拉角先 Z 再 X 再 Y。
    x, y, z = (math.radians(a) for a in turn)
    turned = Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, "Z")
    return [c for row in turned for c in row]


def P(at, size, color, kind, shape=BOX, turn=(0, 0, 0), plain=False):
    return {"at": list(at), "size": list(size), "color": color, "kind": kind, "shape": shape, "turn": _spin(turn), "plain": plain, "fixed": True}


def solid(at, make, color, kind, turn=(0, 0, 0)):
    """任意形状，make 返回 bmesh。"""
    bm = make()
    cloud = [v.co[:] for v in bm.verts]
    bm.free()
    return {"at": list(at), "solid": make, "cloud": cloud, "color": color, "kind": kind, "turn": _spin(turn)}


def turned(at, profile, color, kind, turn=(0, 0, 0), spokes=64):
    """轮廓 [(半径, 高)…] 转一圈。"""
    return solid(at, lambda: shape_turned(profile, (1, 1, 1), spokes), color, kind, turn)


def plate(at, outline, thick, color, kind, turn=(0, 0, 0), bevel=0.015):
    """平面轮廓拉出厚度，轮廓在 XY 平面，逆时针。"""
    def make():
        bm = bmesh.new()
        face = bm.faces.new([bm.verts.new((x, y, -thick / 2)) for x, y in outline])
        grown = bmesh.ops.extrude_face_region(bm, geom=[face])
        bmesh.ops.translate(bm, vec=(0, 0, thick), verts=[g for g in grown["geom"] if isinstance(g, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if bevel:
            rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=2, profile=0.6, affect="EDGES", clamp_overlap=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        return bm
    return solid(at, make, color, kind, turn)


def tube(path, radius, color, kind, taper=None, spokes=14):
    """沿着一串点的管子，taper 是每个点粗细的倍数。"""
    path = [Vector(p) for p in path]
    def make():
        bm = bmesh.new()
        rows = []
        up = Vector((0.13, 0.31, 0.94)).normalized()
        for i, at in enumerate(path):
            ahead = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            side = ahead.cross(up).normalized()
            up = side.cross(ahead).normalized()
            r = radius * (taper[i] if taper else 1.0)
            rows.append([bm.verts.new(at + (side * math.cos(math.tau * j / spokes) + up * math.sin(math.tau * j / spokes)) * r) for j in range(spokes)])
        for a, b in zip(rows, rows[1:]):
            for j in range(spokes):
                k = (j + 1) % spokes
                bm.faces.new((a[j], a[k], b[k], b[j]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    return solid((0, 0, 0), make, color, kind)


def arc(center, radius, start, end, count=16, plane="xy", squash=1.0):
    made = []
    for a in np.linspace(math.radians(start), math.radians(end), count):
        u, v = math.cos(a) * radius, math.sin(a) * radius * squash
        made.append({"xy": (center[0] + u, center[1] + v, center[2]), "xz": (center[0] + u, center[1], center[2] + v), "yz": (center[0], center[1] + u, center[2] + v)}[plane])
    return made


def helix(center, radius, pitch, turns, count=90):
    return [(center[0] + math.cos(math.tau * turns * i / count) * radius, center[1] + pitch * turns * i / count, center[2] + math.sin(math.tau * turns * i / count) * radius) for i in range(count + 1)]


def bolt(at, radius, turn=(90, 0, 0), color=STEEL):
    """六角螺栓头，默认朝 +Z。"""
    spin = Matrix(np.array(_spin(turn)).reshape(3, 3).tolist())
    out = spin @ Vector((0, radius * 0.35, 0))
    return [turned(at, [(0, -radius * 0.1), (radius * 1.35, -radius * 0.1), (radius * 1.35, radius * 0.08), (0, radius * 0.08)], color, METAL, turn, 24),
        turned(Vector(at) + out, [(0, -radius * 0.35), (radius, -radius * 0.35), (radius, radius * 0.25), (radius * 0.8, radius * 0.4), (0, radius * 0.4)], color, METAL, turn, 6)]


def stitches(path, color=CREAM, long=0.05, thick=0.008):
    """一排针脚。"""
    path = [Vector(p) for p in path]
    made = []
    for a, b in zip(path, path[1:]):
        count = max(1, round((b - a).length / (long * 1.7)))
        for i in range(count):
            at = a.lerp(b, (i + 0.25) / count)
            made.append(tube([at, a.lerp(b, (i + 0.5) / count) + Vector((0, 0, thick * 0.4)), a.lerp(b, (i + 0.8) / count)], thick, color, CLOTH, spokes=6))
    return made


def wrap(center, radius, width, turns, color=CLOTH_RED, kind=CLOTH, tilt=(0, 0, 0)):
    """缠在杆子上的布条或绳子，沿 Y 轴。"""
    spin = Matrix(np.array(_spin(tilt)).reshape(3, 3).tolist())
    path = [Vector(center) + spin @ (Vector(p)) for p in helix((0, -width / 2, 0), radius, width / turns, turns, int(turns * 18))]
    return [tube(path, width / turns * 0.56, color, kind, spokes=8)]


def circle(radius, count=48, at=(0, 0), start=0.0):
    return [(at[0] + math.cos(math.tau * i / count + start) * radius, at[1] + math.sin(math.tau * i / count + start) * radius) for i in range(count)]


def cross(arm, wide):
    a, w = arm, wide
    return [(-w, -a), (w, -a), (w, -w), (a, -w), (a, w), (w, w), (w, a), (-w, a), (-w, w), (-a, w), (-a, -w), (-w, -w)]


# ---------- 补给 ----------

def food():
    ribs = [(0, 0), (0.29, 0), (0.31, 0.015), (0.31, 0.04), (0.30, 0.05)]
    for i in range(3):
        ribs += [(0.30, 0.06 + i * 0.03), (0.292, 0.07 + i * 0.03), (0.30, 0.08 + i * 0.03)]
    ribs += [(0.30, 0.66)]
    ribs += [(0.292, 0.68), (0.30, 0.70), (0.30, 0.73), (0.315, 0.74), (0.315, 0.775), (0.30, 0.78), (0.285, 0.75), (0.20, 0.75), (0.19, 0.757), (0.18, 0.75), (0, 0.75)]
    band = 0.302
    made = [turned((0, 0, 0), ribs, STEEL, METAL, spokes=96),
        turned((0, 0, 0), [(0.29, 0.155), (band, 0.155), (band, 0.645), (0.29, 0.645)], (0.90, 0.36, 0.08), PRINT, spokes=96),
        turned((0, 0, 0), [(0.29, 0.155), (band + 0.002, 0.155), (band + 0.002, 0.20), (0.29, 0.20)], (0.96, 0.84, 0.55), PRINT, spokes=96),
        turned((0, 0, 0), [(0.29, 0.60), (band + 0.002, 0.60), (band + 0.002, 0.645), (0.29, 0.645)], (0.96, 0.84, 0.55), PRINT, spokes=96),
        # 拉环
        tube(arc((0.07, 0.772, 0), 0.075, 0, 360, 24, "xz", 0.8), 0.012, STEEL, METAL), P((-0.03, 0.77, 0), (0.12, 0.014, 0.05), STEEL, METAL, plain=True),
        P((-0.075, 0.775, 0), (0.035, 0.02, 0.035), STEEL, METAL, ROD, plain=True)]
    # 标签朝着镜头：一碗豆子。
    face = math.degrees(0.62)
    spin = Matrix.Rotation(math.radians(face), 3, "Y")
    def on(x, y, out=0.0):
        a = x / band
        return spin @ Vector((math.sin(a) * (band + out), y, math.cos(a) * (band + out)))
    def label(outline, color, out):
        def make():
            bm = bmesh.new()
            bm.faces.new([bm.verts.new((x, y, 0)) for x, y in outline])
            bmesh.ops.triangulate(bm, faces=list(bm.faces))
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=5, use_grid_fill=True)
            for v in bm.verts:
                v.co = on(v.co.x, v.co.y, out)
            return bm
        return solid((0, 0, 0), make, color, PRINT)
    made.append(label(circle(0.155, 40, (0, 0.40)), (0.97, 0.90, 0.70), 0.004))
    made.append(label([(math.cos(a) * 0.115, 0.40 + math.sin(a) * 0.10) for a in np.linspace(math.pi, math.tau, 20)], (0.62, 0.10, 0.07), 0.008))
    for i, (x, y) in enumerate(((-0.075, 0.415), (-0.025, 0.43), (0.03, 0.43), (0.08, 0.415), (0.0, 0.465), (-0.05, 0.46), (0.05, 0.46))):
        at = on(x, y, 0.006)
        made.append(P(at, (0.060, 0.045, 0.02), (0.55, 0.22, 0.08) if i % 2 else (0.70, 0.32, 0.12), PLAIN, BALL, Matrix.Rotation(math.radians(face) + x / band, 3, "Y")))
    return made


def medkit():
    made = [P((0, 0.35, 0), (1.0, 0.70, 0.40), WHITE, PAINT, ROUND), P((0, 0.40, 0), (1.012, 0.022, 0.412), DARK, RUBBER, ROUND),
        plate((0, 0.33, 0.205), circle(0.235, 48), 0.02, (0.93, 0.93, 0.90), PAINT), plate((0, 0.33, 0.222), cross(0.18, 0.062), 0.03, RED, PAINT, bevel=0.008),
        tube([(-0.20, 0.68, 0), (-0.20, 0.80, 0), (-0.16, 0.84, 0), (0.16, 0.84, 0), (0.20, 0.80, 0), (0.20, 0.68, 0)], 0.028, DARK, METAL),
        tube([(-0.13, 0.84, 0), (0.13, 0.84, 0)], 0.044, LEATHER, CLOTH), P((-0.20, 0.70, 0), (0.09, 0.025, 0.10), STEEL, METAL, plain=True), P((0.20, 0.70, 0), (0.09, 0.025, 0.10), STEEL, METAL, plain=True)]
    for x in (-0.33, 0.33):
        made += [P((x, 0.46, 0.205), (0.10, 0.13, 0.025), STEEL, METAL, plain=True), P((x, 0.36, 0.208), (0.075, 0.07, 0.03), BRASS, METAL, plain=True),
            tube(arc((x, 0.40, 0.226), 0.028, 200, 340, 8), 0.007, STEEL, METAL)]
    for x in (-0.47, 0.47):
        for y in (0.04, 0.66):
            made.append(P((x, y, 0.17), (0.09, 0.10, 0.09), STEEL, METAL, ROUND))
    # 露出来的一截绷带
    made += [turned((0.64, 0.10, 0.30), [(0.03, -0.09), (0.10, -0.09), (0.105, -0.08), (0.105, 0.08), (0.10, 0.09), (0.03, 0.09), (0.03, -0.09)], CREAM, CLOTH, (0, 0, 0)),
        turned((0.64, 0.10, 0.30), [(0.075, 0.0915), (0.08, 0.094), (0.085, 0.0915)], (0.55, 0.48, 0.38), CLOTH), turned((0.64, 0.10, 0.30), [(0.045, 0.0915), (0.05, 0.094), (0.055, 0.0915)], (0.55, 0.48, 0.38), CLOTH)]
    return made


def serum():
    green = (0.25, 0.95, 0.42)
    made = [turned((0, 0, 0), [(0, 0.10), (0.135, 0.10), (0.135, 0.52), (0, 0.52)], green, GLOW),
        turned((0, 0, 0), [(0.175, 0.07), (0.175, 0.80), (0.16, 0.80), (0.16, 0.07)], (0.55, 0.85, 0.75), GLASS)]
    made[1:] = []
    for y0, y1, r in ((-0.02, 0.09, 0.20), (0.76, 0.88, 0.19)):
        made.append(turned((0, 0, 0), [(0, y0), (r - 0.02, y0), (r, y0 + 0.015), (r, y1 - 0.015), (r - 0.02, y1), (0, y1)], STEEL, METAL))
        made.append(turned((0, 0, 0), [(r - 0.01, (y0 + y1) / 2 - 0.02), (r + 0.012, (y0 + y1) / 2 - 0.012), (r + 0.012, (y0 + y1) / 2 + 0.012), (r - 0.01, (y0 + y1) / 2 + 0.02)], RED, PAINT))
    # 四根护杆
    for i in range(4):
        a = math.tau * i / 4 + 0.25
        made.append(tube([(math.cos(a) * 0.17, 0.05, math.sin(a) * 0.17), (math.cos(a) * 0.17, 0.80, math.sin(a) * 0.17)], 0.016, STEEL, METAL))
    made += [turned((0, 0, 0), [(0, 0.52), (0.135, 0.52), (0.135, 0.545), (0, 0.545)], DARK, RUBBER), turned((0, 0, 0), [(0, 0.545), (0.03, 0.545), (0.03, 1.10), (0, 1.10)], STEEL, METAL),
        turned((0, 0, 0), [(0, 1.08), (0.10, 1.08), (0.11, 1.09), (0.11, 1.12), (0.10, 1.13), (0, 1.13)], STEEL, METAL),
        turned((0, 0, 0), [(0, -0.02), (0.05, -0.02), (0.045, -0.10), (0.016, -0.13), (0.010, -0.42), (0, -0.44)], STEEL, METAL)]
    for i in range(5):
        made.append(turned((0, 0.15 + i * 0.085, 0), [(0.134, 0), (0.139, 0), (0.139, 0.012), (0.134, 0.012)], (0.05, 0.20, 0.10), PRINT))
    for i, (x, y, z, r) in enumerate(((0.10, 0.30, 0.10, 0.03), (0.04, 0.42, 0.13, 0.022), (-0.06, 0.22, 0.125, 0.026), (0.11, 0.46, 0.07, 0.018))):
        made.append(P((x, y, z), (r * 2,) * 3, (0.80, 1.0, 0.85), GLOW, BALL))
    return [_lean(p, (0, 0, -38)) for p in made]


def _lean(part, turn):
    """整个图标一起转。"""
    spin = Matrix(np.array(_spin(turn)).reshape(3, 3).tolist())
    part = dict(part)
    part["at"] = list(spin @ Vector(part["at"]))
    now = Matrix((part["turn"][0:3], part["turn"][3:6], part["turn"][6:9]))
    part["turn"] = [c for row in spin @ now for c in row]
    return part


def moved(parts, at=(0, 0, 0), turn=(0, 0, 0)):
    made = []
    for part in parts:
        part = _lean(part, turn)
        part["at"] = [a + b for a, b in zip(part["at"], at)]
        made.append(part)
    return made


def fuel():
    can = [(-0.36, 0.05), (-0.31, 0), (0.31, 0), (0.36, 0.05), (0.36, 0.72), (0.24, 0.90), (-0.31, 0.90), (-0.36, 0.85)]
    made = [plate((0, 0, 0), can, 0.36, RED, PAINT, bevel=0.035)]
    for z in (-1, 1):
        # 压出来的 X 和边框
        made += [tube([(-0.22, 0.14, 0.18 * z), (0.22, 0.66, 0.18 * z)], 0.026, RED, PAINT), tube([(0.22, 0.14, 0.18 * z), (-0.22, 0.66, 0.18 * z)], 0.026, RED, PAINT),
            tube([(-0.28, 0.08, 0.18 * z), (0.28, 0.08, 0.18 * z), (0.28, 0.72, 0.18 * z), (-0.28, 0.72, 0.18 * z), (-0.28, 0.08, 0.18 * z), (0.0, 0.08, 0.18 * z)], 0.014, RED, PAINT)]
    for z in (-0.10, 0, 0.10):
        made.append(tube([(-0.27, 0.88, z), (-0.27, 0.97, z), (-0.22, 1.01, z), (0.0, 1.01, z), (0.05, 0.97, z), (0.05, 0.88, z)], 0.024, RED, PAINT))
    made += moved([turned((0, 0, 0), [(0, 0), (0.075, 0), (0.075, 0.06), (0.095, 0.06), (0.10, 0.07), (0.10, 0.13), (0.09, 0.145), (0, 0.145)], BRASS, METAL),
        tube([(0.09, 0.10, 0), (0.15, 0.09, 0), (0.17, 0.03, 0), (0.14, -0.04, 0)], 0.013, STEEL, METAL)], (0.28, 0.80, 0), (0, 0, -34))
    for i in range(12):
        a = math.tau * i / 12
        made += moved([P((math.cos(a) * 0.10, 0.10, math.sin(a) * 0.10), (0.016, 0.06, 0.016), BRASS, METAL, plain=True)], (0.28, 0.80, 0), (0, 0, -34))
    flame = [(0, -0.12), (0.07, -0.10), (0.10, -0.03), (0.07, 0.05), (0.03, 0.02), (0.02, 0.14), (-0.05, 0.05), (-0.09, -0.01), (-0.07, -0.09)]
    made += [plate((0, 0.40, 0.20), [(0, -0.20), (0.20, 0), (0, 0.20), (-0.20, 0)], 0.02, YELLOW, PRINT, bevel=0.004), plate((0, 0.40, 0.212), flame, 0.012, BLACK, PRINT, bevel=0)]
    return made


def cartridge(at, turn=(0, 0, 0), long=0.50, r=0.055):
    return moved([turned((0, 0, 0), [(0, 0), (r * 0.9, 0), (r, 0.01), (r, 0.03), (r * 0.82, 0.04), (r * 0.82, 0.055), (r, 0.065), (r * 0.95, long * 0.62), (r * 0.70, long * 0.70), (0, long * 0.70)], BRASS, METAL, spokes=28),
        turned((0, 0, 0), [(0, long * 0.68), (r * 0.66, long * 0.68), (r * 0.64, long * 0.80), (r * 0.40, long * 0.94), (r * 0.12, long), (0, long)], COPPER, METAL, spokes=28)], at, turn)


def ammo():
    green = (0.33, 0.40, 0.20)
    made = [P((0, 0.24, 0), (0.92, 0.48, 0.44), green, PAINT, plain=True), P((0, 0.06, 0), (0.945, 0.035, 0.465), green, PAINT, plain=True),
        P((0, 0.44, 0), (0.96, 0.05, 0.48), green, PAINT, plain=True), P((0, 0.47, 0), (0.84, 0.01, 0.36), BLACK, RUBBER, plain=True),
        P((0, 0.25, 0.225), (0.56, 0.24, 0.012), YELLOW, PRINT, plain=True), P((0, 0.25, 0.229), (0.50, 0.19, 0.012), (0.20, 0.24, 0.12), PRINT, plain=True)]
    for i in range(3):
        made += [plate((-0.15 + i * 0.15, 0.25, 0.236), [(-0.028, -0.07), (0.028, -0.07), (0.028, 0.03), (0.0, 0.075), (-0.028, 0.03)], 0.01, YELLOW, PRINT, bevel=0)]
    # 掀开的盖子和提手
    made += moved([P((0, 0, 0.23), (0.96, 0.05, 0.48), green, PAINT, plain=True), P((0, -0.03, 0.23), (0.84, 0.02, 0.36), DARK, RUBBER, plain=True)], (0, 0.47, -0.25), (-112, 0, 0))
    made += [P((-0.475, 0.30, 0), (0.03, 0.16, 0.10), STEEL, METAL, plain=True), tube([(0.47, 0.30, -0.12), (0.53, 0.30, -0.12), (0.55, 0.22, -0.10), (0.55, 0.22, 0.10), (0.53, 0.30, 0.12), (0.47, 0.30, 0.12)], 0.018, STEEL, METAL)]
    for i in range(6):
        for j in range(3):
            made += cartridge((-0.34 + i * 0.136, 0.22 + (0.03 if (i + j) % 3 == 0 else 0), -0.12 + j * 0.12), (0, 0, 0), 0.48)
    made += cartridge((0.10, 0.055, 0.36), (0, 0, 84)) + cartridge((0.52, 0.055, 0.30), (0, 35, 88))
    return made


def bag(khaki=(0.80, 0.42, 0.16), dark=(0.50, 0.24, 0.10), roll_color=(0.45, 0.52, 0.36)):
    made = [P((0, 0.40, 0), (0.80, 0.80, 0.42), khaki, CLOTH, ROUND), P((0, 0.66, 0.045), (0.84, 0.36, 0.42), dark, CLOTH, ROUND), P((0, 0.26, 0.24), (0.52, 0.32, 0.14), khaki, CLOTH, ROUND),
        P((0, 0.38, 0.26), (0.55, 0.12, 0.14), dark, CLOTH, ROUND), P((-0.43, 0.26, 0.04), (0.14, 0.34, 0.26), khaki, CLOTH, ROUND), P((0.43, 0.26, 0.04), (0.14, 0.34, 0.26), khaki, CLOTH, ROUND)]
    made += stitches([(-0.38, 0.51, 0.266), (0.38, 0.51, 0.266)]) + stitches([(-0.22, 0.13, 0.315), (0.22, 0.13, 0.315)]) + stitches([(-0.22, 0.345, 0.335), (0.22, 0.345, 0.335)])
    for x in (-0.24, 0.24):
        made += [P((x, 0.46, 0.27), (0.085, 0.40, 0.022), LEATHER, CLOTH, ROUND), tube([(x - 0.06, 0.44, 0.295), (x + 0.06, 0.44, 0.295), (x + 0.06, 0.53, 0.295), (x - 0.06, 0.53, 0.295), (x - 0.06, 0.44, 0.295)], 0.012, BRASS, METAL),
            tube([(x, 0.44, 0.30), (x, 0.52, 0.306)], 0.009, BRASS, METAL)]
        for y in (0.30, 0.34, 0.38):
            made.append(P((x, y, 0.345 if y < 0.33 else 0.335), (0.016, 0.016, 0.008), BLACK, RUBBER, BALL))
    # 上面捆着的铺盖卷
    roll = [(0, -0.46), (0.03, -0.46), (0.04, -0.47), (0.06, -0.46), (0.07, -0.47), (0.09, -0.46), (0.10, -0.47), (0.125, -0.455), (0.13, -0.44), (0.13, 0.44), (0.125, 0.455), (0.10, 0.47), (0.09, 0.46), (0.07, 0.47), (0.06, 0.46), (0.04, 0.47), (0.03, 0.46), (0, 0.46)]
    made.append(turned((0, 0.93, 0), roll, roll_color, CLOTH, (0, 0, 90)))
    for x in (-0.24, 0.24):
        made += [turned((x, 0.93, 0), [(0.125, -0.03), (0.142, -0.03), (0.142, 0.03), (0.125, 0.03)], LEATHER, CLOTH, (0, 0, 90)), P((x, 0.93, 0.145), (0.07, 0.07, 0.02), BRASS, METAL, plain=True)]
    # 侧袋里插着水壶和地图
    made += [turned((0.45, 0.38, 0.04), [(0, 0), (0.06, 0), (0.06, 0.16), (0.035, 0.20), (0.035, 0.24), (0, 0.24)], BLUE, PAINT), turned((-0.45, 0.32, 0.04), [(0.012, 0), (0.045, 0), (0.045, 0.30), (0.012, 0.30), (0.012, 0)], CREAM, PRINT, (0, 0, 8))]
    return made


def wrench(color=STEEL):
    jaw = [(math.cos(a) * 0.22, 1.02 + math.sin(a) * 0.22) for a in np.linspace(math.radians(-60), math.radians(48), 12)]
    left = [(math.cos(a) * 0.22, 1.02 + math.sin(a) * 0.22) for a in np.linspace(math.radians(132), math.radians(240), 12)]
    outline = [(0.075, 0.14)] + [(0.07, 0.72)] + jaw + [(0.09, 1.20), (0.09, 1.02), (0.0, 0.95), (-0.09, 1.02), (-0.09, 1.20)] + left + [(-0.07, 0.72), (-0.075, 0.14)]
    ring = [(0.095, -0.05), (0.17, -0.05), (0.18, -0.035), (0.18, 0.035), (0.17, 0.05), (0.095, 0.05), (0.095, -0.05)]
    return [plate((0, 0, 0), outline, 0.09, color, METAL, bevel=0.014), turned((0, 0, 0), ring, color, METAL, (90, 0, 0)),
        plate((0, 0.44, 0.045), [(-0.035, -0.20), (0.035, -0.20), (0.035, 0.20), (-0.035, 0.20)], 0.012, (0.36, 0.37, 0.40), METAL, bevel=0.004)]


def repair():
    nut = [turned((0, 0, 0), [(0.05, -0.05), (0.11, -0.05), (0.115, -0.04), (0.115, 0.04), (0.11, 0.05), (0.05, 0.05), (0.05, -0.05)], BRASS, METAL, (90, 0, 0), 6)]
    driver = [turned((0, 0, 0), [(0, 0), (0.07, 0), (0.09, 0.03), (0.09, 0.30), (0.05, 0.36), (0.05, 0.40), (0, 0.40)], RED, PAINT, spokes=10), turned((0, 0, 0), [(0, 0.38), (0.028, 0.38), (0.028, 1.02), (0, 1.02)], STEEL, METAL),
        plate((0, 1.06, 0), [(-0.028, -0.06), (0.028, -0.06), (0.045, 0.02), (0.035, 0.09), (-0.035, 0.09), (-0.045, 0.02)], 0.022, STEEL, METAL, bevel=0.004), turned((0, 0, 0), [(0.085, 0.24), (0.096, 0.25), (0.096, 0.28), (0.085, 0.29)], BLACK, RUBBER)]
    return moved(wrench(), (-0.38, -0.45, 0.06), (0, 0, -38)) + moved(driver, (0.42, -0.45, -0.10), (0, 0, 38)) + moved(nut, (0.02, -0.36, 0.10), (0, 0, 12)) + moved(nut, (0.27, 0.42, 0.10), (20, 30, 40))


def hammer():
    head = [P((0, 0, 0), (0.20, 0.22, 0.20), STEEL, METAL, plain=True), turned((0.10, 0, 0), [(0, 0), (0.085, 0), (0.075, 0.06), (0.115, 0.10), (0.125, 0.12), (0.125, 0.20), (0.11, 0.22), (0, 0.225)], STEEL, METAL, (0, 0, -90)),
        turned((-0.10, 0, 0), [(0, 0), (0.085, 0), (0.075, 0.06), (0.115, 0.10), (0.125, 0.12), (0.125, 0.20), (0.11, 0.22), (0, 0.225)], STEEL, METAL, (0, 0, 90)), P((0, 0.115, 0), (0.09, 0.03, 0.07), TIMBER, WOOD, plain=True)]
    handle = [turned((0, 0, 0), [(0, 0), (0.05, 0), (0.065, 0.03), (0.055, 0.20), (0.048, 0.50), (0.045, 0.95), (0, 0.95)], TIMBER, WOOD, spokes=20)]
    grip = wrap((0, 0.20, 0), 0.062, 0.30, 7, LEATHER)
    return moved(handle + grip + moved(head, (0, 0.98, 0)) + wrap((0, 0.82, 0), 0.056, 0.10, 3, CREAM), turn=(0, 0, -40))


def swap():
    def arrow(color, flip):
        outline = [(-0.52, -0.075), (0.14, -0.075), (0.14, -0.20), (0.52, 0.0), (0.14, 0.20), (0.14, 0.075), (-0.52, 0.075)]
        made = [plate((0, 0, 0), outline, 0.10, color, PAINT, bevel=0.022)] + bolt((-0.40, 0, 0.052), 0.030) + bolt((0.22, 0, 0.052), 0.030)
        return moved(made, (0, 0.24 * flip, 0), (0, 0, 0 if flip > 0 else 180))
    return arrow(CREAM, 1) + arrow(ORANGE, -1)


# ---------- 材料 ----------

def log(at, r, long, turn=(90, 0, 0), color=DARK_TIMBER):
    made = [turned((0, 0, 0), [(r * 0.90, -long / 2), (r, -long / 2 + 0.01), (r * 1.02, -long / 6), (r * 0.98, long / 6), (r, long / 2 - 0.01), (r * 0.90, long / 2)], color, BARK, spokes=48)]
    for side in (-1, 1):
        rings = [(0, 0)]
        for i in range(1, 8):
            made.append(turned((0, side * long / 2, 0), [(r * 0.92 * (i - 1) / 7, 0.002 * (i % 2) * side), (r * 0.92 * i / 7, 0.002 * (i % 2) * side)], (0.80, 0.58, 0.34) if i % 2 else (0.62, 0.40, 0.21), WOOD, spokes=48))
    made.append(turned((r * 0.9, long * 0.12, 0), [(0, 0), (0.05, 0), (0.045, 0.09), (0, 0.095)], (0.70, 0.48, 0.28), WOOD, (0, 0, -70), 16))
    return moved(made, at, turn)


def wood():
    rope = []
    for z in (-0.30, 0.30):
        path = [(-0.50, 0.10, z), (-0.52, 0.30, z), (-0.30, 0.68, z), (-0.10, 0.90, z), (0.10, 0.90, z), (0.30, 0.68, z), (0.52, 0.30, z), (0.50, 0.10, z), (0.28, -0.05, z), (-0.28, -0.05, z), (-0.50, 0.10, z)]
        rope += [tube(path, 0.028, (0.78, 0.62, 0.38), CLOTH), tube([(x * 1.01, y + 0.01, zz + 0.045) for x, y, zz in path], 0.028, (0.70, 0.54, 0.32), CLOTH)]
    return log((-0.25, 0.20, 0), 0.24, 1.15) + log((0.25, 0.20, 0.04), 0.23, 1.10, color=(0.44, 0.30, 0.19)) + log((0, 0.62, -0.02), 0.24, 1.18, color=(0.42, 0.27, 0.17)) + rope


def stone():
    return [P((-0.24, 0.20, 0), (0.62, 0.50, 0.56), ROCK, STONE, BALL), P((0.30, 0.16, 0.14), (0.50, 0.40, 0.46), (0.58, 0.54, 0.49), STONE, BALL), P((0.04, 0.50, 0), (0.46, 0.38, 0.44), (0.45, 0.43, 0.41), STONE, BALL),
        P((-0.08, 0.05, 0.42), (0.20, 0.16, 0.18), (0.60, 0.55, 0.50), STONE, BALL), P((0.60, 0.05, -0.10), (0.18, 0.14, 0.18), ROCK, STONE, BALL)]


def steel():
    ingot = [(-0.17, -0.09), (0.17, -0.09), (0.125, 0.09), (-0.125, 0.09)]
    def bar(at, spin):
        return moved([plate((0, 0, 0), ingot, 0.86, (0.70, 0.74, 0.80), METAL, bevel=0.022), P((0, 0.092, 0), (0.15, 0.012, 0.44), (0.52, 0.56, 0.62), METAL, plain=True), P((0, 0.098, 0), (0.055, 0.012, 0.055), (0.75, 0.78, 0.84), METAL, ROD)], at, (0, 90 + spin, 0))
    return bar((0, 0, -0.20), 2) + bar((0, 0, 0.20), -3) + bar((0.02, 0.19, 0), 5)


def scrap():
    made = []
    sheet = [(-0.45, -0.30), (0.40, -0.34), (0.48, -0.05), (0.42, 0.10), (0.46, 0.32), (0.05, 0.28), (-0.10, 0.34), (-0.48, 0.27), (-0.42, 0.02)]
    made += moved([plate((0, 0, 0), sheet, 0.035, (0.62, 0.36, 0.22), METAL)], (-0.05, 0.05, 0.05), (-88, 12, 0))
    waves = [(-0.42 + i * 0.03, 0.035 * math.sin(i * 0.9)) for i in range(29)]
    made += moved([plate((0, 0, 0), waves + [(x, y - 0.022) for x, y in reversed(waves)], 0.62, (0.58, 0.63, 0.66), METAL, bevel=0)], (0.02, 0.22, -0.10), (14, -24, 8))
    made += [tube([(-0.62, 0.10, 0.25), (0.0, 0.17, 0.36), (0.30, 0.22, 0.30), (0.52, 0.42, 0.22)], 0.045, STEEL, METAL), tube([(-0.35, 0.28, 0.20), (0.35, 0.36, 0.10)], 0.06, (0.55, 0.28, 0.15), METAL)]
    # 工字钢
    beam = [(-0.13, -0.13), (0.13, -0.13), (0.13, -0.09), (0.03, -0.09), (0.03, 0.09), (0.13, 0.09), (0.13, 0.13), (-0.13, 0.13), (-0.13, 0.09), (-0.03, 0.09), (-0.03, -0.09), (-0.13, -0.09)]
    made += moved([plate((0, 0, 0), beam, 0.92, (0.60, 0.33, 0.20), METAL, bevel=0.008)], (0.0, 0.42, -0.08), (-6, 68, 14))
    made += gear((0.36, 0.12, 0.42), 0.20, (70, 20, 0), 10) + moved(bolt((0, 0, 0), 0.08), (-0.42, 0.10, 0.42), (-60, 20, 0))
    return made


def gear(at, r, turn=(0, 0, 0), teeth=12, color=STEEL, thick=0.26):
    outline = []
    for i in range(teeth):
        for part, reach in ((-0.30, 0.80), (-0.18, 1.0), (0.18, 1.0), (0.30, 0.80)):
            a = math.tau * (i + part) / teeth
            outline.append((math.cos(a) * r * reach, math.sin(a) * r * reach))
    t = r * thick
    made = [plate((0, 0, 0), outline, t, color, METAL, bevel=r * 0.03),
        turned((0, 0, 0), [(r * 0.22, -t * 0.85), (r * 0.36, -t * 0.85), (r * 0.38, -t * 0.78), (r * 0.38, t * 0.78), (r * 0.36, t * 0.85), (r * 0.22, t * 0.85), (r * 0.22, -t * 0.85)], color, METAL, (90, 0, 0), 40),
        turned((0, 0, 0), [(0, -t * 0.5), (r * 0.23, -t * 0.5), (r * 0.23, t * 0.5), (0, t * 0.5)], BLACK, RUBBER, (90, 0, 0), 24),
        turned((0, 0, 0), [(r * 0.62, t * 0.4), (r * 0.62, t * 0.62), (r * 0.70, t * 0.62), (r * 0.70, t * 0.4)], color, METAL, (90, 0, 0), 48)]
    for i in range(6):
        a = math.tau * i / 6
        made.append(turned((math.cos(a) * r * 0.51, math.sin(a) * r * 0.51, 0), [(0, -t * 0.52), (r * 0.075, -t * 0.52), (r * 0.075, t * 0.52), (0, t * 0.52)], BLACK, RUBBER, (90, 0, 0), 20))
    return moved(made, at, turn)


def parts():
    spring = [tube(helix((0, 0, 0), 0.12, 0.075, 6, 140), 0.024, (0.80, 0.80, 0.84), METAL)]
    long_bolt = bolt((0, 0, 0), 0.09, (0, 0, 0)) + [turned((0, 0, 0), [(0.05, -0.02)] + [p for i in range(12) for p in ((0.052, -0.05 - i * 0.03), (0.040, -0.065 - i * 0.03))] + [(0, -0.42)], STEEL, METAL, spokes=28)]
    return gear((-0.12, 0.10, 0), 0.46) + gear((0.44, -0.24, 0.12), 0.27, (0, 0, 14), 10, BRASS) + moved(spring, (0.42, 0.10, 0.02), (0, 0, -18)) + moved(long_bolt, (-0.50, -0.22, 0.24), (20, 0, 58))


def plastic():
    bottle = [(0, 0), (0.17, 0), (0.20, 0.03), (0.20, 0.10), (0.185, 0.13), (0.20, 0.16), (0.20, 0.48), (0.18, 0.56), (0.08, 0.68), (0.07, 0.70), (0.07, 0.76), (0, 0.76)]
    cap = [(0, 0.74), (0.088, 0.74), (0.088, 0.84), (0.078, 0.85), (0, 0.85)]
    made = moved([turned((0, 0, 0), bottle, (0.22, 0.58, 0.78), PLAIN), turned((0, 0, 0), cap, WHITE, PLAIN, spokes=20), turned((0, 0, 0), [(0.19, 0.20), (0.204, 0.20), (0.204, 0.44), (0.19, 0.44)], WHITE, PRINT),
        turned((0, 0, 0), [(0.19, 0.26), (0.207, 0.26), (0.207, 0.32), (0.19, 0.32)], BLUE, PRINT)], (-0.24, 0, -0.06), (0, 0, 4))
    tub = [(0, 0), (0.21, 0), (0.23, 0.02), (0.26, 0.44), (0, 0.44)]
    lid = [(0, 0.42), (0.275, 0.42), (0.285, 0.43), (0.285, 0.49), (0.27, 0.505), (0.22, 0.505), (0.21, 0.49), (0, 0.49)]
    made += moved([turned((0, 0, 0), tub, YELLOW, PLAIN), turned((0, 0, 0), lid, RED, PLAIN, spokes=40), turned((0, 0, 0), [(0.20, 0.12), (0.238, 0.12), (0.252, 0.32), (0.20, 0.32)], (0.96, 0.88, 0.62), PRINT)], (0.28, 0, 0.12))
    canister = [P((0, 0.32, 0), (0.42, 0.62, 0.26), (0.30, 0.62, 0.36), PLAIN, ROUND), tube([(-0.12, 0.60, 0), (-0.12, 0.72, 0), (0.06, 0.72, 0), (0.10, 0.62, 0)], 0.035, (0.30, 0.62, 0.36), PLAIN), turned((0.15, 0.60, 0), [(0, 0), (0.055, 0), (0.055, 0.09), (0, 0.09)], BLACK, PLAIN)]
    return made + moved(canister, (0.12, 0.02, -0.36), (0, -14, 0))


def cloth():
    made = []
    def fold(y, size, color):
        layers = [P((0, y, 0), size, color, CLOTH, ROUND)]
        layers.append(P((0, y, 0.008), (size[0] * 0.985, size[1] * 0.10, size[2] * 1.0), tuple(c * 0.45 for c in color), CLOTH, ROUND))
        return layers
    made += fold(0.12, (0.94, 0.24, 0.66), CLOTH_RED) + fold(0.34, (0.88, 0.22, 0.62), CREAM) + fold(0.55, (0.84, 0.22, 0.60), DENIM)
    made += stitches([(-0.36, 0.60, 0.29), (0.36, 0.60, 0.29)], (0.85, 0.70, 0.40)) + stitches([(-0.38, 0.17, 0.32), (0.38, 0.17, 0.32)])
    # 补丁、线轴和针
    made += [P((-0.16, 0.655, 0.05), (0.26, 0.02, 0.24), (0.72, 0.52, 0.28), CLOTH, ROUND, (0, 14, 0)),
        turned((0.24, 0.66, 0.04), [(0, 0), (0.10, 0), (0.10, 0.025), (0.06, 0.03), (0.06, 0.20), (0.10, 0.205), (0.10, 0.23), (0, 0.23)], TIMBER, WOOD), tube(helix((0.24, 0.69, 0.04), 0.07, 0.0145, 11, 200), 0.009, RED, CLOTH, spokes=6),
        tube([(0.02, 0.68, 0.22), (0.30, 0.72, 0.26)], 0.008, STEEL, METAL), tube([(0.30, 0.76, 0.10), (0.34, 0.72, 0.18), (0.31, 0.72, 0.26), (0.20, 0.70, 0.30), (0.08, 0.60, 0.33), (0.10, 0.42, 0.35)], 0.007, RED, CLOTH, spokes=6)]
    return made


def glass():
    a = [(-0.30, -0.45), (0.10, -0.50), (0.24, -0.10), (0.12, 0.30), (-0.06, 0.50), (-0.20, 0.10)]
    b = [(-0.20, -0.40), (0.24, -0.36), (0.30, 0.05), (0.06, 0.44), (-0.14, 0.12)]
    c = [(-0.16, -0.12), (0.18, -0.08), (0.02, 0.20)]
    made = [plate((-0.18, 0.05, 0), a, 0.05, (0.42, 0.74, 0.86), GEM, (0, 14, 12), 0.018), plate((0.26, -0.04, 0.16), b, 0.05, (0.55, 0.86, 0.94), GEM, (0, -12, -16), 0.018),
        plate((0.02, -0.40, 0.34), c, 0.045, (0.50, 0.80, 0.90), GEM, (-50, 10, 0), 0.014), plate((-0.48, -0.42, 0.22), [(x * 0.7, y * 0.7) for x, y in c], 0.04, (0.45, 0.76, 0.88), GEM, (-62, 40, 0), 0.012), plate((0.52, -0.44, 0.05), [(x * 0.6, y * 0.6) for x, y in c], 0.04, (0.45, 0.76, 0.88), GEM, (-60, -30, 0), 0.012)]
    return made


def electronics():
    green = (0.10, 0.42, 0.22)
    made = [P((0, 0, 0), (1.04, 0.05, 0.84), green, PLAIN, plain=True)]
    for x in (-0.47, 0.47):
        for z in (-0.37, 0.37):
            made.append(turned((x, 0.026, z), [(0.02, 0), (0.035, 0), (0.035, 0.006), (0.02, 0.006), (0.02, 0)], BRASS, METAL, spokes=20))
    # 走线
    for i in range(9):
        z = -0.26 + i * 0.045
        made.append(tube([(0.06, 0.028, z), (0.16 + i * 0.012, 0.028, z), (0.24 + i * 0.012, 0.028, z + 0.07), (0.44, 0.028, z + 0.07)], 0.007, (0.75, 0.62, 0.25), METAL, spokes=6))
        made.append(tube([(-0.32 + i * 0.045, 0.028, 0.10), (-0.32 + i * 0.045, 0.028, 0.18 + i * 0.012), (-0.36 + i * 0.045, 0.028, 0.24 + i * 0.012), (-0.36 + i * 0.045, 0.028, 0.38)], 0.007, (0.75, 0.62, 0.25), METAL, spokes=6))
    # 芯片和引脚
    made += [P((-0.14, 0.075, -0.10), (0.42, 0.09, 0.42), BLACK, PLAIN, plain=True), P((-0.14, 0.122, -0.10), (0.30, 0.01, 0.30), (0.30, 0.31, 0.34), METAL, plain=True), P((-0.29, 0.124, -0.25), (0.03, 0.006, 0.03), WHITE, PRINT, ROD)]
    for i in range(9):
        t = -0.17 + i * 0.0425
        for a, b, s in ((-0.14 + t, -0.10 + 0.235, (0.018, 0.05, 0.06)), (-0.14 + t, -0.10 - 0.235, (0.018, 0.05, 0.06)), (-0.14 + 0.235, -0.10 + t, (0.06, 0.05, 0.018)), (-0.14 - 0.235, -0.10 + t, (0.06, 0.05, 0.018))):
            made.append(P((a, 0.05, b), s, STEEL, METAL, plain=True))
    # 电容、线圈、灯
    for x, z, r, h, color in ((0.24, -0.26, 0.075, 0.24, BLUE), (0.40, -0.26, 0.065, 0.20, BLUE), (0.40, 0.28, 0.055, 0.17, BLACK)):
        made += [turned((x, 0.025, z), [(0, 0), (r, 0), (r, 0.02), (r * 0.92, 0.03), (r, 0.04), (r, h - 0.01), (r * 0.9, h), (0, h)], color, PLAIN, spokes=32), turned((x, 0.025, z), [(0, h + 0.002), (r * 0.82, h + 0.002)], STEEL, METAL, spokes=32), P((x + r * 0.55, 0.025 + h * 0.55, z + r * 0.78), (0.03, h * 0.7, 0.012), WHITE, PRINT, plain=True, turn=(0, 35, 0))]
    made += [turned((0.22, 0.08, 0.24), [(0.06, -0.045), (0.12, -0.045), (0.12, 0.045), (0.06, 0.045), (0.06, -0.045)], DARK, STONE)]
    for i in range(16):
        a = math.tau * i / 16
        made.append(tube([(0.22 + math.cos(a) * r, 0.08 + y, 0.24 + math.sin(a) * r) for r, y in ((0.05, -0.05), (0.13, -0.05), (0.13, 0.055), (0.05, 0.055), (0.05, -0.05))], 0.013, COPPER, METAL, spokes=8))
    for x, color in ((-0.42, (1.0, 0.18, 0.10)), (-0.32, (0.25, 1.0, 0.35))):
        made.append(turned((x, 0.025, -0.36), [(0, 0), (0.035, 0), (0.035, 0.06), (0.02, 0.09), (0, 0.095)], color, GLOW, spokes=20))
    for i in range(4):
        z = 0.02 + i * 0.075
        made += [turned((-0.44, 0.06, z), [(0, -0.05), (0.022, -0.05), (0.026, -0.03), (0.02, 0), (0.026, 0.03), (0.022, 0.05), (0, 0.05)], (0.80, 0.62, 0.40), PLAIN, (0, 0, 90), 16), turned((-0.44, 0.06, z), [(0.02, -0.012), (0.027, -0.012), (0.027, 0.0), (0.02, 0.0)], RED, PRINT, (0, 0, 90), 16)]
    # 金手指
    for i in range(10):
        made.append(P((0.05 + i * 0.045, 0.027, 0.40), (0.028, 0.012, 0.06), BRASS, METAL, plain=True))
    return made


# ---------- 工具 ----------

def handle(long, r=0.05, color=TIMBER):
    return [turned((0, 0, 0), [(0, 0), (r * 0.9, 0), (r * 1.15, 0.03), (r, 0.10), (r * 0.95, long * 0.4), (r * 1.05, long * 0.7), (r * 0.95, long), (0, long)], color, WOOD, spokes=20)]


def ribbon(at, color=CLOTH_RED, long=0.30):
    """柄上系的破布条。"""
    x, y, z = at
    return [plate((x, y, z), [(-0.045, 0.0), (0.045, 0.0), (0.06, -long * 0.75), (0.02, -long * 0.66), (-0.01, -long), (-0.06, -long * 0.72)], 0.014, color, CLOTH, (0, 18, 8), bevel=0.003),
        tube([(x - 0.07, y, z - 0.05), (x, y + 0.012, z + 0.02), (x + 0.07, y, z - 0.05)], 0.018, color, CLOTH)]


def lashing(center, wide, tall, deep, color=CREAM, thin=0.024):
    """十字捆的麻绳，正面看得见的一面。"""
    x, y, z = center
    made = []
    for side in (-1, 1):
        for k in (-1, 0, 1):
            o = k * thin * 1.9
            made.append(tube([(x - wide * side + o, y - tall, z - deep), (x - wide * side * 0.9 + o, y - tall * 0.9, z + deep * 0.8), (x + o, y, z + deep + thin * (0.6 + 0.8 * (side > 0))), (x + wide * side * 0.9 + o, y + tall * 0.9, z + deep * 0.8), (x + wide * side + o, y + tall, z - deep)], thin, color, CLOTH))
    return made


def stone_axe():
    rough = [(-0.17, -0.13), (0.02, -0.16), (0.20, -0.20), (0.36, -0.33), (0.47, -0.27), (0.51, -0.10), (0.52, 0.08), (0.48, 0.24), (0.38, 0.32), (0.22, 0.17), (0.02, 0.15), (-0.16, 0.15), (-0.24, 0.02)]
    edge = [(-0.075, -0.24), (0.02, -0.21), (0.075, -0.07), (0.085, 0.07), (0.04, 0.23), (-0.05, 0.28), (-0.03, 0.12), (-0.055, 0.02), (-0.03, -0.10)]
    flint = (0.40, 0.42, 0.45)
    head = [plate((0, 0, 0), rough, 0.20, flint, STONE, bevel=0.06), plate((0.45, 0, 0), edge, 0.075, (0.70, 0.72, 0.74), STONE, bevel=0.028)]
    # 打石头留下的一片片茬口
    for x, y, w, turn, tone in ((0.24, 0.05, 0.13, 20, 0.52), (0.30, -0.13, 0.11, -30, 0.47), (0.36, 0.18, 0.08, 60, 0.56)):
        head.append(plate((x, y, 0.094), [(-w, -w * 0.4), (w * 0.2, -w * 0.7), (w, 0.0), (w * 0.3, w * 0.6), (-w * 0.7, w * 0.5)], 0.024, (tone, tone + 0.01, tone + 0.03), STONE, (0, 0, turn), bevel=0.011))
    return moved(handle(1.28, 0.058) + moved(head + lashing((0, 0, 0), 0.10, 0.15, 0.105), (0, 1.02, 0)) + wrap((0, 0.80, 0), 0.066, 0.13, 4, CREAM) + wrap((0, 0.27, 0), 0.064, 0.30, 7, LEATHER) + ribbon((0.03, 0.72, 0.07)), turn=(0, 0, 38))


def stone_pick():
    flint = (0.40, 0.42, 0.45)
    long = [(-0.52, -0.16), (-0.40, -0.15), (-0.18, -0.11), (0.0, -0.10), (0.20, -0.13), (0.44, -0.26), (0.62, -0.40), (0.56, -0.24), (0.42, -0.04), (0.20, 0.10), (0.0, 0.14), (-0.20, 0.11), (-0.40, 0.03), (-0.54, 0.0)]
    head = [plate((0, 0, 0), long, 0.19, flint, STONE, bevel=0.058), plate((0.50, -0.28, 0), [(-0.10, 0.06), (0.0, -0.05), (0.14, -0.15), (0.09, 0.02), (0.0, 0.12)], 0.10, (0.70, 0.72, 0.74), STONE, bevel=0.035),
        plate((-0.50, -0.08, 0), [(-0.07, -0.085), (0.05, -0.075), (0.03, 0.09), (-0.07, 0.085)], 0.075, (0.70, 0.72, 0.74), STONE, bevel=0.028)]
    for x, y, w, turn, tone in ((0.26, -0.03, 0.12, -35, 0.52), (-0.27, -0.03, 0.12, 10, 0.50), (0.38, -0.16, 0.08, -50, 0.57)):
        head.append(plate((x, y, 0.090), [(-w, -w * 0.4), (w * 0.2, -w * 0.6), (w, 0.0), (w * 0.3, w * 0.5), (-w * 0.7, w * 0.4)], 0.024, (tone, tone + 0.01, tone + 0.03), STONE, (0, 0, turn), bevel=0.011))
    return moved(handle(1.24, 0.058) + moved(head + lashing((0, 0.01, 0), 0.11, 0.14, 0.10), (0, 1.02, 0)) + wrap((0, 0.80, 0), 0.066, 0.13, 4, CREAM) + wrap((0, 0.27, 0), 0.064, 0.30, 7, LEATHER) + ribbon((0.03, 0.72, 0.07), (0.30, 0.38, 0.27)), turn=(0, 0, 34))


def iron_axe():
    blade = [(-0.13, -0.11), (0.09, -0.11), (0.24, -0.19), (0.34, -0.27), (0.42, -0.12), (0.43, 0.08), (0.36, 0.25), (0.24, 0.16), (0.09, 0.11), (-0.13, 0.11), (-0.18, 0.08), (-0.18, -0.08)]
    head = [plate((0, 0, 0), blade, 0.13, DARK, METAL, bevel=0.022), plate((0.20, 0, 0), [(-0.05, -0.115), (0.02, -0.14), (0.13, -0.225), (0.19, -0.10), (0.20, 0.07), (0.15, 0.20), (0.02, 0.135), (-0.05, 0.115)], 0.142, RED, PAINT, bevel=0.012),
        plate((0.40, 0, 0), [(-0.045, -0.31), (0.03, -0.26), (0.085, -0.13), (0.10, 0.03), (0.075, 0.18), (0.01, 0.30), (-0.055, 0.28), (-0.02, 0.10), (-0.015, -0.10)], 0.055, (0.88, 0.90, 0.95), METAL, bevel=0.022),
        plate((-0.19, 0, 0), [(-0.04, -0.10), (0.04, -0.10), (0.04, 0.10), (-0.04, 0.10)], 0.16, (0.42, 0.44, 0.48), METAL, bevel=0.022), P((0, 0.15, 0), (0.06, 0.10, 0.07), BRASS, METAL, plain=True)]
    for x, y in ((0.17, -0.07), (0.17, 0.07)):
        head += bolt((x, y, 0.073), 0.020)
    head += bolt((0, 0, 0.068), 0.036) + [tube([(0.30, -0.13, 0.074), (0.345, 0.0, 0.075), (0.31, 0.12, 0.074)], 0.007, CREAM, PAINT)]
    return moved(handle(1.26, 0.052, DARK_TIMBER) + moved(head, (0, 1.05, 0)) + wrap((0, 0.86, 0), 0.058, 0.08, 2, BLACK, RUBBER) + wrap((0, 0.28, 0), 0.058, 0.32, 8, LEATHER) + [turned((0, 0.68, 0), [(0.05, 0), (0.066, 0), (0.066, 0.05), (0.05, 0.05)], COPPER, METAL)]
        + ribbon((0.03, 0.80, 0.06), YELLOW, 0.26), turn=(0, 0, 38))


def iron_pick():
    path = arc((0, 0.50, 0), 0.72, 36, 144, 28)
    head = [tube(path, 0.072, (0.36, 0.38, 0.42), METAL, [0.22 + 0.78 * min(1.0, 2.6 * min(i, 27 - i) / 27) for i in range(28)], 10), P((0, 1.22, 0), (0.20, 0.19, 0.20), YELLOW, PAINT, plain=True), P((0, 1.22, 0), (0.215, 0.045, 0.215), DARK, METAL, plain=True), P((0, 1.35, 0), (0.06, 0.07, 0.07), BRASS, METAL, plain=True)]
    head += [tube(path[:6], 0.074, (0.88, 0.90, 0.95), METAL, [0.08, 0.26, 0.42, 0.55, 0.68, 0.80], 10), plate((path[-1][0] + 0.02, path[-1][1] + 0.02, 0), [(-0.11, -0.10), (-0.03, -0.12), (0.09, 0.05), (0.02, 0.10)], 0.10, (0.88, 0.90, 0.95), METAL, bevel=0.03)]
    for x in (-0.062, 0.062):
        for y in (1.165, 1.275):
            head += bolt((x, y, 0.102), 0.018)
    return moved(handle(1.24, 0.052) + head + wrap((0, 0.28, 0), 0.058, 0.32, 8, DENIM) + [turned((0, y, 0), [(0.05, 0), (0.066, 0), (0.066, 0.04), (0.05, 0.04)], COPPER, METAL) for y in (0.84, 0.94)] + ribbon((0.03, 0.80, 0.06), CLOTH_RED, 0.26), turn=(0, 0, 34))


def air_pick():
    """风镐，尖朝下。"""
    made = [turned((0, 0, 0), [(0, 0.0), (0.012, 0.0), (0.075, 0.17), (0.075, 0.24), (0.055, 0.26), (0.055, 0.62), (0, 0.62)], (0.80, 0.82, 0.86), METAL, spokes=6), turned((0, 0.60, 0), [(0, 0), (0.09, 0), (0.105, 0.03), (0.105, 0.10), (0.13, 0.14), (0.13, 0.18), (0, 0.18)], STEEL, METAL)]
    made += [turned((0, 0.78 + i * 0.045, 0), [(0, 0), (0.15, 0), (0.165, 0.014), (0.15, 0.030), (0, 0.030)], BLACK, RUBBER) for i in range(4)]
    made += [turned((0, 0.96, 0), [(0, 0), (0.17, 0), (0.195, 0.03), (0.195, 0.44), (0.17, 0.47), (0, 0.47)], YELLOW, PAINT), turned((0, 1.43, 0), [(0, 0), (0.205, 0), (0.215, 0.015), (0.215, 0.13), (0.17, 0.17), (0, 0.17)], DARK, METAL)]
    made += [turned((0, y, 0), [(0.18, 0), (0.21, 0), (0.21, 0.035), (0.18, 0.035)], DARK, METAL) for y in (0.99, 1.36)]
    for i in range(6):
        a = math.tau * i / 6 + 0.4
        made += [tube([(math.cos(a) * 0.197, 1.08, math.sin(a) * 0.197), (math.cos(a + 0.5) * 0.198, 1.30, math.sin(a + 0.5) * 0.198)], 0.020, BLACK, PLAIN)]
    # 横把手、扳机和气瓶
    made += [tube([(-0.44, 1.66, 0), (-0.20, 1.70, 0), (0.20, 1.70, 0), (0.44, 1.66, 0)], 0.040, DARK, METAL), tube([(-0.47, 1.655, 0), (-0.26, 1.69, 0)], 0.058, BLACK, RUBBER), tube([(0.47, 1.655, 0), (0.26, 1.69, 0)], 0.058, BLACK, RUBBER), P((0, 1.65, 0), (0.18, 0.12, 0.16), DARK, METAL, ROUND)]
    made += [plate((0.33, 1.60, 0.03), [(-0.12, -0.02), (0.10, -0.03), (0.12, 0.0), (-0.10, 0.025)], 0.03, RED, PAINT, bevel=0.006)]
    can = [(0, 0), (0.07, 0), (0.095, 0.03), (0.095, 0.36), (0.07, 0.42), (0.03, 0.44), (0.03, 0.49), (0, 0.49)]
    made += [turned((0.29, 0.97, 0.06), can, (0.30, 0.45, 0.40), PAINT)] + [tube(arc((0.27, y, 0.05), 0.125, 0, 360, 28, "xz"), 0.016, COPPER, METAL) for y in (1.06, 1.28)]
    made += [tube([(0.29, 1.45, 0.06), (0.30, 1.54, 0.08), (0.20, 1.58, 0.13), (0.10, 1.52, 0.16)], 0.020, BLACK, RUBBER)] + [turned((-0.02, 1.17, 0.18), [(0, 0), (0.075, 0), (0.075, 0.03), (0.06, 0.04), (0, 0.04)], STEEL, METAL, (90, 0, 0)), plate((-0.02, 1.17, 0.225), [(-0.006, 0), (0.006, 0), (0.030, 0.04), (0.022, 0.048)], 0.006, RED, PLAIN, bevel=0)]
    return moved(made, turn=(0, 0, 34))


def crowbar_tool():
    hook = [(0, 1.20, 0), (0.0, 1.32, 0), (0.05, 1.43, 0), (0.15, 1.47, 0), (0.25, 1.42, 0), (0.29, 1.32, 0)]
    made = [tube([(0, 0.02, 0), (0, 1.22, 0)], 0.058, RED, PAINT, spokes=6), tube(hook, 0.062, DARK, METAL, [1, 1.05, 1.08, 1.05, 1.0, 0.95], 6), tube([(0, 0.03, 0), (0.01, -0.10, 0)], 0.058, DARK, METAL, spokes=6),
        plate((0.012, -0.10, 0), [(-0.06, 0.04), (-0.075, -0.17), (0.075, -0.17), (0.06, 0.04)], 0.055, (0.86, 0.88, 0.93), METAL, (0, 0, 6), bevel=0.02)]
    for z in (-0.045, 0.045): # 羊角
        made.append(plate((0.30, 1.28, z), [(-0.045, 0.06), (0.045, 0.07), (0.040, -0.06), (0.015, -0.16), (-0.035, -0.05)], 0.042, (0.86, 0.88, 0.93), METAL, (0, z * 300, 8), bevel=0.012))
    # 磨掉漆的地方、胶带和绳子
    for y, h in ((0.72, 0.05), (1.02, 0.035), (0.58, 0.02)):
        made.append(turned((0, y, 0), [(0.055, 0), (0.0615, 0), (0.0615, h), (0.055, h)], (0.45, 0.46, 0.50), METAL, spokes=6))
    return moved(made + wrap((0, 0.30, 0), 0.062, 0.32, 8, BLACK, RUBBER) + wrap((0, 0.86, 0), 0.062, 0.12, 4, CREAM), turn=(0, 0, 36))


def cutter_tool():
    """切割机：油锯的机身，换成大锯片和半边护罩。"""
    body = power_tool()[:13]
    outline = []
    for i in range(22):
        for part, r in ((0.0, 0.45), (0.10, 0.385), (0.62, 0.40)):
            a = math.tau * (i + part) / 22
            outline.append((math.cos(a) * r, math.sin(a) * r))
    c = (0.56, 0.32)
    made = [part if part.get("color") != ORANGE else {**part, "color": RED} for part in body] + [P((0.12, 0.42, 0.07), (0.42, 0.12, 0.09), DARK, METAL, ROUND), plate((*c, 0), outline, 0.030, (0.70, 0.72, 0.76), METAL, bevel=0.004), turned((*c, 0.0), [(0, -0.05), (0.16, -0.05), (0.16, 0.03), (0.145, 0.045), (0, 0.045)], DARK, METAL, (90, 0, 0))]
    made += [turned((c[0], c[1], 0.016), [(r, 0), (r, 0.006), (r + 0.014, 0.006), (r + 0.014, 0)], (0.48, 0.50, 0.54), METAL, (90, 0, 0)) for r in (0.24, 0.31)] + bolt((*c, 0.05), 0.05)
    cover = [(c[0] + math.cos(a) * 0.475, c[1] + math.sin(a) * 0.475) for a in np.linspace(math.radians(20), math.radians(178), 26)] + [(c[0] + math.cos(a) * 0.20, c[1] + math.sin(a) * 0.20) for a in np.linspace(math.radians(178), math.radians(20), 16)]
    made += [plate((0, 0, 0), cover, 0.13, YELLOW, PAINT, bevel=0.018)]
    for a in (48, 88, 128): # 警示条
        u, v = math.cos(math.radians(a)), math.sin(math.radians(a))
        made.append(plate((c[0] + u * 0.335, c[1] + v * 0.335, 0.066), [(-0.10, -0.030), (0.10, -0.030), (0.10, 0.030), (-0.10, 0.030)], 0.006, BLACK, PLAIN, (0, 0, a + 14), bevel=0))
    for a in (28, 68, 108, 148, 172):
        made += bolt((c[0] + math.cos(math.radians(a)) * 0.43, c[1] + math.sin(math.radians(a)) * 0.43, 0.068), 0.016)
    return made


def pipe_wrench():
    """大管钳。"""
    made = [plate((0, 0, 0), [(-0.075, 0.0), (0.075, 0.0), (0.065, 0.30), (0.075, 0.78), (0.15, 0.90), (0.16, 1.08), (0.36, 1.12), (0.37, 1.20), (-0.02, 1.20), (-0.10, 1.10), (-0.12, 0.90), (-0.075, 0.78), (-0.065, 0.30)], 0.12, RED, PAINT, bevel=0.022),
        turned((0, 0.0, 0), [(0.05, -0.06), (0.10, -0.06), (0.11, -0.045), (0.11, 0.045), (0.10, 0.06), (0.05, 0.06), (0.05, -0.06)], RED, PAINT, (90, 0, 0)), plate((0, 0.62, 0.060), [(-0.035, -0.14), (0.035, -0.14), (0.04, 0.14), (-0.04, 0.14)], 0.014, (0.52, 0.09, 0.07), PAINT, bevel=0.005),
        plate((-0.02, 1.16, 0), [(-0.05, -0.30), (0.03, -0.30), (0.03, 0.20), (0.42, 0.24), (0.42, 0.36), (0.30, 0.40), (0.0, 0.40), (-0.05, 0.34)], 0.085, DARK, METAL, bevel=0.018), turned((-0.03, 0.90, 0), [(0, 0), (0.115, 0), (0.125, 0.012), (0.125, 0.09), (0.115, 0.10), (0, 0.10)], STEEL, METAL, spokes=18)]
    for i in range(6):
        made += [plate((0.09 + i * 0.048, 1.205, 0), [(-0.024, -0.01), (0.024, -0.01), (0.012, 0.035)], 0.10, (0.88, 0.90, 0.95), METAL, bevel=0), plate((0.09 + i * 0.048, 1.392, 0), [(-0.024, 0.01), (-0.012, -0.035), (0.024, 0.01)], 0.080, (0.88, 0.90, 0.95), METAL, bevel=0)]
    for i in range(18): # 螺母上的滚花
        a = math.tau * i / 18
        made.append(P((-0.03 + math.cos(a) * 0.125, 0.95, math.sin(a) * 0.125), (0.014, 0.075, 0.014), DARK, METAL, plain=True))
    return moved(made + wrap((0, 0.30, 0), 0.088, 0.30, 7, BLACK, RUBBER), turn=(0, 0, 34))


def power_tool():
    body = [P((-0.30, 0.42, 0), (0.62, 0.40, 0.34), ORANGE, PAINT, ROUND), P((-0.30, 0.24, 0), (0.60, 0.10, 0.32), DARK, PLAIN, ROUND), tube([(-0.60, 0.42, 0.0), (-0.72, 0.50, 0), (-0.70, 0.68, 0), (-0.52, 0.74, 0), (-0.20, 0.72, 0), (-0.06, 0.64, 0)], 0.045, BLACK, RUBBER),
        tube(arc((0.0, 0.56, 0), 0.24, -28, 100, 14, "yz"), 0.03, BLACK, RUBBER)]
    body[-1] = tube([(-0.02, 0.36, 0.20), (0.02, 0.62, 0.22), (0.02, 0.74, 0.12), (0.02, 0.74, -0.14), (0.0, 0.60, -0.20)], 0.032, BLACK, RUBBER)
    # 散热缝、启动绳、油箱盖
    for i in range(5):
        body.append(P((-0.44 + i * 0.05, 0.48, 0.172), (0.022, 0.15, 0.012), BLACK, RUBBER, turn=(0, 0, -14), plain=True))
    body += [turned((-0.14, 0.40, 0.165), [(0, 0), (0.10, 0), (0.10, 0.025), (0.085, 0.035), (0.05, 0.03), (0, 0.03)], DARK, METAL, (90, 0, 0)), turned((-0.48, 0.30, 0.165), [(0, 0), (0.045, 0), (0.045, 0.04), (0, 0.045)], BLACK, PLAIN, (90, 0, 0), 12)] + bolt((-0.14, 0.40, 0.205), 0.026)
    bar = [(-0.10, -0.085), (0.90, -0.085), (0.97, -0.05), (1.0, 0.0), (0.97, 0.05), (0.90, 0.085), (-0.10, 0.085)]
    body += [plate((0.06, 0.40, 0), bar, 0.035, STEEL, METAL, bevel=0.006), plate((0.42, 0.40, 0.019), [(-0.20, -0.014), (0.36, -0.014), (0.36, 0.014), (-0.20, 0.014)], 0.006, BLACK, RUBBER, bevel=0)]
    chain = [(x, 0.40 + s * 0.10) for s in (1,) for x in np.linspace(0.02, 0.96, 14)] + [(1.045, 0.45), (1.075, 0.40), (1.045, 0.35)] + [(x, 0.30) for x in np.linspace(0.96, 0.02, 14)]
    for i, (x, y) in enumerate(chain):
        lean = 0 if i < 14 else (-45, -90, -135)[i - 14] if i < 17 else 180
        body += moved([P((0, 0, 0), (0.058, 0.036, 0.05), DARK, METAL, plain=True), plate((0.0, 0.034, 0), [(-0.028, -0.02), (0.028, -0.02), (0.024, 0.030), (-0.006, 0.0)], 0.02, STEEL, METAL, bevel=0)], (x, y, 0), (0, 0, lean))
    return body


def spear():
    tip = [(-0.07, 0), (0.07, 0), (0.11, 0.12), (0.07, 0.30), (0.0, 0.46), (-0.07, 0.30), (-0.11, 0.12)]
    feathers = []
    for x, a in ((0.07, -165), (-0.06, 172), (0.0, 180)):
        feathers.append(plate((x, 1.22, 0.05), [(0, 0), (0.035, 0.08), (0.03, 0.24), (0.0, 0.30), (-0.03, 0.24), (-0.035, 0.08)], 0.010, RED if x > 0 else CREAM, CLOTH, (0, 0, a), 0))
    return moved(handle(1.42, 0.042) + [plate((0, 1.36, 0), tip, 0.07, (0.56, 0.56, 0.58), STONE, bevel=0.026)] + feathers + wrap((0, 1.32, 0), 0.052, 0.16, 5, CREAM) + wrap((0, 0.62, 0), 0.050, 0.24, 6, LEATHER) + wrap((0, 0.10, 0), 0.050, 0.10, 3, CLOTH_RED), turn=(0, 0, -40))


# ---------- 属性 ----------

def heart():
    outline = []
    for t in np.linspace(0, math.tau, 60, endpoint=False):
        outline.append((0.030 * 16 * math.sin(t) ** 3, 0.030 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))))
    outline = outline[::-1]
    def make():
        bm = bmesh.new()
        rings = []
        for k in range(13):
            a = math.pi * k / 12 - math.pi / 2
            s, z = max(0.02, math.cos(a)) ** 0.55, math.sin(a) * 0.20
            rings.append([bm.verts.new((x * s, (y - 0.03) * s + 0.03, z)) for x, y in outline])
        for a, b in zip(rings, rings[1:]):
            for j in range(60):
                bm.faces.new((a[j], a[(j + 1) % 60], b[(j + 1) % 60], b[j]))
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    made = [solid((0, 0, 0), make, (0.85, 0.08, 0.08), PLAIN)]
    # 裂口缝了几针，贴一条胶布。
    crack = [(0.06, 0.30, 0.18), (-0.02, 0.18, 0.205), (0.07, 0.06, 0.212), (-0.01, -0.06, 0.205), (0.05, -0.18, 0.185)]
    made.append(tube(crack, 0.014, (0.16, 0.01, 0.01), RUBBER))
    for (x0, y0, z0), (x1, y1, z1) in zip(crack, crack[1:]):
        x, y, z = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
        made.append(tube([(x - 0.075, y + 0.02, z - 0.01), (x, y, z + 0.018), (x + 0.075, y - 0.02, z - 0.01)], 0.012, CREAM, CLOTH))
    made += moved([P((0, 0, 0), (0.30, 0.10, 0.014), (0.86, 0.68, 0.48), CLOTH, ROUND), P((0, 0, 0.006), (0.10, 0.075, 0.012), (0.94, 0.86, 0.72), CLOTH, ROUND)], (-0.25, 0.17, 0.165), (-14, -22, 38))
    return made


def bone(a, b, r0, r1, color, kind=SKIN):
    """两头圆的一节，手指用。"""
    a, b = Vector(a), Vector(b)
    count = 9
    path, size = [], []
    way = (b - a).normalized()
    for i in range(count):
        t = math.pi / 2 * (1 - i / (count - 1))
        path.append(a - way * math.sin(t) * r0)
        size.append(max(0.04, math.cos(t)) * r0)
    for i in range(count):
        t = math.pi / 2 * i / (count - 1)
        path.append(b + way * math.sin(t) * r1)
        size.append(max(0.04, math.cos(t)) * r1)
    return tube(path, 1.0, color, kind, size, 24)


def fist():
    """朝镜头打过来的拳头。"""
    skin, light = (0.86, 0.60, 0.42), (0.90, 0.66, 0.48)
    made = [P((0, 0.52, -0.02), (0.60, 0.46, 0.40), skin, SKIN, SOFT)]
    for i in range(4):
        x = -0.235 + i * 0.155
        y = 0.655 - 0.035 * abs(i - 1.2)
        r = 0.088 - 0.006 * (i == 3) - 0.004 * (i == 0)
        made += [bone((x * 0.92, y, 0.06), (x, y, 0.24), r, r * 1.05, light), bone((x, y - 0.01, 0.25), (x, y - 0.215, 0.29), r * 1.02, r * 0.96, light), bone((x, y - 0.225, 0.27), (x, y - 0.245, 0.12), r * 0.92, r * 0.86, skin)]
        made += [tube([(x - 0.05, y + 0.015, 0.337), (x, y + 0.022, 0.348), (x + 0.05, y + 0.015, 0.337)], 0.006, (0.55, 0.28, 0.18), SKIN, [0.2, 1, 0.2], 6)]
    made += [bone((0.33, 0.44, 0.02), (0.29, 0.36, 0.25), 0.12, 0.092, skin), bone((0.29, 0.35, 0.27), (0.03, 0.375, 0.385), 0.090, 0.078, light), P((0.005, 0.395, 0.450), (0.10, 0.075, 0.035), (0.96, 0.80, 0.70), PLAIN, BALL, (-10, -8, 6))]
    made += [turned((0, -0.06, -0.04), [(0, 0), (0.19, 0), (0.20, 0.36), (0, 0.40)], skin, SKIN)]
    for i in range(5):
        made.append(turned((0, -0.05 + i * 0.066, -0.04), [(0.18, 0), (0.222, 0.006), (0.230, 0.035), (0.222, 0.066), (0.18, 0.072)], CREAM if i % 2 else (0.80, 0.72, 0.56), CLOTH, (4 - i * 2, 0, 5 - i * 3)))
    # 指节上套着铁环，带尖
    made.append(tube([(-0.33, 0.60, 0.20), (-0.30, 0.615, 0.33), (-0.10, 0.63, 0.36), (0.10, 0.625, 0.36), (0.28, 0.60, 0.34), (0.33, 0.585, 0.20)], 0.038, STEEL, METAL))
    for i in range(4):
        made.append(turned((-0.235 + i * 0.155, 0.618, 0.375), [(0, 0), (0.046, 0), (0.038, 0.02), (0.006, 0.10), (0, 0.102)], (0.75, 0.77, 0.80), METAL, (84, 0, 0), 24))
    return made


def target():
    made = []
    for i, (r, color) in enumerate(((0.52, RED), (0.42, WHITE), (0.32, RED), (0.22, WHITE), (0.12, RED))):
        made.append(turned((0, 0, 0), [(0, -0.04), (r, -0.04), (r, 0.02 + i * 0.006), (r - 0.008, 0.028 + i * 0.006), (0, 0.028 + i * 0.006)], color, PAINT, (90, 0, 0)))
    made.append(turned((0, 0, 0), [(0.50, -0.06), (0.555, -0.06), (0.565, -0.05), (0.565, 0.04), (0.555, 0.05), (0.50, 0.05)], DARK_TIMBER, WOOD, (90, 0, 0)))
    def arrow(color):
        shaft = [turned((0, 0, 0), [(0, 0), (0.014, 0), (0.014, 0.72), (0, 0.72)], TIMBER, WOOD, spokes=12), turned((0, 0, 0), [(0, -0.02), (0.022, -0.02), (0.022, 0.07), (0, 0.07)], STEEL, METAL, spokes=12)]
        for i in range(3):
            shaft += moved([plate((0.045, 0.60, 0), [(-0.035, -0.10), (0.035, -0.06), (0.035, 0.09), (-0.035, 0.12)], 0.010, color, CLOTH, bevel=0)], turn=(0, i * 120, 0))
        return shaft
    made += moved(arrow(YELLOW), (0.02, 0.01, 0.04), (72, 26, 0)) + moved(arrow(BLUE), (-0.17, 0.20, 0.04), (76, 16, 0))
    for x, y in ((0.24, -0.20), (-0.30, -0.12), (0.12, 0.33)):
        made += [turned((x, y, 0.04), [(0, 0.012), (0.022, 0.012), (0.034, 0.0)], BLACK, RUBBER, (90, 0, 0), 14)]
    return made


def boot():
    sole = [(-0.42, 0), (-0.10, 0), (0.0, 0.03), (0.50, 0.02), (0.58, 0.08), (0.55, 0.13), (-0.44, 0.13)]
    side = [(-0.40, 0.10), (0.48, 0.10), (0.57, 0.18), (0.54, 0.30), (0.38, 0.38), (0.12, 0.46), (0.04, 0.60), (0.04, 0.86), (-0.40, 0.86), (-0.38, 0.60), (-0.43, 0.32)]
    made = [plate((0, 0, 0), side, 0.34, (0.72, 0.20, 0.13), CLOTH, bevel=0.075), plate((0, 0, 0), sole, 0.39, CREAM, RUBBER, bevel=0.02), plate((0, 0, 0), [(0.34, 0.12), (0.56, 0.12), (0.585, 0.18), (0.55, 0.29), (0.44, 0.33)], 0.36, (0.40, 0.12, 0.08), CLOTH, bevel=0.07),
        P((-0.18, 0.84, 0), (0.48, 0.09, 0.38), (0.45, 0.13, 0.09), CLOTH, ROUND), P((-0.18, 0.86, 0), (0.34, 0.07, 0.24), BLACK, RUBBER, ROUND)]
    for i in range(11):
        made.append(P((-0.39 + i * 0.092, 0.03, 0), (0.05, 0.06, 0.40), (0.62, 0.56, 0.44), RUBBER, plain=True))
    # 鞋带
    for i in range(5):
        x, y = 0.30 - i * 0.065, 0.42 + i * 0.075 - (0.02 if i == 0 else 0)
        x = max(x, 0.055)
        made.append(tube([(x - 0.05, y - 0.05, 0.165), (x + 0.005, y + 0.02, 0.09), (x + 0.02, y + 0.045, 0), (x + 0.005, y + 0.02, -0.09), (x - 0.05, y - 0.05, -0.165)], 0.018, CREAM, CLOTH))
        made.append(turned((x - 0.055, y - 0.055, 0.168), [(0.010, 0), (0.024, 0), (0.024, 0.012), (0.010, 0.012), (0.010, 0)], BRASS, METAL, (90, 0, 0), 16))
    made += stitches([(-0.36, 0.17, 0.172), (0.30, 0.17, 0.172)]) + stitches([(-0.33, 0.30, 0.172), (-0.30, 0.74, 0.172)])
    # 风：三道速度线
    for y, a, b in ((0.62, -0.95, -0.52), (0.38, -1.10, -0.55), (0.14, -0.92, -0.52)):
        made.append(tube([(a, y, 0), ((a + b) / 2, y, 0), (b, y, 0)], 0.030, YELLOW, PAINT, [0.15, 0.8, 1.0]))
    return made


def shield():
    def outline(k):
        right = [(0.44, 0.42), (0.44, 0.10), (0.40, -0.12), (0.28, -0.34), (0.0, -0.56)]
        points = [(0.0, 0.52), (-0.20, 0.44), (-0.44, 0.42), (-0.44, 0.10), (-0.40, -0.12), (-0.28, -0.34)] + right[::-1] + [(0.20, 0.44)]
        return [(x * k, y * k) for x, y in points]
    made = [plate((0, 0, 0), outline(1.0), 0.10, STEEL, METAL, bevel=0.03), plate((0, 0, 0.045), outline(0.84), 0.05, BLUE, PAINT, bevel=0.016), plate((0, 0.03, 0.082), cross(0.23, 0.078), 0.05, WHITE, PAINT, bevel=0.014)]
    for x, y in ((-0.38, 0.36), (0.38, 0.36), (-0.40, 0.05), (0.40, 0.05), (-0.27, -0.26), (0.27, -0.26), (0, 0.465), (0, -0.48)):
        made.append(P((x, y, 0.055), (0.052, 0.052, 0.04), BRASS, METAL, BALL))
    return made


def clover():
    made = []
    for i in range(4):
        half = []
        for t in np.linspace(0, math.tau, 40, endpoint=False):
            half.append((0.0165 * 16 * math.sin(t) ** 3, 0.26 + 0.0165 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))))
        color = (0.24, 0.58, 0.20) if i % 2 else (0.30, 0.66, 0.24)
        leaf = [plate((0, 0, 0), half[::-1], 0.05, color, LEAF, bevel=0.018), tube([(0, 0.04, 0.026), (0, 0.24, 0.034), (0, 0.36, 0.028)], 0.012, (0.62, 0.86, 0.42), LEAF, [1, 0.8, 0.2])]
        for s in (-1, 1):
            for y in (0.12, 0.20, 0.28):
                leaf.append(tube([(0, y, 0.028), (s * 0.08, y + 0.07, 0.030), (s * 0.15, y + 0.10, 0.024)], 0.007, (0.58, 0.82, 0.40), LEAF, [1, 0.7, 0.2], 6))
        # 浅色的月牙
        leaf.append(tube([(-0.13, 0.20, 0.028), (-0.07, 0.31, 0.030), (0, 0.27, 0.031), (0.07, 0.31, 0.030), (0.13, 0.20, 0.028)], 0.016, (0.70, 0.90, 0.56), LEAF, [0.2, 1, 0.9, 1, 0.2], 8))
        made += moved(leaf, turn=(-10, 0, 45 + i * 90))
    made += [tube([(0, 0, -0.02), (0.05, -0.20, -0.02), (0.14, -0.42, 0.0), (0.26, -0.60, 0.02)], 0.030, (0.26, 0.50, 0.18), LEAF, [0.8, 1, 1, 1.2])]
    for x, y in ((0.24, 0.30), (-0.30, -0.18)):
        made.append(P((x, y, 0.06), (0.07, 0.07, 0.05), (0.75, 0.92, 1.0), GLASS, BALL))
    return made


def crystal(color):
    def shard(at, r, long, turn, shade=1.0):
        c = tuple(min(1.0, v * shade) for v in color)
        return moved([turned((0, 0, 0), [(0, -0.02), (r * 0.72, 0), (r, long * 0.22), (r * 0.92, long * 0.72), (0, long)], c, GEM, spokes=6)], at, turn)
    made = shard((0, 0, 0), 0.20, 1.10, (0, 12, -3)) + shard((-0.20, 0.02, 0.06), 0.13, 0.72, (4, 30, 24), 0.85) + shard((0.21, 0.02, 0.05), 0.14, 0.64, (4, 10, -28), 1.15)
    made += shard((0.06, 0, 0.20), 0.10, 0.46, (30, 20, -8), 1.1) + shard((-0.10, 0, 0.20), 0.08, 0.34, (34, 0, 20), 0.9) + shard((0.10, 0, -0.18), 0.12, 0.70, (-20, 0, -14), 0.8) + shard((-0.32, 0, 0.12), 0.06, 0.30, (12, 0, 46), 1.1) + shard((0.36, 0, 0.14), 0.06, 0.26, (14, 0, -50))
    made += [P((-0.12, -0.03, 0.02), (0.60, 0.26, 0.50), (0.34, 0.32, 0.34), STONE, BALL), P((0.20, -0.04, 0.08), (0.50, 0.22, 0.46), (0.40, 0.37, 0.38), STONE, BALL)]
    return made


# ---------- 设施和部件 ----------

def campfire():
    made = []
    for i in range(9):
        a = math.tau * i / 9 + 0.2
        made.append(P((math.cos(a) * 0.52, 0.06, math.sin(a) * 0.52), (0.24, 0.19, 0.22), (0.46 + 0.05 * (i % 3), 0.43 + 0.04 * (i % 3), 0.40), STONE, BALL, (0, i * 40, 0)))
    for i in range(5):
        a = i * 72 + 15
        made += moved(log((0, 0, 0), 0.075, 0.72, (0, 0, 0), (0.30, 0.20, 0.14)), (math.cos(math.radians(a)) * 0.20, 0.24, -math.sin(math.radians(a)) * 0.20), (0, a, 48))
    def flame(at, r, long, color, turn, kind=GLOW):
        rows = [(0, 0), (r * 0.72, long * 0.05), (r, long * 0.20), (r * 0.86, long * 0.40), (r * 0.52, long * 0.64), (r * 0.20, long * 0.86), (0, long)]
        def make():
            bm = shape_turned(rows, (1, 1, 1), 28)
            for v in bm.verts:
                up = v.co.y / long
                v.co.x += math.sin(up * 4.6 + turn) * r * 0.55 * up
                v.co.z += math.cos(up * 3.9 + turn * 2) * r * 0.35 * up
            return bm
        return solid(at, make, color, kind)
    for i in range(7):
        a = math.tau * i / 7
        made.append(flame((math.cos(a) * 0.17, 0.12, math.sin(a) * 0.17), 0.13, 0.52 + 0.16 * (i % 3), (1.0, 0.30, 0.04), i * 1.7))
    made += [flame((0, 0.12, 0), 0.20, 1.02, (1.0, 0.40, 0.05), 0.6)]
    for i in range(5):
        a = math.tau * i / 5 + 0.62 - 1.2
        made.append(flame((math.cos(a) * 0.20, 0.12, math.sin(a) * 0.20), 0.085, 0.36 + 0.10 * (i % 2), (1.0, 0.74, 0.16), i * 2.3 + 1))
    for x, y, z in ((0.20, 1.0, 0.1), (-0.18, 0.92, 0.1), (0.08, 1.18, 0), (-0.28, 0.72, 0.2), (0.33, 0.70, 0.12)):
        made.append(P((x, y, z), (0.035, 0.045, 0.035), (1.0, 0.62, 0.12), GLOW, BALL))
    return made


def pumpkin(face=False):
    def make():
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=120, v_segments=40, radius=0.5)
        for v in bm.verts:
            x, z, y = v.co
            a = math.atan2(z, x)
            ribs = 1.0 - 0.13 * (1 - abs(math.sin(a * 5))) ** 2.2
            flat = math.hypot(x, z) * 2
            dent = 0.16 * math.exp(-(flat / 0.32) ** 2)
            v.co = (x * ribs * 1.08, (y * 0.80 - math.copysign(dent, y)), z * ribs * 1.08)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    vine = (0.33, 0.44, 0.16)
    return [solid((0, 0, 0), make, (0.95, 0.42, 0.06), PLAIN), tube([(0, 0.22, 0), (0.01, 0.38, 0), (0.05, 0.50, 0.02), (0.13, 0.56, 0.04)], 0.06, vine, BARK, [1.5, 0.9, 0.8, 0.95], 9),
        tube([(0.02, 0.36, 0.02)] + [(0.10 + i * 0.012, 0.36 + 0.05 * math.sin(i * 0.9), 0.10 + 0.05 * math.cos(i * 0.9) + i * 0.008) for i in range(26)], 0.012, vine, LEAF, spokes=8),
        plate((-0.20, 0.36, 0.10), [(0, -0.16), (0.10, -0.15), (0.17, -0.04), (0.10, 0.02), (0.13, 0.13), (0.0, 0.17), (-0.12, 0.12), (-0.10, 0.02), (-0.17, -0.05), (-0.09, -0.14)], 0.018, (0.30, 0.50, 0.17), LEAF, (-62, 20, 20), 0.006)]


def sickle():
    made = moved(handle(0.52, 0.055), (0, 0, 0)) + wrap((0, 0.26, 0), 0.066, 0.26, 7, LEATHER) + [turned((0, 0.50, 0), [(0, 0), (0.07, 0), (0.07, 0.07), (0, 0.07)], BRASS, METAL)]
    outer = [(0.02 + math.cos(a) * 0.52 + 0.30, 0.86 + math.sin(a) * 0.44) for a in np.linspace(math.radians(215), math.radians(20), 26)]
    inner = [(0.06 + math.cos(a) * 0.40 + 0.34, 0.80 + math.sin(a) * 0.36) for a in np.linspace(math.radians(28), math.radians(212), 24)]
    blade = outer + inner
    made += [plate((0, 0, 0), blade[::-1], 0.035, (0.62, 0.65, 0.70), METAL, bevel=0.010), plate((0, 0.60, 0), [(-0.05, -0.08), (0.05, -0.08), (0.05, 0.08), (-0.05, 0.06)], 0.06, DARK, METAL)] + bolt((0, 0.60, 0.03), 0.020)
    return moved(made, turn=(0, 0, 18))


def pan():
    made = [turned((0, 0, 0), [(0, 0), (0.36, 0), (0.44, 0.10), (0.455, 0.11), (0.455, 0.125), (0.43, 0.125), (0.35, 0.02), (0, 0.02)], (0.20, 0.20, 0.22), METAL, spokes=80), P((0.60, 0.13, 0), (0.36, 0.045, 0.08), (0.20, 0.20, 0.22), METAL, ROUND, (0, 0, 10)), P((0.88, 0.19, 0), (0.40, 0.075, 0.105), TIMBER, WOOD, ROUND, (0, 0, 10)),
        tube(arc((1.10, 0.23, 0), 0.035, 0, 360, 14, "xz"), 0.012, STEEL, METAL)]
    made += bolt((0.50, 0.14, 0.022), 0.018, (0, 0, 10)) + bolt((0.50, 0.14, -0.022), 0.018, (0, 0, 10))
    # 煎着一个蛋
    egg = [(math.cos(a) * (0.20 + 0.030 * math.sin(a * 3 + 1) + 0.02 * math.sin(a * 5)), math.sin(a) * (0.17 + 0.025 * math.cos(a * 4))) for a in np.linspace(0, math.tau, 40, endpoint=False)]
    made += [plate((-0.05, 0.030, 0.02), egg, 0.024, (0.95, 0.94, 0.90), SKIN, (-90, 0, 0), 0.010), P((-0.06, 0.045, 0.02), (0.15, 0.09, 0.15), (0.98, 0.66, 0.08), PLAIN, BALL)]
    return moved(made, turn=(0, 0, 0))


def dumbbell():
    made = [turned((0, 0, 0), [(0, -0.52), (0.045, -0.52), (0.045, -0.20), (0.055, -0.19), (0.055, 0.19), (0.045, 0.20), (0.045, 0.52), (0, 0.52)], STEEL, METAL), ]
    for i in range(18):
        made.append(turned((0, -0.17 + i * 0.02, 0), [(0.05, 0), (0.060, 0.005), (0.060, 0.010), (0.05, 0.015)], (0.50, 0.52, 0.55), METAL))
    for s in (-1, 1):
        for y, r, t in ((0.26, 0.30, 0.09), (0.35, 0.24, 0.08), (0.43, 0.17, 0.06)):
            made += [turned((0, s * y, 0), [(0, -t / 2), (r * 0.90, -t / 2), (r, -t / 2 + 0.015), (r, t / 2 - 0.015), (r * 0.90, t / 2), (r * 0.80, t / 2), (r * 0.76, t / 2 - 0.018), (r * 0.40, t / 2 - 0.018), (r * 0.36, t / 2), (0, t / 2)], (0.24, 0.25, 0.27), METAL)]
        made.append(turned((0, s * 0.475, 0), [(0.04, -0.018), (0.075, -0.018), (0.075, 0.018), (0.04, 0.018)], BRASS, METAL, spokes=8))
        made.append(turned((0, s * 0.215, 0), [(0.04, -0.012), (0.085, -0.012), (0.085, 0.012), (0.04, 0.012)], RED, PAINT))
    return moved(made, turn=(90, 0, 0))


def cactus():
    green = (0.30, 0.55, 0.26)
    made = [turned((0, 0, 0), [(0, 0), (0.20, 0), (0.26, 0.26), (0.29, 0.26), (0.30, 0.28), (0.30, 0.34), (0.28, 0.36), (0.25, 0.36), (0.24, 0.31), (0, 0.31)], (0.72, 0.36, 0.20), PLAIN), P((0, 0.32, 0), (0.46, 0.06, 0.46), (0.28, 0.19, 0.13), STONE, BALL)]
    def trunk(path, r, thick):
        def make():
            bm = bmesh.new()
            rows, spokes = [], 60
            line = [Vector(p) for p in path]
            for i, at in enumerate(line):
                ahead = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
                side = ahead.cross(Vector((0, 0, 1))).normalized()
                deep = side.cross(ahead)
                rows.append([bm.verts.new(at + (side * math.cos(math.tau * j / spokes) + deep * math.sin(math.tau * j / spokes)) * r * thick[i] * (0.84 + 0.16 * abs(math.cos(math.tau * j / spokes * 5)))) for j in range(spokes)])
            for a, b in zip(rows, rows[1:]):
                for j in range(spokes):
                    bm.faces.new((a[j], a[(j + 1) % spokes], b[(j + 1) % spokes], b[j]))
            bm.faces.new(rows[-1])
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            return bm
        needles = []
        for i in range(1, len(path) - 1, 1):
            for k in range(10):
                a = math.tau * k / 10
                at = Vector(path[i])
                ahead = (Vector(path[i + 1]) - Vector(path[i - 1])).normalized()
                side = ahead.cross(Vector((0, 0, 1))).normalized()
                out = side * math.cos(a) + side.cross(ahead) * math.sin(a)
                root = at + out * r * thick[i]
                for lift in (-0.5, 0.5):
                    needles.append(tube([root - out * 0.01, root + (out + ahead * lift) * 0.045], 0.005, CREAM, PLAIN, [1, 0.3], 5))
        return [solid((0, 0, 0), make, green, LEAF)] + needles
    up = [(0, 0.30 + i * 0.075, 0) for i in range(11)]
    made += trunk(up + [(0, 1.09, 0), (0, 1.11, 0)], 0.15, [0.85, 0.95, 1, 1, 1, 1, 1, 1, 0.98, 0.90, 0.72, 0.45, 0.10])
    made += trunk([(-0.10, 0.55, 0), (-0.22, 0.56, 0), (-0.28, 0.62, 0), (-0.30, 0.70, 0), (-0.30, 0.78, 0), (-0.30, 0.85, 0), (-0.30, 0.89, 0), (-0.30, 0.91, 0)], 0.085, [0.9, 1, 1, 1, 1, 0.85, 0.55, 0.12])
    made += trunk([(0.10, 0.72, 0), (0.20, 0.73, 0), (0.26, 0.79, 0), (0.27, 0.87, 0), (0.27, 0.95, 0), (0.27, 1.0, 0), (0.27, 1.02, 0)], 0.075, [0.9, 1, 1, 1, 0.85, 0.55, 0.12])
    for i in range(8):
        made += moved([plate((0, 0.07, 0), [(0, -0.07), (0.035, 0.0), (0.02, 0.06), (0, 0.075), (-0.02, 0.06), (-0.035, 0.0)], 0.010, (0.95, 0.36, 0.55), LEAF, bevel=0)], (0, 1.10, 0), (50, i * 45, 0))
    made.append(P((0, 1.12, 0), (0.07, 0.05, 0.07), YELLOW, PLAIN, BALL))
    return moved(made, turn=(0, 62, 0))


def globe():
    made = [P((0, 0.62, 0), (0.72, 0.72, 0.72), (0.18, 0.46, 0.72), PLAIN, BALL)]
    # 大陆是贴在球面上的不规则块
    lands = [((20, 30), 0.30, 1), ((-15, 45), 0.22, 2), ((35, 95), 0.34, 3), ((-25, 110), 0.20, 4), ((50, -20), 0.22, 5), ((5, -40), 0.24, 6), ((-40, 80), 0.12, 7), ((10, 75), 0.14, 8), ((60, 60), 0.18, 9), ((-20, 0), 0.10, 10)]
    for (lat, lon), r, seed in lands:
        def make(lat=lat, lon=lon, r=r, seed=seed):
            bm = bmesh.new()
            spin = Matrix.Rotation(math.radians(lon), 3, "Y") @ Matrix.Rotation(math.radians(-lat), 3, "X")
            rows = []
            for ring in range(1, 7):
                rows.append([bm.verts.new(spin @ (Vector((math.cos(a) * k, math.sin(a) * k, 1.0)).normalized() * (0.367 if ring < 6 else 0.358))) for a in np.linspace(0, math.tau, 40, endpoint=False)
                    for k in [r * ring / 6 * 2.2 * (0.72 + 0.20 * math.sin(a * 3 + seed) + 0.13 * math.sin(a * 5 + seed * 2) + 0.08 * math.sin(a * 9 + seed))]])
            for a, b in zip(rows, rows[1:]):
                for j in range(40):
                    bm.faces.new((a[j], a[(j + 1) % 40], b[(j + 1) % 40], b[j]))
            bm.faces.new(rows[0])
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            return bm
        made.append(solid((0, 0.62, 0), make, (0.36, 0.56, 0.24) if seed % 3 else (0.80, 0.64, 0.36), PLAIN))
    ring = [(0.44 * math.cos(a) * math.sin(0.4) * 0 + math.sin(a) * 0.43, 0.62 + math.cos(a) * 0.43, 0) for a in np.linspace(math.radians(-15), math.radians(195), 40)]
    made += [tube(ring, 0.022, BRASS, METAL), turned((0, 0, 0), [(0, 0), (0.26, 0), (0.27, 0.02), (0.25, 0.05), (0.14, 0.08), (0.05, 0.12), (0.04, 0.20), (0, 0.20)], DARK_TIMBER, WOOD)]
    for s in (-1, 1):
        a = math.radians(-15 if s > 0 else 165)
        made.append(P((math.sin(a) * 0.40, 0.62 + math.cos(a) * 0.40, 0), (0.05, 0.05, 0.05), BRASS, METAL, BALL))
    return moved(made, turn=(0, 62, 0))


def bush():
    green = (0.42, 0.50, 0.16)
    def clump(at, size, color, count):
        half = np.array(size) / 2
        cloud = [[x * half[0], y * half[1], z * half[2]] for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if abs(x) + abs(y) + abs(z) < 2]
        return {"at": list(at), "cloud": cloud, "color": color, "kind": LEAF, "turn": _spin((0, 0, 0)), "leaves": (size, count, 0.17)}
    return [clump((-0.30, 0.30, 0.05), (0.72, 0.62, 0.66), green, 170), clump((0.30, 0.27, 0.08), (0.68, 0.56, 0.62), (0.36, 0.46, 0.14), 160), clump((0.02, 0.50, -0.12), (0.70, 0.64, 0.62), (0.48, 0.55, 0.18), 170), clump((0.0, 0.20, 0.34), (0.50, 0.40, 0.44), (0.50, 0.56, 0.20), 110)] \
        + [P((x, y, z), (0.055, 0.055, 0.055), RED, PLAIN, BALL) for x, y, z in ((-0.20, 0.42, 0.40), (0.24, 0.40, 0.42), (0.05, 0.28, 0.58), (-0.45, 0.45, 0.32), (0.45, 0.30, 0.40), (0.02, 0.70, 0.20))]


def tree():
    def clump(at, size, color, count):
        part = bush()[0]
        return dict(part, at=list(at), color=color, leaves=(size, count, 0.13), cloud=(np.array(part["cloud"]) / 0.33 * np.array(size) / 2).tolist())
    bark = (0.42, 0.30, 0.20)
    return [tube([(0, 0, 0), (0.02, 0.30, 0), (-0.02, 0.60, 0.02), (0.02, 0.95, 0), (0, 1.25, 0)], 0.10, bark, BARK, [1.5, 1.0, 0.9, 0.7, 0.4], 20), tube([(-0.01, 0.62, 0), (-0.18, 0.80, 0.05), (-0.32, 0.96, 0.08)], 0.05, bark, BARK, [1, 0.8, 0.5]), tube([(0, 0.72, 0), (0.18, 0.88, 0.04), (0.32, 1.02, 0.02)], 0.05, bark, BARK, [1, 0.8, 0.5]),
        clump((-0.34, 1.02, 0.08), (0.62, 0.50, 0.56), (0.46, 0.52, 0.17), 170), clump((0.36, 1.08, 0.04), (0.60, 0.50, 0.56), (0.40, 0.48, 0.15), 170), clump((0.02, 1.40, -0.02), (0.72, 0.62, 0.66), (0.52, 0.58, 0.20), 220), clump((0.02, 1.08, 0.24), (0.52, 0.42, 0.42), (0.55, 0.60, 0.22), 130), tube([(0.05, 0.03, 0.02), (0.18, 0.0, 0.10)], 0.05, bark, BARK, [1, 0.3]), tube([(-0.05, 0.03, 0.02), (-0.18, 0.0, 0.08)], 0.05, bark, BARK, [1, 0.3])]


def knife():
    blade = [(-0.10, 0), (0.12, 0), (0.13, 0.62), (0.10, 0.76), (0.0, 0.88), (-0.10, 0.92)]
    return moved([plate((0, 0.36, 0), blade, 0.035, (0.68, 0.71, 0.76), METAL, bevel=0.010), plate((0.108, 0.40, 0), [(-0.03, 0), (0.028, 0), (0.030, 0.56), (0.0, 0.70), (-0.04, 0.68)], 0.018, (0.92, 0.94, 0.98), METAL, bevel=0.004), P((0, 0.335, 0), (0.26, 0.055, 0.09), DARK, METAL, plain=True),
        P((0, 0.15, 0), (0.12, 0.34, 0.085), DARK_TIMBER, WOOD, ROUND), P((0, -0.03, 0), (0.14, 0.06, 0.10), DARK, METAL, ROUND)] + [turned((0, y, 0.036), [(0, 0), (0.022, 0), (0.018, 0.014), (0, 0.016)], BRASS, METAL, (90, 0, 0), 20) for y in (0.05, 0.15, 0.25)], turn=(0, 0, -40))


def engine():
    made = [P((0, 0.28, 0), (0.82, 0.44, 0.50), (0.34, 0.35, 0.38), METAL, plain=True), P((0, 0.03, 0), (0.70, 0.12, 0.40), (0.22, 0.22, 0.24), METAL, ROUND), P((0, 0.54, 0), (0.86, 0.10, 0.54), (0.44, 0.45, 0.48), METAL, plain=True), P((0, 0.65, 0), (0.78, 0.14, 0.34), RED, PAINT, ROUND)]
    for i in range(4):
        x = -0.285 + i * 0.19
        made += [turned((x, 0.72, 0), [(0, 0), (0.045, 0), (0.045, 0.05), (0.03, 0.06), (0.03, 0.10), (0, 0.10)], BLACK, RUBBER, spokes=20), tube([(x, 0.80, 0), (x + 0.02, 0.88, -0.06), (x + 0.10, 0.86, -0.22), (0.36, 0.74, -0.30)], 0.018, YELLOW, RUBBER),
            tube([(x, 0.42, 0.25), (x, 0.42, 0.34), (x, 0.36, 0.40), (x * 0.8, 0.26, 0.42), (x * 0.5, 0.16, 0.42)], 0.045, (0.62, 0.34, 0.20), METAL)] + bolt((x + 0.095, 0.54, 0.272), 0.022)
    made += [tube([(-0.20, 0.15, 0.42), (0.20, 0.14, 0.42), (0.52, 0.10, 0.42)], 0.065, (0.62, 0.34, 0.20), METAL)]
    # 皮带轮、皮带和风扇在 -X 那头
    for y, z, r in ((0.18, 0.0, 0.15), (0.48, 0.12, 0.10), (0.46, -0.16, 0.08)):
        made.append(turned((-0.47, y, z), [(0, -0.05), (r, -0.05), (r, -0.03), (r * 0.86, 0), (r, 0.03), (r, 0.05), (r * 0.7, 0.05), (r * 0.65, 0.03), (0, 0.03)], STEEL, METAL, (0, 0, 90)))
    made.append(tube([(-0.47, 0.03, 0.02), (-0.47, 0.12, 0.14), (-0.47, 0.48, 0.23), (-0.47, 0.585, 0.12), (-0.47, 0.545, -0.17), (-0.47, 0.42, -0.24), (-0.47, 0.12, -0.13), (-0.47, 0.03, 0.02), (-0.47, 0.08, 0.10)], 0.022, BLACK, RUBBER))
    return made


def battery():
    navy = (0.12, 0.18, 0.36)
    made = [P((0, 0.28, 0), (0.94, 0.52, 0.50), navy, PLAIN, plain=True), P((0, 0.57, 0), (0.98, 0.09, 0.54), (0.09, 0.09, 0.11), PLAIN, plain=True), P((0, 0.28, 0.253), (0.78, 0.36, 0.012), YELLOW, PRINT, plain=True), P((0, 0.28, 0.257), (0.72, 0.30, 0.012), (0.10, 0.11, 0.14), PRINT, plain=True),
        plate((0, 0.28, 0.268), [(0.05, 0.13), (-0.09, -0.02), (-0.015, -0.02), (-0.05, -0.13), (0.09, 0.03), (0.015, 0.03)], 0.014, YELLOW, PRINT, bevel=0)]
    for x, color in ((-0.30, RED), (0.30, (0.15, 0.30, 0.62))):
        made += [P((x, 0.63, 0), (0.17, 0.04, 0.17), color, PLAIN, ROD), turned((x, 0.62, 0), [(0, 0), (0.055, 0), (0.048, 0.13), (0, 0.13)], (0.72, 0.72, 0.74), METAL), P((x, 0.70, 0.02), (0.15, 0.06, 0.16), BRASS, METAL, ROUND)] + bolt((x, 0.71, 0.105), 0.026)
        s = 1 if x > 0 else -1
        made.append(tube([(x, 0.70, -0.04), (x + s * 0.02, 0.80, -0.14), (x + s * 0.12, 0.84, -0.20), (x + s * 0.26, 0.62, -0.20), (x + s * 0.27, 0.36, -0.16)], 0.036, color, RUBBER))
    for x in (-0.12, 0, 0.12):
        made += [turned((x, 0.615, 0.0), [(0, 0), (0.045, 0), (0.045, 0.03), (0, 0.03)], (0.20, 0.20, 0.23), PLAIN, spokes=12), P((x, 0.648, 0), (0.06, 0.012, 0.014), BLACK, RUBBER, plain=True)]
    for s in (-1, 1):
        made += [plate((-0.30 * s if s > 0 else 0.30, 0.37, 0.268), cross(0.035, 0.010) if s > 0 else [(-0.035, -0.010), (0.035, -0.010), (0.035, 0.010), (-0.035, 0.010)], 0.012, YELLOW, PRINT, bevel=0)]
        for y in (0.12, 0.20, 0.28, 0.36, 0.44):
            made.append(P((0.47 * s, y, 0), (0.022, 0.03, 0.40), navy, PLAIN, plain=True))
    return made


def glove():
    red = (0.82, 0.12, 0.09)
    made = [P((0, 0.12, 0.10), (0.66, 0.58, 0.72), red, CLOTH, BALL), P((0, 0.20, 0.22), (0.62, 0.50, 0.50), red, CLOTH, BALL), P((0, 0.02, -0.10), (0.52, 0.46, 0.50), red, CLOTH, BALL), bone((0.24, 0.0, -0.10), (0.30, 0.06, 0.26), 0.12, 0.125, red, CLOTH),
        turned((0, 0.02, -0.40), [(0, -0.20), (0.20, -0.20), (0.235, -0.18), (0.225, 0.0), (0.21, 0.10), (0.20, 0.22), (0, 0.22)], (0.72, 0.10, 0.08), CLOTH, (90, 0, 0)), turned((0, 0.02, -0.42), [(0.20, -0.075), (0.243, -0.07), (0.240, 0.07), (0.20, 0.075)], WHITE, CLOTH, (90, 0, 0)),
        turned((0, 0.02, -0.60), [(0.15, -0.02), (0.225, -0.025), (0.245, 0), (0.225, 0.025), (0.15, 0.02)], (0.93, 0.90, 0.84), CLOTH, (90, 0, 0)), turned((0, 0.02, -0.60), [(0, 0.012), (0.17, 0.012)], BLACK, RUBBER, (90, 0, 0)), P((0.232, 0.05, -0.42), (0.03, 0.10, 0.11), RED, PLAIN, ROUND)]
    seam = [(-0.05, 0.37, -0.12), (-0.05, 0.435, 0.05), (-0.05, 0.455, 0.24), (-0.05, 0.36, 0.42)]
    return made + [tube(seam, 0.012, (0.45, 0.05, 0.04), CLOTH)] + stitches([(x + 0.035, y, z) for x, y, z in seam]) + stitches([(x - 0.035, y, z) for x, y, z in seam])


def saw_blade():
    outline = []
    for i in range(28):
        for part, r in ((0.0, 0.50), (0.12, 0.435), (0.62, 0.455)):
            a = math.tau * (i + part) / 28
            outline.append((math.cos(a) * r, math.sin(a) * r))
    made = [plate((0, 0, 0), outline, 0.030, (0.70, 0.72, 0.76), METAL, bevel=0.005), turned((0, 0, 0), [(0, -0.03), (0.15, -0.03), (0.15, 0.022), (0.14, 0.03), (0, 0.03)], RED, PAINT, (90, 0, 0)), turned((0, 0, 0), [(0, 0.03), (0.07, 0.03), (0.07, 0.036), (0, 0.036)], BLACK, RUBBER, (90, 0, 0))]
    made += [tube(arc((0, 0, 0.016), 0.36, a, a + 48, 14), 0.008, BLACK, RUBBER) for a in range(0, 360, 90)] + [turned((0, 0, 0), [(0.27, 0.014), (0.27, 0.020), (0.285, 0.020), (0.285, 0.014)], (0.45, 0.46, 0.50), METAL, (90, 0, 0))]
    for i in range(5):
        a = math.tau * i / 5
        made.append(turned((math.cos(a) * 0.21, math.sin(a) * 0.21, 0), [(0, 0.012), (0.025, 0.012), (0.025, 0.017), (0, 0.017)], BLACK, RUBBER, (90, 0, 0), 20))
    return made


def keyboard():
    made = [P((0, 0, 0), (1.30, 0.07, 0.48), (0.82, 0.80, 0.74), PLAIN, ROUND), P((0, 0.028, 0), (1.22, 0.03, 0.41), (0.16, 0.16, 0.18), PLAIN, plain=True)]
    rows = [[1] * 14, [1.5] + [1] * 11 + [1.5], [1.8] + [1] * 10 + [2.2], [2.3] + [1] * 9 + [2.7], [1.4, 1.4, 1.4, 5.6, 1.4, 1.4, 1.4]]
    for j, row in enumerate(rows):
        x, unit = -0.59, 1.18 / 14
        for i, wide in enumerate(row):
            missing = (j, i) in ((1, 4), (3, 7))
            color = RED if (j, i) == (0, 0) else ORANGE if (j, i) == (2, 11) else (0.70, 0.68, 0.62) if i in (0, len(row) - 1) else CREAM
            if not missing:
                made.append(P((x + wide * unit / 2, 0.062 + 0.004 * ((i * 7 + j) % 3), -0.16 + j * 0.08), (wide * unit - 0.012, 0.045, 0.066), color, PLAIN))
                if j < 4 and 0 < i < len(row) - 1:
                    made.append(P((x + wide * unit * 0.42, 0.0875 + 0.004 * ((i * 7 + j) % 3), -0.168 + j * 0.08), (0.022, 0.004, 0.026), (0.25, 0.25, 0.27), PRINT, plain=True))
            x += wide * unit
    return made + [tube([(0.35, 0.0, -0.22), (0.37, 0.02, -0.36), (0.20, 0.0, -0.44), (-0.10, 0.0, -0.40), (-0.22, 0.0, -0.50)], 0.018, BLACK, RUBBER)]


def bricks():
    made = []
    for at, spin, color in (((-0.02, 0, 0.16), 6, (0.62, 0.30, 0.21)), ((0.03, 0, -0.17), -3, (0.55, 0.25, 0.18)), ((0.0, 0.215, -0.01), 24, (0.68, 0.34, 0.24))):
        one = [P((0, 0, 0), (0.84, 0.19, 0.30), color, BRICK, plain=True)]
        for i in range(3):
            one += [turned((-0.24 + i * 0.24, 0.097, 0), [(0, 0), (0.066, 0), (0.070, -0.004)], (0.10, 0.05, 0.04), RUBBER, spokes=24)]
        one.append(P((0.18, -0.02, 0.151), (0.34, 0.10, 0.02), (0.66, 0.62, 0.56), STONE, BALL))
        made += moved(one, at, (0, spin, 0))
    return made


def steering():
    made = [tube(arc((0, 0, 0), 0.46, 0, 366, 72), 0.050, (0.13, 0.13, 0.15), RUBBER, spokes=20), turned((0, 0, -0.02), [(0, -0.06), (0.15, -0.06), (0.16, 0.0), (0.12, 0.05), (0, 0.06)], DARK, METAL, (90, 0, 0)), turned((0, 0, -0.02), [(0, 0.05), (0.085, 0.05), (0.08, 0.07), (0, 0.075)], RED, PLAIN, (90, 0, 0))]
    for a in (0, 180, 270):
        made += moved([plate((0.28, 0, -0.02), [(-0.16, -0.055), (0.16, -0.035), (0.16, 0.035), (-0.16, 0.055)], 0.03, STEEL, METAL, bevel=0.008), turned((0.23, 0, 0), [(0, 0), (0.022, 0), (0.022, 0.004), (0, 0.004)], BLACK, RUBBER, (90, 0, 0), 20), turned((0.32, 0, 0), [(0, 0), (0.018, 0), (0.018, 0.004), (0, 0.004)], BLACK, RUBBER, (90, 0, 0), 20)], turn=(0, 0, a))
    for a in (70, 110, 200, 340):
        made.append(tube(arc((0, 0, 0), 0.46, a - 9, a + 9, 10), 0.056, LEATHER, CLOTH, spokes=20))
    return made


def spring():
    steel = (0.90, 0.68, 0.16)
    return [tube(helix((0, -0.40, 0), 0.24, 0.115, 7, 240), 0.036, steel, PAINT, spokes=18), turned((0, 0, 0), [(0, -0.52), (0.055, -0.52), (0.055, 0.10), (0, 0.10)], STEEL, METAL), turned((0, 0, 0), [(0, 0.05), (0.13, 0.05), (0.14, 0.07), (0.14, 0.46), (0, 0.46)], DARK, METAL)] + \
        [turned((0, y, 0), [(0, -0.03), (0.28, -0.03), (0.30, -0.015), (0.30, 0.015), (0.28, 0.03), (0, 0.03)], STEEL, METAL) for y in (-0.44, 0.44)] + [turned((0, y, 0), [(0.035, -0.05), (0.09, -0.05), (0.10, -0.03), (0.10, 0.03), (0.09, 0.05), (0.035, 0.05), (0.035, -0.05)], STEEL, METAL, (90, 0, 0)) for y in (-0.58, 0.56)]


def headlight():
    made = [turned((0, 0, 0), [(0, -0.42), (0.10, -0.42), (0.14, -0.34), (0.30, -0.20), (0.40, 0.0), (0.42, 0.06), (0, 0.06)], (0.20, 0.21, 0.24), PAINT, (90, 0, 0)), turned((0, 0, 0), [(0.36, 0.04), (0.45, 0.05), (0.47, 0.08), (0.46, 0.13), (0.42, 0.15), (0.385, 0.12), (0.36, 0.04)], (0.82, 0.83, 0.86), METAL, (90, 0, 0)),
        turned((0, 0, 0), [(0, 0.10), (0.20, 0.105), (0.39, 0.075)], (1.0, 0.84, 0.50), GLOW, (90, 0, 0))]
    for i in range(-3, 4):
        x = i * 0.10
        h = math.sqrt(max(0, 0.375 ** 2 - x * x))
        made.append(tube([(x, -h, 0.105 - 0.03 * (abs(h) / 0.38)), (x, 0, 0.125), (x, h, 0.105 - 0.03 * (abs(h) / 0.38))], 0.008, (0.96, 0.72, 0.36), GLOW, spokes=6))
    made += [turned((0, 0, 0), [(0, 0.11), (0.09, 0.11), (0.06, 0.15), (0, 0.16)], STEEL, METAL, (90, 0, 0)), tube([(0, 0, -0.40), (0.02, -0.06, -0.54), (0.12, -0.20, -0.56), (0.24, -0.30, -0.50)], 0.022, RED, RUBBER), tube([(0.02, 0, -0.40), (0.06, -0.02, -0.52), (0.18, -0.14, -0.56), (0.30, -0.26, -0.50)], 0.022, BLACK, RUBBER), P((0, -0.44, -0.04), (0.14, 0.18, 0.10), DARK, METAL, plain=True)]
    for a in (45, 135, 225, 315):
        made += bolt((math.cos(math.radians(a)) * 0.435, math.sin(math.radians(a)) * 0.435, 0.145), 0.022)
    return made


def nails():
    made = []
    def nail(at, turn, long, color, bent=0.0):
        path = [(math.sin(i / 8 * 1.6) * bent * (i / 8) ** 2, -long * i / 8, 0) for i in range(9)]
        return moved([tube(path, 0.032, color, METAL, [1] * 7 + [0.75, 0.05], 12), turned((0, 0, 0), [(0, 0), (0.075, 0), (0.08, 0.012), (0.075, 0.03), (0, 0.034)], color, METAL, spokes=24), tube([(0, -0.02, 0), (0, -0.05, 0)], 0.038, color, METAL, spokes=12)], at, turn)
    rusty = (0.58, 0.32, 0.20)
    made += nail((-0.45, 0.45, 0), (0, 0, 42), 1.05, STEEL) + nail((0.40, 0.48, 0.08), (0, 0, -36), 0.98, rusty, 0.22) + nail((-0.05, 0.52, 0.16), (0, 0, 6), 0.95, STEEL) + nail((-0.50, -0.02, 0.20), (0, 0, 76), 0.80, rusty) + nail((0.55, 0.12, 0.14), (0, 0, -64), 0.86, STEEL)
    return made


def umbrella():
    purple = (0.46, 0.26, 0.62)

    def make():
        bm = bmesh.new()
        rows = []
        for k in range(24):
            y = k / 23
            r = 0.028 + 0.105 * math.sin(math.pi * min(1.0, y * 0.98 + 0.02) ** 0.75) * (1 - 0.35 * y)
            rows.append([bm.verts.new((math.cos(a) * r * (0.80 + 0.30 * abs(((a * 8 / math.tau + y * 1.6) % 1) - 0.1)), y * 0.92, math.sin(a) * r * (0.80 + 0.30 * abs(((a * 8 / math.tau + y * 1.6) % 1) - 0.1)))) for a in np.linspace(0, math.tau, 80, endpoint=False)])
        for a, b in zip(rows, rows[1:]):
            for j in range(80):
                bm.faces.new((a[j], a[(j + 1) % 80], b[(j + 1) % 80], b[j]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    made = [solid((0, 0, 0), make, purple, CLOTH), turned((0, 0, 0), [(0, -0.18), (0.008, -0.17), (0.022, 0.02), (0, 0.03)], STEEL, METAL), turned((0, 0, 0), [(0, 0.88), (0.018, 0.88), (0.018, 1.24), (0, 1.24)], STEEL, METAL), tube([(0, 1.18, 0), (0, 1.32, 0)] + [(0.09 - math.cos(a) * 0.09, 1.36 + math.sin(a) * 0.09, 0) for a in np.linspace(0, math.pi, 12)] + [(0.18, 1.31, 0)], 0.036, TIMBER, WOOD),
        turned((0, 0.40, 0), [(0.11, -0.025), (0.142, -0.02), (0.142, 0.02), (0.11, 0.025)], (0.30, 0.15, 0.42), CLOTH), P((0.0, 0.40, 0.142), (0.045, 0.045, 0.02), BRASS, METAL, BALL)]
    return moved(made, turn=(0, 0, -42))


def shard():
    outline = [(-0.10, -0.62), (0.05, -0.30), (0.20, 0.10), (0.26, 0.38), (0.10, 0.52), (-0.05, 0.46), (-0.20, 0.55), (-0.26, 0.20), (-0.16, -0.10), (-0.20, -0.30)]
    made = [plate((0, 0, 0), outline, 0.055, (0.45, 0.78, 0.90), GEM, bevel=0.024), P((0.0, 0.42, 0), (0.56, 0.30, 0.10), CREAM, CLOTH, SOFT, (0, 0, 6))]
    for i in range(5):
        made.append(P((0.0, 0.32 + i * 0.055, 0), (0.55 - 0.015 * abs(i - 2), 0.060, 0.135), CREAM if i % 2 else (0.76, 0.68, 0.52), CLOTH, SOFT, (0, 0, 9 - i * 4)))
    made += [plate((0.36, -0.40, 0.08), [(-0.10, -0.08), (0.12, -0.05), (0.02, 0.13)], 0.04, (0.45, 0.78, 0.90), GEM, (0, 20, 10), 0.012), plate((-0.40, -0.45, 0.05), [(-0.07, -0.06), (0.08, -0.02), (-0.02, 0.09)], 0.04, (0.45, 0.78, 0.90), GEM, (0, -20, 30), 0.012)]
    return moved(made, turn=(0, 0, -24))


def basin():
    made = [P((0, 0, 0), (1.0, 0.24, 0.70), WHITE, PLAIN, ROUND), P((0, 0.10, 0.04), (0.78, 0.10, 0.48), (0.62, 0.66, 0.68), PLAIN, SOFT), P((0, 0.145, 0.04), (0.70, 0.02, 0.40), (0.32, 0.52, 0.60), GLASS, SOFT), P((0, 0.105, 0), (1.04, 0.05, 0.74), WHITE, PLAIN, ROUND)]
    made = [made[0], made[3], P((0, 0.128, 0.05), (0.80, 0.03, 0.48), (0.42, 0.47, 0.50), PLAIN, SOFT), P((0, 0.137, 0.05), (0.72, 0.03, 0.41), (0.22, 0.42, 0.50), GLASS, SOFT), turned((0, 0.150, 0.06), [(0, 0), (0.05, 0), (0.055, 0.005), (0.05, 0.012), (0, 0.004)], STEEL, METAL, spokes=24),
        tube([(0, 0.12, -0.28), (0, 0.38, -0.28), (0, 0.45, -0.22), (0, 0.45, -0.08), (0, 0.38, -0.03)], 0.035, STEEL, METAL), turned((0, 0.12, -0.28), [(0, 0), (0.07, 0), (0.06, 0.03), (0, 0.03)], STEEL, METAL)]
    for x, color in ((-0.22, RED), (0.22, BLUE)):
        made += [turned((x, 0.12, -0.28), [(0, 0), (0.05, 0), (0.035, 0.03), (0.03, 0.10), (0, 0.10)], STEEL, METAL), P((x, 0.24, -0.28), (0.17, 0.035, 0.04), STEEL, METAL, ROUND), P((x, 0.24, -0.28), (0.04, 0.035, 0.17), STEEL, METAL, ROUND), P((x, 0.262, -0.28), (0.04, 0.016, 0.04), color, PLAIN, ROD)]
    return made


def seat():
    ring = [(math.cos(a) * 0.36, math.sin(a) * 0.46 - 0.03) for a in np.linspace(math.radians(-50), math.radians(230), 40)]
    path = [(x, 0, -y) for x, y in ring]
    made = [tube(path, 0.085, WHITE, PLAIN, spokes=20), P((0, 0.0, 0.36), (0.50, 0.10, 0.12), WHITE, PLAIN, ROUND)]
    for x in (-0.16, 0.16):
        made += [P((x, 0.03, 0.42), (0.09, 0.10, 0.12), STEEL, METAL, ROUND)] + bolt((x, 0.085, 0.42), 0.026, (0, 0, 0))
    for a in (20, 160):
        made.append(P((math.cos(math.radians(a)) * 0.36, -0.08, -math.sin(math.radians(a)) * 0.46), (0.08, 0.05, 0.12), DARK, RUBBER, ROUND))
    return [dict(p) for p in moved(made)]


def solar():
    made = [P((0, 0, 0), (1.50, 0.06, 1.0), STEEL, METAL, plain=True)]
    for i in range(6):
        for j in range(4):
            x, z = -0.60 + i * 0.24, -0.36 + j * 0.24
            made.append(plate((x, 0.036, z), [(-0.10, -0.112), (0.10, -0.112), (0.112, -0.10), (0.112, 0.10), (0.10, 0.112), (-0.10, 0.112), (-0.112, 0.10), (-0.112, -0.10)], 0.014, (0.08, 0.17, 0.46), GLASS, (-90, 0, 0), 0.003))
            for k in (-0.045, 0.045):
                made.append(P((x + k, 0.045, z), (0.007, 0.004, 0.22), (0.75, 0.78, 0.84), METAL, plain=True))
    for x in (-0.55, 0.55):
        made += [P((x, -0.10, 0.40), (0.05, 0.16, 0.05), DARK, METAL, plain=True), P((x, -0.10, -0.40), (0.05, 0.16, 0.05), DARK, METAL, plain=True), P((x, -0.18, 0), (0.07, 0.04, 1.0), DARK, METAL, plain=True)]
    return made


def book(size, color, at, spin):
    x, y, z = size
    made = [P((0.012, 0, 0), (x - 0.04, y - 0.05, z - 0.05), (0.90, 0.84, 0.70), PRINT, plain=True), P((0, y / 2 - 0.012, 0), (x, 0.024, z), color, CLOTH, ROUND), P((0, -y / 2 + 0.012, 0), (x, 0.024, z), color, CLOTH, ROUND), P((-x / 2 + 0.012, 0, 0), (0.030, y, z), color, CLOTH, ROUND)]
    for i in range(5):
        made.append(P((0.014, -y / 2 + 0.035 + i * (y - 0.07) / 4, 0), (x - 0.036, 0.004, z - 0.046), (0.62, 0.54, 0.42), PRINT, plain=True))
    made += [P((-x / 2 - 0.004, 0, k * z * 0.33), (0.022, y * 0.9, 0.03), BRASS, METAL, plain=True) for k in (-1, 1)] + [P((0, y / 2 + 0.001, 0), (x * 0.55, 0.006, z * 0.42), BRASS, METAL, plain=True), P((0, y / 2 + 0.004, 0), (x * 0.50, 0.006, z * 0.38), color, CLOTH, plain=True)]
    return moved(made, at, (0, spin, 0))


def books():
    made = book((0.72, 0.16, 0.92), CLOTH_RED, (0, 0.08, 0), 4) + book((0.66, 0.13, 0.86), BLUE, (0.02, 0.225, 0), -7) + book((0.62, 0.15, 0.80), YELLOW, (-0.02, 0.365, 0.02), 10) + book((0.56, 0.12, 0.74), (0.24, 0.48, 0.24), (0.01, 0.50, 0), -12)
    made += [P((0.30, 0.375, 0.30), (0.20, 0.008, 0.05), RED, CLOTH, plain=True, turn=(0, 10, -8))]
    # 书上搁着一副眼镜
    for z in (-0.10, 0.10):
        made.append(tube(arc((0.10, 0.572, z), 0.075, 0, 360, 24, "xz"), 0.012, BLACK, PLAIN))
        made.append(tube([(0.10, 0.572, z * 1.75), (-0.10, 0.575, z * 1.7), (-0.22, 0.572, z * 1.5)], 0.010, BLACK, PLAIN))
    made.append(tube([(0.10, 0.575, -0.03), (0.10, 0.590, 0), (0.10, 0.575, 0.03)], 0.010, BLACK, PLAIN))
    return made


def bucket():
    grey = (0.62, 0.65, 0.68)
    made = [turned((0, 0, 0), [(0, 0.02), (0.27, 0.02), (0.27, 0), (0.29, 0), (0.30, 0.03), (0.325, 0.22), (0.335, 0.225), (0.337, 0.25), (0.33, 0.255), (0.36, 0.52), (0.372, 0.525), (0.374, 0.55), (0.366, 0.555), (0.38, 0.70), (0.40, 0.705), (0.405, 0.72), (0.395, 0.735), (0.37, 0.73), (0.285, 0.05), (0, 0.05)], grey, METAL, spokes=80),
        turned((0, 0, 0), [(0, 0.46), (0.345, 0.46)], (0.20, 0.42, 0.52), GLASS), tube([(math.cos(a) * 0.40, 0.68 - 0.26 * abs(math.sin(a)) + 0.0, math.sin(a) * 0.44) for a in np.linspace(0, math.pi, 30)], 0.014, DARK, METAL)]
    for x in (-1, 1):
        made += [P((x * 0.395, 0.66, 0), (0.03, 0.12, 0.13), grey, METAL, ROUND)] + bolt((x * 0.41, 0.66, 0), 0.026, (0, 0, -90 * x))
    return made + [tube([(math.cos(a) * 0.402, 0.68 - 0.262 * math.sin(a), math.sin(a) * 0.442) for a in np.linspace(1.25, 1.89, 10)], 0.034, TIMBER, WOOD)]


def coil():
    made = [turned((0, 0, 0), [(0, -0.46), (0.26, -0.46), (0.28, -0.44), (0.28, -0.38), (0.26, -0.36), (0, -0.36)], DARK, METAL), turned((0, 0, 0), [(0, -0.36), (0.13, -0.36), (0.13, 0.20), (0, 0.20)], BLACK, PLAIN), tube(helix((0, -0.33, 0), 0.155, 0.044, 12, 320), 0.022, COPPER, METAL, spokes=10),
        turned((0, 0, 0), [(0, 0.20), (0.22, 0.20), (0.24, 0.22), (0.24, 0.25), (0.10, 0.28), (0.07, 0.34), (0, 0.34)], STEEL, METAL), P((0, 0.47, 0), (0.34, 0.34, 0.34), (0.35, 0.85, 1.0), GLOW, BALL)]
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        path = [(math.cos(a + k * 0.16 * (-1) ** k) * (0.17 + k * 0.045), 0.52 + 0.05 * k + 0.04 * (-1) ** k, math.sin(a + k * 0.16 * (-1) ** k) * (0.17 + k * 0.045)) for k in range(6)]
        made.append(tube(path, 0.013, (0.55, 0.92, 1.0), GLOW, [1, 1, 0.9, 0.8, 0.6, 0.2], 6))
        made.append(tube([(math.cos(a) * 0.23, -0.40, math.sin(a) * 0.23), (math.cos(a) * 0.23, 0.22, math.sin(a) * 0.23)], 0.016, BRASS, METAL))
    return made


def duck():
    yellow, beak = (0.98, 0.78, 0.12), (0.95, 0.42, 0.08)
    made = [P((0, 0.22, 0), (0.62, 0.44, 0.80), yellow, PLAIN, ROUND), P((0, 0.24, 0), (0.66, 0.42, 0.82), yellow, PLAIN, BALL), P((0, 0.62, 0.20), (0.44, 0.42, 0.42), yellow, PLAIN, BALL), P((0, 0.44, 0.17), (0.34, 0.24, 0.32), yellow, PLAIN, BALL), P((0, 0.40, -0.40), (0.24, 0.13, 0.26), yellow, PLAIN, BALL, (38, 0, 0)),
        P((0, 0.615, 0.42), (0.24, 0.055, 0.20), beak, PLAIN, BALL, (-10, 0, 0)), P((0, 0.565, 0.41), (0.21, 0.05, 0.16), (0.80, 0.30, 0.05), PLAIN, BALL, (8, 0, 0))]
    made[0:1] = []
    for s in (-1, 1):
        made += [P((s * 0.30, 0.28, -0.04), (0.12, 0.26, 0.44), yellow, PLAIN, BALL, (-14, s * 8, 0)), P((s * 0.335, 0.25, -0.12), (0.08, 0.16, 0.32), (0.93, 0.68, 0.08), PLAIN, BALL, (-18, s * 8, 0)), P((s * 0.155, 0.67, 0.355), (0.085, 0.10, 0.05), WHITE, PLAIN, BALL, (0, s * 32, 0)), P((s * 0.165, 0.67, 0.378), (0.055, 0.068, 0.035), BLACK, RUBBER, BALL, (0, s * 32, 0)), P((s * 0.160, 0.69, 0.398), (0.018, 0.018, 0.012), WHITE, PRINT, BALL)]
    return made


def furry(at, size, color, count=2600, long=0.05, turn=(0, 0, 0)):
    cloud = [[math.cos(a) * math.cos(b) * size[0] * 0.55, math.sin(b) * size[1] * 0.55, math.sin(a) * math.cos(b) * size[2] * 0.55] for a in np.linspace(0, math.tau, 12) for b in np.linspace(-1.5, 1.5, 7)]
    return {"at": list(at), "cloud": cloud, "color": color, "kind": CLOTH, "turn": _spin(turn), "fur": (size, count, long)}


def bear():
    brown, light = (0.62, 0.38, 0.20), (0.86, 0.68, 0.46)
    made = [furry((0, 0.40, 0), (0.62, 0.76, 0.56), brown, 4200), furry((0, 0.96, 0.03), (0.62, 0.56, 0.54), brown, 4200), furry((0, 0.40, 0.16), (0.42, 0.52, 0.30), light, 2200, 0.035), furry((0, 0.88, 0.27), (0.28, 0.22, 0.20), light, 1500, 0.03)]
    for s in (-1, 1):
        made += [furry((s * 0.24, 1.21, 0), (0.22, 0.22, 0.13), brown, 1000), furry((s * 0.24, 1.20, 0.05), (0.13, 0.13, 0.06), light, 500, 0.03), furry((s * 0.33, 0.52, 0.10), (0.20, 0.44, 0.22), brown, 1500, turn=(-30, 0, s * 34)), furry((s * 0.26, 0.12, 0.30), (0.26, 0.25, 0.42), brown, 1700), furry((s * 0.26, 0.13, 0.50), (0.20, 0.20, 0.08), light, 700, 0.025),
            P((s * 0.13, 1.02, 0.275), (0.075, 0.085, 0.05), BLACK, PLAIN, BALL), P((s * 0.13 + 0.015, 1.04, 0.302), (0.02, 0.02, 0.012), WHITE, PRINT, BALL)]
    made += [P((0, 0.935, 0.372), (0.10, 0.07, 0.05), BLACK, PLAIN, BALL), tube([(0, 0.90, 0.385), (0, 0.86, 0.385)], 0.008, BLACK, CLOTH), tube([(-0.06, 0.85, 0.365), (0, 0.835, 0.38), (0.06, 0.85, 0.365)], 0.008, BLACK, CLOTH)]
    # 脖子上的蝴蝶结和一块补丁
    for s in (-1, 1):
        made.append(P((s * 0.11, 0.70, 0.30), (0.20, 0.15, 0.07), RED, CLOTH, SOFT, (0, s * 14, s * 12)))
    made += [P((0, 0.70, 0.325), (0.07, 0.08, 0.06), (0.60, 0.10, 0.08), CLOTH, SOFT), P((0.10, 0.30, 0.325), (0.15, 0.15, 0.02), DENIM, CLOTH, ROUND, (12, 14, 10))]
    return made


def clock():
    made = [turned((0, 0, 0), [(0, -0.05), (0.50, -0.05), (0.52, -0.03), (0.52, 0.05), (0.49, 0.085), (0.45, 0.08), (0.43, 0.05), (0, 0.05)], DARK_TIMBER, WOOD, (90, 0, 0)), turned((0, 0, 0), [(0, 0.052), (0.43, 0.052)], CREAM, PRINT, (90, 0, 0)), turned((0, 0, 0), [(0.415, 0.05), (0.415, 0.068), (0.435, 0.075), (0.445, 0.06)], BRASS, METAL, (90, 0, 0))]
    for i in range(60):
        a = math.tau * i / 60
        big = i % 5 == 0
        made.append(P((math.sin(a) * 0.375, math.cos(a) * 0.375, 0.056), (0.022 if big else 0.007, 0.075 if big else 0.028, 0.008), BLACK if i % 15 else RED, PRINT, plain=True, turn=(0, 0, -i * 6)))
    def hand(turn, long, wide, color, z):
        return moved([plate((0, 0, z), [(-wide * 0.6, -0.07), (wide * 0.6, -0.07), (wide, long * 0.7), (0, long), (-wide, long * 0.7)], 0.012, color, METAL, bevel=0.002)], turn=(0, 0, turn))
    made += hand(62, 0.22, 0.026, BLACK, 0.066) + hand(-62, 0.33, 0.018, BLACK, 0.076) + hand(-150, 0.35, 0.007, RED, 0.086) + [turned((0, 0, 0.085), [(0, 0), (0.032, 0), (0.026, 0.016), (0, 0.018)], BRASS, METAL, (90, 0, 0))]
    # 玻璃裂了一道
    made += [tube([(0.10, 0.42, 0.09), (0.14, 0.28, 0.092), (0.24, 0.18, 0.092), (0.30, 0.02, 0.09)], 0.005, WHITE, PRINT, spokes=5), tube([(0.24, 0.18, 0.092), (0.38, 0.17, 0.09)], 0.004, WHITE, PRINT, spokes=5)]
    return made


def radio():
    red = (0.76, 0.17, 0.12)
    made = [P((0, 0.32, 0), (1.04, 0.64, 0.36), red, PAINT, ROUND), P((0, 0.32, 0.165), (0.96, 0.56, 0.05), CREAM, PLAIN, ROUND)]
    made += [turned((-0.22, 0.30, 0.18), [(0, 0.012), (0.205, 0.012), (0.215, 0.03), (0.235, 0.03), (0.24, 0.01), (0.24, 0)], STEEL, METAL, (90, 0, 0)), turned((-0.22, 0.30, 0.18), [(0, 0.014), (0.20, 0.014)], BLACK, RUBBER, (90, 0, 0))]
    for i in range(-5, 6):
        x = i * 0.036
        h = math.sqrt(max(0, 0.20 ** 2 - x * x))
        made.append(tube([(-0.22 + x, 0.30 - h, 0.205), (-0.22 + x, 0.30 + h, 0.205)], 0.009, STEEL, METAL, spokes=8))
    made += [P((0.25, 0.46, 0.192), (0.38, 0.16, 0.02), (1.0, 0.78, 0.38), GLOW, SLAB), P((0.25, 0.46, 0.196), (0.42, 0.20, 0.016), STEEL, METAL, plain=True), P((0.25, 0.46, 0.206), (0.37, 0.15, 0.012), (1.0, 0.80, 0.42), GLOW, SLAB)]
    for i in range(13):
        made.append(P((0.09 + i * 0.0265, 0.49 if i % 3 else 0.48, 0.214), (0.005, 0.03 if i % 3 else 0.05, 0.005), BLACK, PRINT, SLAB))
    made.append(P((0.30, 0.46, 0.217), (0.012, 0.14, 0.006), RED, PRINT, SLAB))
    for x in (0.13, 0.37):
        made += [turned((x, 0.22, 0.18), [(0, 0), (0.075, 0), (0.08, 0.012), (0.066, 0.02), (0.06, 0.07), (0, 0.072)], BLACK, PLAIN, (90, 0, 0), 24), P((x + 0.012, 0.25, 0.256), (0.01, 0.045, 0.006), WHITE, PRINT, SLAB, (0, 0, -20))]
    made += [tube([(0.42, 0.62, -0.10), (0.50, 0.92, -0.10), (0.56, 1.14, -0.10)], 0.012, STEEL, METAL, [1.4, 1, 0.6]), P((0.565, 1.16, -0.10), (0.035, 0.035, 0.035), STEEL, METAL, BALL), tube([(-0.40, 0.60, 0), (-0.40, 0.74, 0), (-0.34, 0.78, 0), (0.26, 0.78, 0), (0.32, 0.74, 0), (0.32, 0.60, 0)], 0.026, BLACK, PLAIN), P((0.0, 0.02, 0), (0.90, 0.04, 0.26), BLACK, RUBBER, plain=True)]
    return made


def candle():
    wax = (0.93, 0.87, 0.72)
    made = [turned((0, 0, 0), [(0, 0), (0.30, 0), (0.42, 0.05), (0.44, 0.09), (0.42, 0.10), (0.39, 0.07), (0.28, 0.03), (0, 0.03)], BRASS, METAL), tube(arc((0.47, 0.11, 0), 0.09, -160, 160, 18), 0.022, BRASS, METAL),
        turned((0, 0, 0), [(0, 0.03), (0.19, 0.03), (0.20, 0.07), (0.17, 0.10), (0.17, 0.62), (0.155, 0.645), (0.12, 0.61), (0, 0.60)], wax, SKIN), turned((0, 0, 0), [(0.165, 0.03), (0.23, 0.03), (0.25, 0.06), (0.21, 0.09), (0.165, 0.09)], wax, SKIN)]
    for a, long in ((10, 0.32), (55, 0.46), (100, 0.20), (150, 0.38), (215, 0.28), (285, 0.42), (330, 0.22)):
        x, z = math.cos(math.radians(a)) * 0.168, math.sin(math.radians(a)) * 0.168
        made.append(tube([(x * 0.92, 0.65, z * 0.92), (x * 1.02, 0.60, z * 1.02), (x * 1.04, 0.62 - long * 0.6, z * 1.04), (x * 1.05, 0.62 - long, z * 1.05), (x * 1.02, 0.60 - long, z * 1.02)], 0.026, wax, SKIN, [0.7, 1, 0.8, 1.35, 0.4]))
    made += [tube([(0, 0.60, 0), (0.005, 0.68, 0), (0.02, 0.74, 0)], 0.013, BLACK, RUBBER)]
    def flame(r, y0, y1, color, z):
        def make():
            bm = shape_turned([(0, 0), (r * 0.6, 0.05), (r, 0.26), (r * 0.78, 0.50), (r * 0.36, 0.78), (0, 1.0)], (1, y1 - y0, 1), 28)
            for v in bm.verts:
                v.co.x += 0.03 * math.sin(v.co.y * 7)
            return bm
        return solid((0.015, y0, z), make, color, GLOW)
    return made + [flame(0.085, 0.67, 1.10, (1.0, 0.45, 0.08), 0), flame(0.050, 0.69, 0.94, (1.0, 0.85, 0.40), 0.055)]


def dartboard():
    made = [turned((0, 0, 0), [(0, -0.05), (0.52, -0.05), (0.54, -0.03), (0.54, 0.02), (0.52, 0.035), (0, 0.035)], BLACK, RUBBER, (90, 0, 0))]
    def wedge(i, r0, r1, color, z=0.036):
        a = np.linspace(math.tau * (i - 0.5) / 20, math.tau * (i + 0.5) / 20, 6)
        return plate((0, 0, z), [(math.sin(t) * r1, math.cos(t) * r1) for t in a[::-1]] + [(math.sin(t) * r0, math.cos(t) * r0) for t in a], 0.008, color, PRINT, bevel=0)
    for i in range(20):
        dark, hot = (BLACK, RED) if i % 2 == 0 else (CREAM, (0.10, 0.45, 0.22))
        made += [wedge(i, 0.055, 0.22, dark), wedge(i, 0.22, 0.25, hot), wedge(i, 0.25, 0.385, dark), wedge(i, 0.385, 0.42, hot)]
        a = math.tau * (i + 0.5) / 20
        made.append(tube([(math.sin(a) * 0.05, math.cos(a) * 0.05, 0.045), (math.sin(a) * 0.44, math.cos(a) * 0.44, 0.045)], 0.004, STEEL, METAL, spokes=5))
        b = math.tau * i / 20
        made.append(P((math.sin(b) * 0.475, math.cos(b) * 0.475, 0.038), (0.020 if i % 3 else 0.034, 0.045, 0.006), WHITE, PRINT, plain=True, turn=(0, 0, -i * 18)))
    made += [tube(arc((0, 0, 0.045), r, 0, 368, 60), 0.004, STEEL, METAL, spokes=5) for r in (0.22, 0.25, 0.385, 0.42)] + [turned((0, 0, 0.034), [(0, 0.014), (0.028, 0.014), (0.028, 0)], RED, PRINT, (90, 0, 0)), turned((0, 0, 0.034), [(0.028, 0), (0.028, 0.010), (0.056, 0.010), (0.056, 0)], (0.10, 0.45, 0.22), PRINT, (90, 0, 0))]
    def dart(at, turn, color):
        one = [turned((0, 0, 0), [(0, -0.02), (0.006, 0.02), (0.008, 0.10), (0.022, 0.11), (0.024, 0.24), (0.012, 0.26), (0.010, 0.38), (0, 0.38)], BRASS, METAL, spokes=14)]
        for k in range(4):
            one += moved([plate((0.032, 0.40, 0), [(-0.032, -0.07), (0.03, -0.03), (0.035, 0.05), (-0.032, 0.08)], 0.006, color, CLOTH, bevel=0)], turn=(0, k * 90, 0))
        return moved(one, at, turn)
    return made + dart((0.02, 0.01, 0.04), (78, 20, 0), YELLOW) + dart((-0.22, 0.24, 0.04), (72, 8, 0), BLUE) + dart((0.18, -0.28, 0.04), (82, 28, 0), RED)


def wall_lamp():
    made = [turned((0, 0.10, -0.30), [(0, 0), (0.17, 0), (0.18, 0.02), (0.15, 0.05), (0.06, 0.07), (0, 0.07)], BRASS, METAL, (90, 0, 0))] + bolt((-0.11, 0.10, -0.24), 0.018) + bolt((0.11, 0.10, -0.24), 0.018)
    made += [tube([(0, 0.10, -0.25), (0, 0.06, -0.12), (0, -0.04, -0.02), (0, -0.04, 0.12), (0, 0.06, 0.18), (0, 0.18, 0.18)], 0.026, BRASS, METAL), turned((0, 0.16, 0.18), [(0, 0), (0.05, 0), (0.07, 0.03), (0.07, 0.10), (0, 0.10)], BRASS, METAL)]
    shade = []
    for i in range(20):
        a = math.tau * i / 20
        b = math.tau * (i + 0.5) / 20
        shade.append((a, 1.0))
        shade.append((b, 0.93))
    def make():
        bm = bmesh.new()
        rows = [[bm.verts.new((math.cos(a) * r * k, y, math.sin(a) * r * k)) for a, k in shade] for r, y in ((0.36, 0.0), (0.34, 0.06), (0.18, 0.42), (0.17, 0.44))]
        for a, b in zip(rows, rows[1:]):
            for j in range(40):
                bm.faces.new((a[j], a[(j + 1) % 40], b[(j + 1) % 40], b[j]))
        bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    made += [solid((0, 0.22, 0.18), make, (1.0, 0.78, 0.42), GLOW), tube([(math.cos(a) * 0.355, 0.215, 0.18 + math.sin(a) * 0.355) for a in np.linspace(0, math.tau * 1.02, 60)], 0.016, (0.62, 0.24, 0.16), CLOTH), tube([(math.cos(a) * 0.17, 0.66, 0.18 + math.sin(a) * 0.17) for a in np.linspace(0, math.tau * 1.02, 40)], 0.014, (0.62, 0.24, 0.16), CLOTH), P((0, 0.70, 0.18), (0.06, 0.08, 0.06), BRASS, METAL, BALL)]
    for i in range(26):
        a = math.tau * i / 26
        made.append(tube([(math.cos(a) * 0.355, 0.21, 0.18 + math.sin(a) * 0.355), (math.cos(a) * 0.36, 0.15, 0.18 + math.sin(a) * 0.36)], 0.009, (0.72, 0.32, 0.20), CLOTH, [1, 1.4], 6))
    return made + [tube([(0.05, 0.12, 0.18), (0.10, 0.02, 0.18), (0.10, -0.20, 0.18)], 0.006, BRASS, METAL), P((0.10, -0.22, 0.18), (0.03, 0.05, 0.03), BRASS, METAL, BALL)]


def mop():
    made = [turned((0, 0, 0), [(0, 0.10), (0.022, 0.10), (0.022, 1.20), (0.026, 1.21), (0.026, 1.30), (0, 1.31)], BLUE, PAINT, spokes=20), turned((0, 0, 0), [(0, 0.04), (0.07, 0.04), (0.08, 0.10), (0.04, 0.20), (0, 0.20)], RED, PLAIN), tube(arc((0, 1.33, 0), 0.03, 0, 360, 14), 0.008, STEEL, METAL)]
    for i in range(54):
        a = i * 2.39996
        r = 0.03 + 0.05 * ((i * 7) % 11) / 11
        out = 0.10 + 0.13 * ((i * 5) % 9) / 9
        c = 0.86 + 0.10 * math.sin(i * 1.7)
        made.append(tube([(math.cos(a) * r, 0.08, math.sin(a) * r), (math.cos(a) * (r + out * 0.45), 0.02, math.sin(a) * (r + out * 0.45)), (math.cos(a) * (r + out * 0.8), -0.12, math.sin(a) * (r + out * 0.8)), (math.cos(a + 0.2) * (r + out), -0.26 - 0.05 * math.sin(i), math.sin(a + 0.2) * (r + out))], 0.017, (0.88 * c, 0.84 * c, 0.74 * c), CLOTH, [1, 1, 1, 0.7], 7))
    return moved(made, turn=(0, 0, -40))


def rebar():
    made = []
    for at, spin, long in (((0, 0, 0), 0, 1.3), ((0.06, 0.05, 0.08), 7, 1.15), ((-0.05, -0.04, 0.10), -6, 1.2)):
        one = [turned((0, 0, 0), [(0, -long / 2), (0.030, -long / 2), (0.032, -long / 2 + 0.01), (0.032, long / 2 - 0.01), (0.030, long / 2), (0, long / 2)], (0.56, 0.32, 0.22), METAL, spokes=20), tube(helix((0, -long / 2 + 0.02, 0), 0.032, 0.040, int(long / 0.041), int(long / 0.041) * 14), 0.0085, (0.60, 0.35, 0.24), METAL, spokes=6), P((0.031, 0, 0), (0.014, long * 0.98, 0.012), (0.58, 0.33, 0.23), METAL, plain=True)]
        made += moved(one, at, (0, 0, spin))
    for y in (-0.22, 0.26):
        made.append(tube([(math.cos(a) * 0.095, y + a * 0.004, 0.06 + math.sin(a) * 0.095) for a in np.linspace(0, math.tau * 2.2, 40)], 0.008, STEEL, METAL, spokes=6))
    return moved(made, turn=(0, 0, -42))


def pipe():
    grey = (0.62, 0.65, 0.68)
    made = [turned((0, 0, 0), [(0.055, -0.55), (0.075, -0.55), (0.075, 0.42), (0.055, 0.42)], grey, METAL), turned((0, 0, 0), [(0, 0.40), (0.056, 0.40)], BLACK, RUBBER)]
    for i in range(6):
        made.append(turned((0, -0.54 + i * 0.022, 0), [(0.07, 0), (0.081, 0.007), (0.081, 0.011), (0.07, 0.018)], (0.70, 0.70, 0.72), METAL))
    made += [turned((0, 0.0, 0), [(0.07, 0.30), (0.10, 0.30), (0.105, 0.31), (0.105, 0.44), (0.10, 0.45), (0.07, 0.45)], (0.50, 0.30, 0.20), METAL), tube([(0, 0.40, 0), (0.01, 0.52, 0), (0.06, 0.60, 0), (0.15, 0.63, 0), (0.24, 0.63, 0)], 0.082, (0.50, 0.30, 0.20), METAL, spokes=28), turned((0.24, 0.63, 0), [(0.055, 0), (0.11, 0), (0.11, 0.09), (0.10, 0.10), (0.06, 0.10), (0.055, 0.02), (0, 0.02)], (0.50, 0.30, 0.20), METAL, (0, 0, -90))]
    made += [turned((0, -0.10, 0), [(0.07, -0.05), (0.095, -0.05), (0.095, 0.05), (0.07, 0.05)], STEEL, METAL)] + bolt((0, -0.10, 0.10), 0.022)
    for y, a in ((-0.02, 0.4), (0.10, 1.4)):
        made.append(P((math.cos(a) * 0.074, y, math.sin(a) * 0.074), (0.05, 0.03, 0.02), RED, PAINT, BALL))
    return moved(made, turn=(0, 0, -38))


def shower():
    chrome = (0.80, 0.82, 0.86)
    made = [tube([(0, -0.55, 0), (0, -0.10, 0), (0, 0.18, 0), (0.02, 0.32, 0.04), (0.06, 0.42, 0.12)], 0.052, chrome, METAL, [0.85, 1, 0.95, 0.9, 1.1], 24)]
    head = [turned((0, 0, 0), [(0, -0.12), (0.10, -0.12), (0.24, -0.03), (0.27, 0.0), (0.27, 0.05), (0.25, 0.07), (0, 0.07)], chrome, METAL), turned((0, 0, 0), [(0, 0.072), (0.235, 0.072), (0.23, 0.080), (0, 0.084)], (0.30, 0.32, 0.36), RUBBER)]
    for r, n in ((0.05, 6), (0.105, 12), (0.16, 18), (0.21, 24)):
        for i in range(n):
            a = math.tau * i / n
            head.append(P((math.cos(a) * r, 0.084, math.sin(a) * r), (0.022, 0.02, 0.022), (0.86, 0.88, 0.92), PLAIN, BALL))
    made += moved(head, (0.07, 0.46, 0.18), (68, 14, 0))
    for i in range(3):
        made.append(turned((0, -0.32 + i * 0.05, 0), [(0.045, 0), (0.060, 0.008), (0.060, 0.022), (0.045, 0.03)], (0.45, 0.47, 0.52), METAL))
    made.append(tube(helix((0, -0.70, 0), 0.040, 0.018, 9, 150), 0.013, chrome, METAL, spokes=8))
    for i, (x, y, z) in enumerate(((0.12, 0.22, 0.42), (0.20, 0.10, 0.46), (0.04, 0.06, 0.44), (0.26, 0.26, 0.44))):
        made.append(P((x, y, z), (0.028, 0.055, 0.028), (0.45, 0.78, 0.95), GLASS, BALL))
    return moved(made, turn=(0, 0, -24))


def exhaust():
    rust = (0.58, 0.32, 0.20)
    made = [turned((0, 0, 0), [(0, -0.30), (0.15, -0.30), (0.17, -0.28), (0.17, -0.27), (0.155, -0.26), (0.155, 0.16), (0.17, 0.17), (0.17, 0.18), (0.15, 0.20), (0, 0.20)], rust, METAL), P((0, -0.05, 0), (0.42, 0.42, 0.24), rust, METAL, ROUND), tube([(0.02, 0.18, 0), (0.02, 0.34, 0), (0.06, 0.48, 0.02), (0.06, 0.72, 0.02)], 0.058, STEEL, METAL, spokes=24),
        turned((-0.05, -0.30, 0), [(0, -0.04), (0.055, -0.04), (0.06, -0.19), (0.085, -0.19), (0.085, -0.17), (0.08, -0.16), (0.075, 0), (0.05, 0)], (0.82, 0.83, 0.86), METAL), turned((0.06, 0.70, 0.02), [(0.04, 0), (0.12, 0), (0.12, 0.04), (0.04, 0.04)], DARK, METAL, spokes=6)]
    for y in (-0.16, 0.06):
        made.append(P((0, y, 0), (0.44, 0.035, 0.26), STEEL, METAL, ROUND))
        made += bolt((0.0, y, 0.135), 0.022)
    for i in range(4):
        made.append(P((-0.10 + i * 0.065, -0.05, 0.121), (0.022, 0.12, 0.012), BLACK, RUBBER, ROUND, (0, 0, -20)))
    return moved(made, turn=(0, 0, -40))


def table_leg():
    body = [(0, -0.62), (0.035, -0.62), (0.045, -0.60), (0.045, -0.57), (0.035, -0.55), (0.055, -0.50), (0.075, -0.40), (0.05, -0.28), (0.035, -0.22), (0.06, -0.20), (0.06, -0.17), (0.04, -0.15), (0.07, -0.04), (0.085, 0.08), (0.065, 0.18), (0.045, 0.21), (0.07, 0.23), (0.07, 0.26), (0.05, 0.28), (0, 0.28)]
    made = [turned((0, 0, 0), body, (0.52, 0.32, 0.19), WOOD, spokes=40), P((0, 0.43, 0), (0.17, 0.32, 0.17), (0.52, 0.32, 0.19), WOOD, plain=True), P((0, 0.60, 0), (0.20, 0.03, 0.20), (0.46, 0.28, 0.17), WOOD, plain=True), P((0.04, 0.42, 0.086), (0.09, 0.14, 0.02), STEEL, METAL, plain=True)]
    for y in (0.38, 0.46):
        made += bolt((0.04, y, 0.096), 0.016)
    for i, (x, z, lean) in enumerate(((-0.05, 0.04, 8), (0.04, -0.05, -10), (0.06, 0.05, 4))):
        made.append(tube([(x, 0.58, z), (x + lean * 0.002, 0.74, z)], 0.010, STEEL, METAL, [1, 0.3]))
    return moved(made, turn=(0, 0, -38))


def plank():
    def board(long, wide, color, seed):
        jag = [(-wide / 2 + wide * k / 6, long / 2 + 0.05 * math.sin(k * 2.7 + seed) + (0.03 if k % 2 else -0.02)) for k in range(7)]
        out = [(-wide / 2, -long / 2), (wide / 2, -long / 2)] + jag[::-1]
        one = [plate((0, 0, 0), out, 0.065, color, WOOD, bevel=0.008)]
        for x, y in ((-wide * 0.28, -long / 2 + 0.06), (wide * 0.28, -long / 2 + 0.07), (wide * 0.1, long * 0.30)):
            one.append(turned((x, y, 0.032), [(0, 0), (0.020, 0), (0.018, 0.008), (0, 0.010)], (0.30, 0.28, 0.28), METAL, (90, 0, 0), 14))
        one += [turned((wide * 0.15, -long * 0.08, 0.033), [(0, 0.0015), (0.030, 0.0015), (0.034, 0)], (0.22, 0.12, 0.07), WOOD, (90, 0, 0), 24), turned((wide * 0.15, -long * 0.08, 0.034), [(0.036, 0.002), (0.046, 0.002)], (0.34, 0.20, 0.11), WOOD, (90, 0, 0), 24)]
        return one
    return moved(board(1.30, 0.24, TIMBER, 0), (0.0, 0, 0), (0, 0, -42)) + moved(board(1.15, 0.22, (0.54, 0.35, 0.20), 2), (0.05, -0.05, 0.09), (0, 0, -30))


def horn():
    made = [turned((0, 0, 0), [(0, -0.06), (0.17, -0.06), (0.19, -0.04), (0.19, 0.12), (0.17, 0.14), (0.08, 0.15), (0.075, 0.18)], DARK, METAL, (90, 0, 0)), turned((0, 0, 0), [(0.07, 0.16), (0.085, 0.24), (0.12, 0.34), (0.20, 0.46), (0.34, 0.55), (0.42, 0.58), (0.435, 0.595), (0.42, 0.61), (0.33, 0.575), (0.19, 0.49), (0.10, 0.36), (0.065, 0.24)], CREAM, PAINT, (90, 0, 0), 80),
        turned((0, 0, 0), [(0, 0.40), (0.05, 0.42), (0.075, 0.46), (0.06, 0.52), (0, 0.53)], STEEL, METAL, (90, 0, 0)), tube([(math.cos(a) * 0.43, math.sin(a) * 0.43, 0.595) for a in np.linspace(0, math.tau * 1.01, 80)], 0.017, RED, PAINT)]
    made += [tube([(0, -0.26, 0.04), (0, -0.40, 0.04)], 0.03, DARK, METAL), tube([(-0.13, -0.02, 0.04), (-0.16, -0.30, 0.04), (0, -0.36, 0.04), (0.16, -0.30, 0.04), (0.13, -0.02, 0.04)], 0.022, STEEL, METAL), P((0, -0.42, 0.04), (0.26, 0.04, 0.14), STEEL, METAL, plain=True), tube([(0.10, 0.06, -0.05), (0.16, 0.0, -0.16), (0.10, -0.22, -0.20), (0.16, -0.40, -0.14)], 0.018, RED, RUBBER)]
    return made + [turned((0, 0, 0), [(0.18, y), (0.198, y + 0.008), (0.18, y + 0.016)], STEEL, METAL, (90, 0, 0)) for y in (-0.01, 0.04, 0.09)]


def scope():
    body = (0.17, 0.18, 0.18)
    made = []
    for s in (-1, 1):
        made += [turned((s * 0.17, 0, 0), [(0, -0.40), (0.10, -0.40), (0.115, -0.385), (0.115, -0.30), (0.095, -0.28), (0.095, -0.10), (0.125, -0.04), (0.15, 0.08), (0.155, 0.34), (0.165, 0.35), (0.165, 0.42), (0.14, 0.43), (0.135, 0.37), (0, 0.37)], body, PLAIN, (90, 0, 0)), P((s * 0.17, 0, 0.36), (0.27, 0.27, 0.09), (0.20, 0.45, 0.72), GLASS, BALL), tube([(s * 0.17 + math.cos(a) * 0.145, math.sin(a) * 0.145, 0.425) for a in np.linspace(0, math.tau * 1.02, 40)], 0.010, BRASS, METAL)]
        made += [turned((s * 0.17, 0, 0), [(0.10, z), (0.121, z + 0.006), (0.10, z + 0.012)], (0.30, 0.31, 0.33), RUBBER, (90, 0, 0)) for z in (-0.38, -0.36, -0.34, -0.32)] + [P((s * 0.21, 0.02, 0.12), (0.24, 0.27, 0.22), (0.30, 0.22, 0.15), CLOTH, SOFT)]
    made += [P((0, 0.03, 0.05), (0.20, 0.08, 0.22), body, PLAIN, ROUND), P((0, 0.03, -0.20), (0.24, 0.05, 0.07), body, PLAIN, ROUND), turned((0, 0.04, -0.06), [(0, 0), (0.055, 0), (0.055, 0.07), (0.045, 0.085), (0, 0.085)], STEEL, METAL, (0, 0, 0), 20)]
    made += [tube([(-0.32, 0.02, 0.0), (-0.48, -0.08, 0.05), (-0.46, -0.24, 0.25), (-0.20, -0.28, 0.42), (0.10, -0.27, 0.46), (0.36, -0.24, 0.30), (0.46, -0.10, 0.08), (0.32, 0.02, 0.0)], 0.018, LEATHER, CLOTH)]
    return made


def nailer():
    yellow = (0.94, 0.70, 0.14)
    made = [P((0, 0.16, 0), (0.30, 0.34, 0.66), yellow, PAINT, ROUND), P((0, 0.16, -0.36), (0.26, 0.28, 0.10), DARK, PLAIN, ROUND), P((0, -0.14, -0.20), (0.17, 0.46, 0.20), (0.14, 0.14, 0.16), RUBBER, ROUND, (-14, 0, 0)), P((0, 0.10, 0.40), (0.12, 0.24, 0.20), STEEL, METAL, ROUND), P((0, 0.06, 0.54), (0.07, 0.12, 0.14), DARK, METAL, plain=True), P((0, -0.40, -0.12), (0.22, 0.14, 0.40), DARK, PLAIN, ROUND)]
    # 斜着的弹匣，露出一排钉子
    made += [P((0, -0.22, 0.24), (0.10, 0.12, 0.62), DARK, METAL, plain=True, turn=(38, 0, 0)), tube(arc((0, -0.10, 0.02), 0.10, 200, 340, 12, "yz"), 0.018, DARK, METAL), P((0, 0.0, -0.03), (0.05, 0.12, 0.05), RED, PLAIN, ROUND, (-14, 0, 0))]
    for i in range(9):
        made.append(tube([(0.055, -0.36 + i * 0.030, 0.06 + i * 0.038), (0.065, -0.30 + i * 0.030, 0.02 + i * 0.038)], 0.010, BRASS, METAL, spokes=8))
    for i in range(4):
        made.append(P((0.152, 0.20, -0.20 + i * 0.05), (0.012, 0.12, 0.022), BLACK, RUBBER, ROUND, (12, 0, 0)))
    made += [P((0.153, 0.13, 0.10), (0.012, 0.10, 0.22), BLACK, PRINT, plain=True), P((0.158, 0.13, 0.10), (0.012, 0.035, 0.16), yellow, PRINT, plain=True)]
    for y, z in ((0.27, 0.25), (0.05, 0.25), (0.27, -0.27), (0.05, -0.27)):
        made += bolt((0.148, y, z), 0.018, (0, 0, -90))
    return made


def receiver():
    steel = (0.30, 0.31, 0.34)
    made = [P((0, 0.10, 0.0), (0.20, 0.26, 0.92), steel, METAL, plain=True), P((0, 0.25, -0.02), (0.14, 0.06, 0.80), (0.38, 0.39, 0.42), METAL, plain=True), turned((0, 0.12, 0.44), [(0, 0), (0.075, 0), (0.075, 0.05), (0.055, 0.06), (0.055, 0.34), (0.07, 0.35), (0.07, 0.42), (0.035, 0.42), (0.03, 0.36), (0, 0.36)], steel, METAL, (90, 0, 0)), P((0, -0.16, -0.30), (0.15, 0.36, 0.17), (0.50, 0.32, 0.19), WOOD, ROUND, (-16, 0, 0)), P((0, -0.14, 0.10), (0.13, 0.32, 0.20), DARK, METAL, plain=True, turn=(10, 0, 0))]
    made += [tube([(0, -0.02, -0.17), (0, -0.14, -0.17), (0, -0.17, -0.10), (0, -0.14, -0.02), (0, -0.02, -0.02)], 0.016, steel, METAL), tube([(0, -0.01, -0.11), (0, -0.07, -0.09), (0, -0.11, -0.11)], 0.014, STEEL, METAL), P((0.102, 0.15, 0.06), (0.012, 0.11, 0.30), BLACK, RUBBER, plain=True), P((0.104, 0.15, 0.10), (0.014, 0.08, 0.20), STEEL, METAL, plain=True), tube([(0.10, 0.15, 0.14), (0.20, 0.15, 0.14)], 0.018, STEEL, METAL), P((0.20, 0.15, 0.14), (0.055, 0.055, 0.055), STEEL, METAL, BALL)]
    for i in range(9):
        made.append(P((0, 0.292, -0.36 + i * 0.085), (0.13, 0.03, 0.045), (0.36, 0.37, 0.40), METAL, plain=True))
    for y, z in ((0.03, 0.30), (0.03, -0.38), (0.18, -0.38), (0.18, 0.36)):
        made += bolt((0.10, y, z), 0.022, (0, 0, -90))
    for y in (-0.06, -0.12, -0.18, -0.24):
        made.append(P((0.067, y, 0.11 + (y + 0.14) * 0.17), (0.008, 0.02, 0.15), BLACK, RUBBER, plain=True, turn=(10, 0, 0)))
    return made + cartridge((0.112, 0.15, 0.0), (90, 0, 0), 0.20, 0.026)


def burner():
    made = [turned((0, 0, 0), [(0, -0.42), (0.20, -0.42), (0.23, -0.39), (0.23, -0.30), (0.21, -0.28), (0.21, 0.10), (0.24, 0.12), (0.24, 0.36), (0.22, 0.38), (0.19, 0.38), (0.18, 0.20), (0, 0.20)], (0.32, 0.33, 0.36), METAL, (90, 0, 0)), turned((0, 0, 0), [(0, 0.22), (0.175, 0.22)], (1.0, 0.42, 0.06), GLOW, (90, 0, 0)), tube([(0.10, 0.20, -0.20), (0.20, 0.34, -0.10), (0.18, 0.36, 0.10), (0.12, 0.25, 0.20)], 0.024, COPPER, METAL), turned((0.0, 0.20, -0.16), [(0, 0), (0.06, 0), (0.06, 0.05), (0.03, 0.06), (0.03, 0.12), (0.10, 0.12), (0.11, 0.135), (0.10, 0.155), (0, 0.155)], RED, PAINT, spokes=20)]
    for i in range(10):
        a = math.tau * i / 10
        made.append(P((math.cos(a) * 0.236, math.sin(a) * 0.236, 0.24), (0.05, 0.05, 0.10), BLACK, RUBBER, BALL))
    for i in range(6):
        a = math.tau * i / 6
        r = 0.09
        path = [(math.cos(a) * r, math.sin(a) * r, 0.22 + k * 0.09) for k in range(5)]
        made.append(tube([(x * (1 + 0.5 * math.sin(k + i)), y * (1 + 0.4 * math.cos(k * 1.3 + i)) + 0.012 * k * k, z) for k, (x, y, z) in enumerate(path)], 0.062, (1.0, 0.36, 0.05) if i % 2 else (1.0, 0.62, 0.12), GLOW, [0.8, 1.0, 0.8, 0.45, 0.05], 12))
    made += [tube([(0, 0, 0.22), (0.01, 0.01, 0.42), (0, 0.05, 0.66), (0.02, 0.12, 0.84)], 0.10, (1.0, 0.45, 0.07), GLOW, [0.9, 1.0, 0.6, 0.05], 16), tube([(0, 0, 0.22), (0.0, 0.01, 0.36), (0.0, 0.03, 0.50)], 0.05, (0.40, 0.75, 1.0), GLOW, [1, 0.8, 0.05], 12)]
    for y in (-0.36, -0.34, -0.32):
        made.append(turned((0, 0, 0), [(0.22, y), (0.238, y + 0.006), (0.22, y + 0.012)], STEEL, METAL, (90, 0, 0)))
    return made


def gas_bottle():
    red = (0.80, 0.15, 0.10)
    made = [turned((0, 0, 0), [(0, -0.50), (0.22, -0.50), (0.25, -0.47), (0.25, -0.40), (0.245, -0.39), (0.25, -0.38), (0.25, 0.16), (0.22, 0.27), (0.14, 0.34), (0.09, 0.36), (0.09, 0.40), (0, 0.40)], red, PAINT), turned((0, 0, 0), [(0.24, -0.22), (0.2535, -0.22), (0.2535, 0.02), (0.24, 0.02)], CREAM, PRINT), turned((0, 0, 0), [(0, 0.40), (0.055, 0.40), (0.055, 0.46), (0.07, 0.47), (0.07, 0.52), (0.04, 0.53), (0.04, 0.58), (0, 0.58)], BRASS, METAL, spokes=20), turned((0, 0.58, 0), [(0, 0), (0.09, 0), (0.10, 0.012), (0.10, 0.03), (0.09, 0.04), (0, 0.035)], DARK, METAL, spokes=9),
        turned((0.05, 0.49, 0), [(0, 0), (0.04, 0), (0.04, 0.05), (0.032, 0.06), (0.032, 0.10), (0, 0.10)], BRASS, METAL, (0, 0, -90), 6)]
    for i in range(4):
        a = math.tau * i / 4 + 0.7
        made.append(tube([(math.cos(a) * 0.17, 0.30, math.sin(a) * 0.17), (math.cos(a) * 0.18, 0.50, math.sin(a) * 0.18)], 0.018, red, PAINT))
    made += [tube([(math.cos(a) * 0.18, 0.50, math.sin(a) * 0.18) for a in np.linspace(0.7, 0.7 + math.tau * 0.78, 40)], 0.022, red, PAINT), P((0.0, -0.10, 0.252), (0.13, 0.13, 0.012), YELLOW, PRINT, plain=True, turn=(0, 0, 45)), plate((0, -0.10, 0.262), [(0, -0.05), (0.03, -0.035), (0.035, 0.0), (0.015, 0.015), (0.01, 0.06), (-0.025, 0.02), (-0.035, -0.01), (-0.025, -0.04)], 0.008, BLACK, PRINT, bevel=0)]
    return moved(made, turn=(0, 0, -26))


def hydrant_cap():
    red = (0.80, 0.16, 0.10)
    made = [turned((0, 0, 0), [(0, -0.30), (0.34, -0.30), (0.36, -0.28), (0.36, -0.20), (0.34, -0.18), (0.28, -0.18), (0.27, -0.10), (0.30, -0.06), (0.30, 0.06), (0.26, 0.16), (0.16, 0.23), (0.10, 0.25), (0, 0.25)], red, PAINT), turned((0, 0, 0), [(0, 0.24), (0.10, 0.24), (0.10, 0.28), (0.075, 0.30), (0.075, 0.42), (0.06, 0.44), (0, 0.44)], BRASS, METAL, spokes=5)]
    for i in range(8):
        a = math.tau * i / 8
        made += bolt((math.cos(a) * 0.32, -0.18, math.sin(a) * 0.32), 0.030, (0, 0, 0))
    for i in range(6):
        a = math.tau * i / 6
        made += moved([P((0.292, 0.0, 0), (0.045, 0.16, 0.05), red, PAINT, ROUND)], turn=(0, i * 60 + 20, 0))
    # 防丢的铁链
    for i in range(9):
        t = i / 8
        made.append(dict(tube(arc((0, 0, 0), 0.040, 0, 372, 16, "xy", 0.62), 0.012, STEEL, METAL, spokes=8), at=[0.30 + 0.24 * t, 0.02 - 0.42 * t + 0.10 * math.sin(t * 3), 0.16 - 0.05 * t], turn=_spin((90 * (i % 2), 0, -55))))
    return made


def tank_lid():
    made = [P((0, 0, 0), (1.10, 0.13, 0.50), WHITE, PLAIN, ROUND), P((0, -0.05, 0), (1.02, 0.10, 0.42), (0.80, 0.80, 0.78), PLAIN, ROUND), P((0, 0.045, 0), (1.14, 0.045, 0.54), WHITE, PLAIN, ROUND), turned((0.0, 0.065, 0), [(0, 0), (0.095, 0), (0.10, 0.012), (0.085, 0.022), (0.078, 0.012), (0, 0.012)], STEEL, METAL)]
    made += [P((-0.034, 0.082, 0), (0.05, 0.02, 0.11), (0.80, 0.82, 0.86), METAL, ROUND), P((0.034, 0.082, 0), (0.05, 0.02, 0.11), (0.80, 0.82, 0.86), METAL, ROUND)]
    crack = [(0.57, 0.071, 0.02), (0.44, 0.071, 0.06), (0.38, 0.071, 0.0), (0.27, 0.071, 0.05), (0.20, 0.071, 0.02)]
    return made + [tube(crack, 0.006, (0.18, 0.15, 0.13), RUBBER, [1.4, 1, 1, 0.8, 0.3], 6), tube([(0.38, 0.071, 0.0), (0.35, 0.071, -0.10), (0.28, 0.071, -0.14)], 0.005, (0.18, 0.15, 0.13), RUBBER, [1, 0.8, 0.2], 6)]


def television():
    made = [P((0, 0.36, 0), (1.0, 0.72, 0.60), (0.46, 0.29, 0.17), WOOD, plain=True), P((0, 0.36, 0.29), (0.94, 0.66, 0.05), (0.24, 0.23, 0.22), PLAIN, ROUND), P((-0.12, 0.37, 0.31), (0.64, 0.56, 0.06), (0.60, 0.60, 0.60), PLAIN, ROUND), P((-0.12, 0.37, 0.325), (0.57, 0.49, 0.10), (0.30, 0.72, 0.90), GLOW, ROUND)]
    # 雪花屏上几道扫描线
    for i in range(7):
        made.append(P((-0.12, 0.19 + i * 0.06, 0.3755 - 0.012 * abs(i - 3) / 3), (0.50 - 0.02 * abs(i - 3), 0.008, 0.004), (0.72, 0.95, 1.0), GLOW, SLAB))
    for y in (0.57, 0.40):
        made += [turned((0.34, y, 0.31), [(0, 0), (0.070, 0), (0.075, 0.012), (0.058, 0.02), (0.055, 0.055), (0, 0.058)], (0.72, 0.72, 0.74), METAL, (90, 0, 0), 24), P((0.35, y + 0.028, 0.37), (0.01, 0.045, 0.006), BLACK, PRINT, SLAB, (0, 0, -25))]
    for i in range(6):
        made.append(P((0.34, 0.27 - i * 0.028, 0.315), (0.15, 0.012, 0.02), BLACK, RUBBER, plain=True))
    made += [turned((0, 0.72, -0.05), [(0, 0), (0.13, 0), (0.12, 0.04), (0.05, 0.07), (0, 0.07)], DARK, PLAIN), tube([(0.02, 0.78, -0.05), (0.34, 1.16, -0.08)], 0.011, STEEL, METAL, [1.2, 0.7]), tube([(-0.02, 0.78, -0.05), (-0.30, 1.20, -0.08)], 0.011, STEEL, METAL, [1.2, 0.7]), P((0.34, 1.16, -0.08), (0.035, 0.035, 0.035), STEEL, METAL, BALL), P((-0.30, 1.20, -0.08), (0.035, 0.035, 0.035), STEEL, METAL, BALL)]
    for x in (-0.40, 0.40):
        for z in (-0.20, 0.20):
            made.append(turned((x, 0, z), [(0, 0), (0.035, 0), (0.022, -0.09), (0, -0.09)], DARK_TIMBER, WOOD, (0, 0, 0), 16))
    return made


def beanbag():
    orange = (0.90, 0.42, 0.12)
    def make():
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=96, v_segments=48, radius=0.5)
        for v in bm.verts:
            x, z, y = v.co
            a = math.atan2(z, x)
            up = y + 0.5
            slouch = 0.18 * max(0.0, up - 0.45)
            wide = 1.24 - 0.62 * up ** 1.5
            fold = 1 + 0.030 * math.sin(a * 11 + y * 9) * (1 - up) + 0.022 * math.sin(a * 5 - y * 14)
            seat = 0.24 * math.exp(-((x - 0.02) ** 2 + (z - 0.24) ** 2) / 0.05) * (1 if y > 0 else 0)
            v.co = (x * wide * fold, max(y * 0.92, -0.36) - seat, z * wide * fold - slouch)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        return bm
    made = [solid((0, 0, 0), make, orange, PLAIN)]
    for i in range(6):
        a = math.tau * i / 6 + 0.45
        line = []
        for t in np.linspace(-0.55, 1.35, 22):
            x, y, z = math.cos(a) * math.cos(t) * 0.5, math.sin(t) * 0.5, math.sin(a) * math.cos(t) * 0.5
            up = y + 0.5
            wide = 1.24 - 0.62 * up ** 1.5
            fold = 1 + 0.030 * math.sin(a * 11 + y * 9) * (1 - up) + 0.022 * math.sin(a * 5 - y * 14)
            seat = 0.24 * math.exp(-((x - 0.02) ** 2 + (z - 0.24) ** 2) / 0.05) * (1 if y > 0 else 0)
            line.append((x * wide * fold, max(y * 0.92, -0.36) - seat, z * wide * fold - 0.18 * max(0.0, up - 0.45)))
        made.append(tube(line, 0.011, (0.66, 0.26, 0.07), CLOTH, spokes=8))
    made += [turned((0, 0.44, -0.10), [(0, 0), (0.06, 0), (0.05, 0.025), (0, 0.03)], (0.60, 0.22, 0.06), CLOTH), tube(arc((0, 0.47, -0.10), 0.07, 0, 180, 14), 0.016, (0.60, 0.22, 0.06), CLOTH)]
    return made


WHOLE = {
    "supply:food": food, "supply:medkit": medkit, "supply:serum": serum, "supply:fuel": fuel, "supply:ammo": ammo, "supply:bag": bag, "supply:repair": repair, "supply:attack": hammer, "supply:swap": swap,
    "material:wood": wood, "material:stone": stone, "material:steel": steel, "material:scrap": scrap, "material:parts": parts, "material:plastic": plastic, "material:cloth": cloth, "material:glass": glass, "material:electronics": electronics,
    "tool:axe1": stone_axe, "tool:axe2": iron_axe, "tool:axe3": lambda: moved(power_tool(), turn=(0, 0, 28)), "tool:pick1": stone_pick, "tool:pick2": iron_pick, "tool:pick3": air_pick, "tool:crowbar": crowbar_tool, "tool:cutter": lambda: moved(cutter_tool(), turn=(0, 0, 14)), "tool:wrench": pipe_wrench, "tool:spear": spear, "tool:pack": lambda: bag(DENIM, (0.20, 0.27, 0.42), CLOTH_RED),
    "stat:body": heart, "stat:power": fist, "stat:aim": target, "stat:speed": boot, "stat:will": shield, "stat:luck": clover,
    "crystal:white": lambda: crystal((0.80, 0.88, 0.95)), "crystal:blue": lambda: crystal((0.16, 0.50, 0.95)), "crystal:purple": lambda: crystal((0.55, 0.22, 0.90)), "crystal:gold": lambda: crystal((0.98, 0.66, 0.10)),
    "track:campfire": campfire, "track:engine": engine, "track:battery": battery,
    "part:pumpkin": pumpkin, "part:sickle": sickle, "part:pan": pan, "part:dumbbell": dumbbell, "part:knife": knife, "part:boxing": glove, "part:duck": duck,
    "part:saw_blade": saw_blade, "part:keyboard": keyboard, "part:brick": bricks, "part:steering": steering, "part:spring": lambda: moved(spring(), turn=(0, 0, -40)), "part:headlight": headlight, "part:nails": nails, "part:umbrella": umbrella,
    "part:glass_shard": shard, "part:sink": basin, "part:toilet_seat": seat, "part:battery": battery, "part:engine": engine, "part:bucket": bucket, "part:coil": coil, "mount:solar": solar, "facility:books": books,
    "facility:bear": bear, "facility:clock": clock, "facility:radio": radio, "facility:candle": candle, "facility:dartboard": dartboard, "facility:wall_lamp": wall_lamp, "facility:beanbag": beanbag,
    "part:mop": mop, "part:rebar": rebar, "part:pipe": pipe, "part:shower": shower, "part:exhaust": exhaust, "part:table_leg": table_leg, "part:plank": plank, "part:horn": horn, "part:scope": scope, "part:nailer": nailer, "part:receiver": receiver, "part:burner": burner,
    "part:gas_can": gas_bottle, "part:hydrant_cap": hydrant_cap, "part:tank_lid": tank_lid, "part:tv": television,
    "facility:cactus": cactus, "facility:globe": globe, "junk:bush": bush, "junk:tree": tree,
}

MORE = {}

# 换个更好认的角度，弧度。
VIEWS = {
    "part:pan": (-0.75, 0.35, 0), "part:sickle": (-0.25, 0.30, 0), "part:knife": (-0.25, 0.30, 0), "part:duck": (-0.30, 0.70, 0), "part:pumpkin": (-0.40, 0.40, 0),
    "part:saw_blade": (-0.35, 0.45, 0), "part:keyboard": (-0.80, 0.35, 0), "part:brick": (-0.45, 0.45, 0), "part:steering": (-0.35, 0.40, 0), "part:spring": (-0.25, 0.35, 0), "part:headlight": (-0.20, 0.65, 0), "part:nails": (-0.15, 0.25, 0), "part:umbrella": (-0.2, 0.3, 0),
    "part:glass_shard": (-0.15, 0.30, 0), "part:sink": (-0.65, 0.40, 0), "part:toilet_seat": (-0.75, 0.40, 0), "part:battery": (-0.42, 0.62, 0), "part:engine": (-0.42, 0.62, 0), "part:bucket": (-0.45, 0.45, 0), "part:coil": (-0.20, 0.40, 0), "part:boxing": (-0.35, 0.75, 0), "mount:solar": (-0.65, 0.55, 0), "part:dumbbell": (-0.35, 0.95, 0),
    "facility:bear": (-0.18, 0.40, 0), "facility:clock": (-0.20, 0.42, 0), "facility:radio": (-0.28, 0.40, 0), "facility:candle": (-0.35, 0.35, 0), "facility:dartboard": (-0.20, 0.42, 0), "facility:wall_lamp": (-0.12, 0.60, 0), "facility:beanbag": (-0.35, 0.45, 0),
    "part:mop": (-0.2, 0.3, 0), "part:rebar": (-0.2, 0.3, 0), "part:pipe": (-0.25, 0.35, 0), "part:shower": (-0.15, 0.35, 0), "part:exhaust": (-0.25, 0.30, 0), "part:table_leg": (-0.2, 0.3, 0), "part:plank": (-0.3, 0.35, 0), "part:horn": (-0.25, 0.70, 0), "part:scope": (-0.45, 0.55, 0), "part:nailer": (-0.25, 0.95, 0),
    "part:receiver": (-0.25, 1.05, 0), "part:burner": (-0.30, 0.90, 0), "part:gas_can": (-0.25, 0.30, 0), "part:hydrant_cap": (-0.45, 0.40, 0), "part:tank_lid": (-0.75, 0.40, 0), "part:tv": (-0.28, 0.45, 0),
    "stat:body": (-0.12, 0.30, 0), "stat:power": (-0.20, 0.40, 0), "stat:aim": (-0.20, 0.50, 0), "stat:will": (-0.15, 0.40, 0), "stat:luck": (-0.12, 0.20, 0), "stat:speed": (-0.25, 0.35, 0),
    "material:parts": (-0.30, 0.35, 0), "material:electronics": (-0.85, 0.50, 0), "material:glass": (-0.25, 0.25, 0),
    "tool:axe1": (-0.15, 0.30, 0), "tool:axe2": (-0.15, 0.30, 0), "tool:axe3": (-0.30, 0.35, 0), "tool:pick1": (-0.15, 0.30, 0), "tool:pick2": (-0.15, 0.30, 0), "tool:pick3": (-0.20, 0.35, 0), "tool:crowbar": (-0.15, 0.35, 0), "tool:cutter": (-0.25, 0.35, 0), "tool:wrench": (-0.15, 0.30, 0), "tool:spear": (-0.15, 0.25, 0), "supply:repair": (-0.12, 0.22, 0), "supply:attack": (-0.20, 0.40, 0), "supply:swap": (-0.20, 0.35, 0), "supply:serum": (-0.20, 0.30, 0),
}
