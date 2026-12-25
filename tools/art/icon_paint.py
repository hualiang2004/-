"""物品图标的精细渲染：把游戏里的方块圆柱换成带倒角、木板、螺丝、缝线、枝叶的真模型，
配上木纹、划痕、锈迹这些程序材质，用 Blender 的 Cycles 离线渲染。只影响图标，不影响游戏里的模型。

python3 icon_paint.py 部分.json 输出目录 [--size 288] [--spp 24] [图标名…]
部分.json 由 icon_export.gd 写出来。拼成大图用 icon_sheet.py。
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # 要在 bpy 后面
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

BOX, ROD, BALL, CONE, SLAB, WEDGE, FLARE, SOFT, ROUND = range(9)
PLAIN, WOOD, PAINT, METAL, CLOTH, RUBBER, GLASS, STONE, SKIN, LEAF, BRICK, BIRCH, GLOW, GEM, BARK, PRINT = range(16)
HERE = os.path.dirname(os.path.abspath(__file__))


# ---------- 材质 ----------

class Net:
    """少写几行节点代码。"""

    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.tree = self.mat.node_tree
        self.tree.nodes.clear()
        self.loc = self.attr("loc", "Vector")
        self.tint = self.attr("tint", "Color")
        self.wear = self.attr("wear", "Fac")

    def node(self, kind, **options):
        made = self.tree.nodes.new("ShaderNode" + kind)
        for name, value in options.items():
            setattr(made, name, value)
        return made

    def set(self, socket, value):
        if isinstance(value, bpy.types.NodeSocket):
            self.tree.links.new(value, socket)
        elif value is not None:
            if socket.type == "RGBA" and len(value) == 3:
                value = (*value, 1.0)
            socket.default_value = value

    def attr(self, name, out):
        return self.node("Attribute", attribute_name=name).outputs[out]

    def math(self, how, a, b=None, c=None, clamp=False):
        made = self.node("Math", operation=how, use_clamp=clamp)
        for i, value in enumerate((a, b, c)):
            if value is not None:
                self.set(made.inputs[i], value)
        return made.outputs[0]

    def stretch(self, scale, vector=None):
        made = self.node("VectorMath", operation="MULTIPLY")
        self.set(made.inputs[0], vector or self.loc)
        made.inputs[1].default_value = scale
        return made.outputs[0]

    def noise(self, scale, detail=4.0, rough=0.55, bend=0.0, vector=None):
        made = self.node("TexNoise")
        self.set(made.inputs["Vector"], vector or self.loc)
        for name, value in (("Scale", scale), ("Detail", detail), ("Roughness", rough), ("Distortion", bend)):
            made.inputs[name].default_value = value
        return made.outputs[0]

    def bent(self, amount):
        """坐标揉一揉，规则的格子就不规则了。"""
        made = self.node("TexNoise")
        self.set(made.inputs["Vector"], self.loc)
        made.inputs["Scale"].default_value = 2.6
        away = self.node("VectorMath", operation="MULTIPLY_ADD")
        self.set(away.inputs[0], made.outputs[1])
        away.inputs[1].default_value = (amount,) * 3
        self.set(away.inputs[2], self.loc)
        return away.outputs[0]

    def cells(self, scale, feature="F1", vector=None, out="Distance"):
        made = self.node("TexVoronoi", feature=feature)
        self.set(made.inputs["Vector"], vector or self.loc)
        made.inputs["Scale"].default_value = scale
        return made.outputs[out]

    def step(self, value, low, high):
        made = self.node("MapRange", interpolation_type="SMOOTHSTEP")
        self.set(made.inputs[0], value)
        made.inputs[1].default_value = low
        made.inputs[2].default_value = high
        return made.outputs[0]

    def mix(self, share, a, b, how="MIX"):
        made = self.node("Mix", data_type="RGBA", blend_type=how)
        self.set(made.inputs[0], share)
        self.set(made.inputs[6], a)
        self.set(made.inputs[7], b)
        return made.outputs[2]

    def scale(self, color, amount):
        """整体变亮变暗，amount 可以大于 1。"""
        made = self.node("VectorMath", operation="SCALE")
        self.set(made.inputs[0], color)
        self.set(made.inputs["Scale"], amount)
        return made.outputs[0]

    def edge(self, radius=0.045):
        """棱边：磨圆以后的法线和原来差多少。"""
        round_ = self.node("Bevel", samples=5)
        round_.inputs[0].default_value = radius
        facing = self.node("NewGeometry").outputs["Normal"]
        dot = self.node("VectorMath", operation="DOT_PRODUCT")
        self.set(dot.inputs[0], round_.outputs[0])
        self.set(dot.inputs[1], facing)
        off = self.step(self.math("SUBTRACT", 1.0, dot.outputs["Value"]), 0.01, 0.14)
        return self.math("MAXIMUM", off, self.wear)

    def hollow(self, distance=0.16):
        """凹处：0 露在外面，1 在缝里。"""
        made = self.node("AmbientOcclusion", samples=5)
        made.inputs["Distance"].default_value = distance
        return self.step(self.math("SUBTRACT", 1.0, made.outputs["AO"]), 0.15, 0.85)

    def bump(self, height, strength, distance=0.02, under=None):
        made = self.node("Bump")
        made.inputs["Strength"].default_value = strength
        made.inputs["Distance"].default_value = distance
        self.set(made.inputs["Height"], height)
        if under is not None:
            self.set(made.inputs["Normal"], under)
        return made.outputs[0]

    def finish(self, color, rough=0.6, metal=0.0, normal=None, **more):
        shader = self.node("BsdfPrincipled")
        self.set(shader.inputs["Base Color"], color)
        self.set(shader.inputs["Roughness"], rough)
        self.set(shader.inputs["Metallic"], metal)
        if normal is not None:
            self.set(shader.inputs["Normal"], normal)
        for name, value in more.items():
            self.set(shader.inputs[name.replace("_", " ")], value)
        out = self.node("OutputMaterial")
        self.tree.links.new(shader.outputs[0], out.inputs[0])
        return self.mat


RUSTY = (0.20, 0.055, 0.016)
GRIME = (0.030, 0.022, 0.018)


def _wood(net, bark=False):
    grain = net.noise(4.0, 6, 0.62, 0.9, net.stretch((0.55, 7.0, 7.0)))
    fine = net.noise(9.0, 3, 0.7, 0.0, net.stretch((0.5, 14.0, 14.0)))
    patch = net.noise(1.6, 2)
    tone = net.math("ADD", net.math("MULTIPLY", net.step(grain, 0.30, 0.70), 0.75), net.math("MULTIPLY", fine, 0.40))
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", tone, 0.95), 0.42))
    crack = net.step(net.noise(5.0, 5, 0.6, 1.2, net.stretch((0.35, 5.0, 5.0))), 0.63, 0.70)
    color = net.mix(net.math("MULTIPLY", crack, 0.75), color, GRIME)
    color = net.mix(net.step(patch, 0.45, 0.75), color, net.mix(0.55, color, (0.42, 0.33, 0.24)))
    bright = net.scale(net.mix(0.35, net.tint, (0.75, 0.52, 0.30)), 1.45)
    color = net.mix(net.math("MULTIPLY", net.edge(), net.step(patch, 0.30, 0.55)), color, bright)
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.85), color, GRIME)
    height = net.math("SUBTRACT", tone, net.math("MULTIPLY", crack, 1.2))
    return net.finish(color, 0.62, 0.0, net.bump(height, 0.55, 0.018))


def _bark(net):
    ridge = net.cells(5.0, "DISTANCE_TO_EDGE", net.stretch((0.30, 1.6, 1.6)))
    rough = net.noise(6.0, 6, 0.65)
    height = net.math("ADD", net.step(ridge, 0.0, 0.22), net.math("MULTIPLY", rough, 0.6))
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", height, 0.62), 0.12))
    color = net.mix(net.step(net.noise(2.2, 4), 0.58, 0.70), color, (0.10, 0.14, 0.045))
    return net.finish(color, 0.85, 0.0, net.bump(height, 1.0, 0.035))


def _paint(net):
    big = net.noise(2.6, 5, 0.6)
    small = net.noise(11.0, 5, 0.7)
    scratch = net.step(net.noise(3.0, 2, 0.5, 0.0, net.stretch((1.0, 26.0, 3.0))), 0.71, 0.74)
    hollow = net.hollow()
    edge = net.edge()
    chip = net.step(net.math("ADD", net.math("MULTIPLY", edge, 0.42), net.math("ADD", net.math("MULTIPLY", small, 0.55), net.math("MULTIPLY", big, 0.35))), 0.70, 0.74)
    halo = net.step(net.math("ADD", net.math("MULTIPLY", edge, 0.42), net.math("ADD", net.math("MULTIPLY", small, 0.55), net.math("MULTIPLY", big, 0.35))), 0.60, 0.74)
    coat = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", big, 0.55), 0.72))
    coat = net.mix(net.math("MULTIPLY", scratch, 0.35), coat, net.scale(net.tint, 1.7))
    coat = net.mix(net.math("MULTIPLY", halo, 0.65), coat, RUSTY)
    bare = net.mix(net.step(small, 0.42, 0.62), (0.42, 0.42, 0.44), RUSTY)
    color = net.mix(chip, coat, bare)
    # 锈水从上往下淌。
    drip = net.step(net.noise(3.2, 3, 0.6, 0.0, net.stretch((5.0, 5.0, 0.8), net.node("NewGeometry").outputs["Position"])), 0.62, 0.78)
    color = net.mix(net.math("MULTIPLY", drip, 0.40), color, RUSTY)
    color = net.mix(net.math("MULTIPLY", hollow, 0.80), color, GRIME)
    height = net.math("SUBTRACT", net.math("MULTIPLY", small, 0.12), net.math("ADD", chip, net.math("MULTIPLY", scratch, 0.4)))
    return net.finish(color, net.math("ADD", net.math("MULTIPLY", small, 0.30), 0.22), net.math("MULTIPLY", chip, 0.75),
        net.bump(height, 0.55, 0.012), Coat_Weight=0.25, Coat_Roughness=0.2)


def _metal(net):
    brush = net.noise(7.0, 4, 0.7, 0.0, net.stretch((0.4, 22.0, 9.0)))
    big = net.noise(2.4, 5, 0.6)
    small = net.noise(12.0, 5, 0.7)
    scratch = net.step(net.noise(3.4, 2, 0.5, 0.0, net.stretch((24.0, 1.2, 3.0))), 0.70, 0.73)
    hollow = net.hollow()
    edge = net.edge()
    rust = net.step(net.math("ADD", net.math("ADD", net.math("MULTIPLY", big, 0.7), net.math("MULTIPLY", small, 0.30)), net.math("MULTIPLY", hollow, 0.22)), 0.60, 0.70)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", brush, 0.8), 0.75))
    color = net.mix(net.math("MULTIPLY", net.math("MAXIMUM", edge, scratch), 0.75), color, net.scale(net.mix(0.5, net.tint, (0.8, 0.8, 0.84)), 1.5))
    rusty = net.mix(net.step(small, 0.35, 0.65), RUSTY, (0.38, 0.14, 0.045))
    color = net.mix(net.math("MULTIPLY", rust, 0.85), color, rusty)
    color = net.mix(net.math("MULTIPLY", hollow, 0.75), color, GRIME)
    rough = net.math("ADD", net.math("MULTIPLY", brush, 0.22), net.math("ADD", net.math("MULTIPLY", rust, 0.45), 0.20))
    height = net.math("ADD", net.math("MULTIPLY", brush, 0.16), net.math("SUBTRACT", net.math("MULTIPLY", net.math("MULTIPLY", rust, small), 0.9), net.math("MULTIPLY", scratch, 0.5)))
    return net.finish(color, rough, net.math("SUBTRACT", 0.80, net.math("MULTIPLY", rust, 0.75)), net.bump(height, 0.5, 0.012))


def _cloth(net):
    def thread(axis):
        made = net.node("TexWave", bands_direction=axis)
        net.set(made.inputs["Vector"], net.loc)
        made.inputs["Scale"].default_value = 15.0
        made.inputs["Distortion"].default_value = 0.8
        return made.outputs[1]
    weave = net.math("MAXIMUM", thread("X"), net.math("MAXIMUM", thread("Y"), thread("Z")))
    fold = net.noise(2.3, 3, 0.5, 0.8)
    stain = net.noise(3.2, 5, 0.65)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", weave, 0.30), net.math("ADD", net.math("MULTIPLY", fold, 0.7), 0.42)))
    color = net.mix(net.math("MULTIPLY", net.edge(0.06), 0.40), color, net.scale(net.mix(0.3, net.tint, (0.7, 0.62, 0.5)), 1.35))
    color = net.mix(net.math("MULTIPLY", net.step(stain, 0.58, 0.72), 0.42), color, (0.09, 0.055, 0.032))
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.75), color, net.scale(net.tint, 0.12))
    height = net.math("ADD", net.math("MULTIPLY", weave, 0.22), fold)
    return net.finish(color, 0.88, 0.0, net.bump(height, 0.65, 0.05), Sheen_Weight=0.35)


def _rubber(net):
    dust = net.noise(4.0, 6, 0.7)
    base = net.scale(net.mix(0.5, net.tint, (0.045, 0.045, 0.052)), net.math("ADD", net.math("MULTIPLY", dust, 0.9), 0.6))
    color = net.mix(net.math("MULTIPLY", net.edge(), 0.60), base, (0.17, 0.17, 0.19))
    color = net.mix(net.math("MULTIPLY", net.step(dust, 0.52, 0.70), 0.45), color, (0.16, 0.12, 0.085))
    return net.finish(color, 0.48, 0.0, net.bump(net.noise(24.0, 3), 0.25, 0.01))


def _glass(net):
    smear = net.noise(3.0, 5, 0.65, 0.6, net.stretch((1.0, 3.0, 1.0)))
    scratch = net.step(net.noise(3.0, 2, 0.5, 0.0, net.stretch((2.0, 24.0, 2.0))), 0.68, 0.70)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", smear, 0.8), 0.6))
    color = net.mix(net.math("MAXIMUM", net.math("MULTIPLY", net.edge(), 0.8), net.math("MULTIPLY", scratch, 0.4)), color, (0.75, 0.92, 1.0))
    return net.finish(color, net.math("ADD", net.math("MULTIPLY", net.step(smear, 0.5, 0.7), 0.25), 0.05), 0.0,
        net.bump(smear, 0.10, 0.02), Coat_Weight=1.0, Coat_Roughness=0.03, Transmission_Weight=0.25)


def _stone(net):
    grain = net.noise(9.0, 8, 0.75)
    big = net.noise(2.0, 4, 0.6)
    vein = net.math("MAXIMUM", net.step(net.cells(1.7, "DISTANCE_TO_EDGE", net.bent(0.45)), 0.0, 0.035), net.step(big, 0.42, 0.52))
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", grain, 0.95), net.math("ADD", net.math("MULTIPLY", big, 0.6), 0.20)))
    color = net.mix(net.math("MULTIPLY", net.math("SUBTRACT", 1.0, vein), 0.55), color, GRIME)
    color = net.mix(net.math("MULTIPLY", net.edge(0.05), 0.65), color, net.scale(net.mix(0.4, net.tint, (0.7, 0.66, 0.6)), 1.5))
    color = net.mix(net.math("MULTIPLY", net.step(net.noise(3.0, 5, 0.7), 0.60, 0.70), 0.60), color, (0.10, 0.13, 0.04))
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.7), color, GRIME)
    height = net.math("ADD", net.math("MULTIPLY", grain, 0.8), net.math("MULTIPLY", vein, 0.6))
    return net.finish(color, 0.85, 0.0, net.bump(height, 0.8, 0.03))


def _plain(net):
    big = net.noise(2.6, 5, 0.6)
    small = net.noise(13.0, 4, 0.7)
    scuff = net.step(net.noise(3.0, 3, 0.6, 0.0, net.stretch((1.5, 18.0, 3.0))), 0.62, 0.68)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", big, 0.55), net.math("ADD", net.math("MULTIPLY", small, 0.22), 0.62)))
    color = net.mix(net.math("MULTIPLY", net.math("MAXIMUM", net.math("MULTIPLY", net.edge(), 0.7), net.math("MULTIPLY", scuff, 0.35)), 0.7), color, net.scale(net.mix(0.4, net.tint, (0.8, 0.8, 0.8)), 1.35))
    color = net.mix(net.math("MULTIPLY", net.step(big, 0.56, 0.72), 0.30), color, (0.12, 0.08, 0.05))
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.75), color, net.scale(net.tint, 0.10))
    return net.finish(color, net.math("ADD", net.math("MULTIPLY", small, 0.35), 0.25), 0.0, net.bump(small, 0.18, 0.01),
        Coat_Weight=0.2, Coat_Roughness=0.25)


def _skin(net):
    tone = net.noise(4.0, 4)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", tone, 0.5), 0.72))
    color = net.mix(net.math("MULTIPLY", net.hollow(0.1), 0.8), color, (0.22, 0.05, 0.03))
    return net.finish(color, 0.5, 0.0, net.bump(net.cells(26.0), 0.25, 0.01), Subsurface_Weight=0.2, Subsurface_Scale=0.05)


def _leaf(net):
    tone = net.noise(3.0, 3)
    vein = net.noise(8.0, 3, 0.6, 0.4, net.stretch((0.6, 5.0, 5.0)))
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", tone, 1.0), net.math("ADD", net.math("MULTIPLY", vein, 0.5), 0.30)))
    color = net.mix(net.math("MULTIPLY", net.edge(0.03), 0.4), color, net.scale(net.mix(0.4, net.tint, (0.6, 0.65, 0.12)), 1.5))
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.6), color, net.scale(net.tint, 0.12))
    return net.finish(color, 0.45, 0.0, net.bump(vein, 0.4, 0.015), Transmission_Weight=0.05)


def _brick(net):
    grain = net.noise(12.0, 6, 0.75)
    patch = net.noise(2.4, 3)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", grain, 0.9), net.math("ADD", net.math("MULTIPLY", patch, 0.7), 0.18)))
    color = net.mix(net.math("MULTIPLY", net.edge(), 0.55), color, net.scale(net.mix(0.4, net.tint, (0.75, 0.55, 0.42)), 1.35))
    color = net.mix(net.math("MULTIPLY", net.hollow(), 0.8), color, GRIME)
    return net.finish(color, 0.9, 0.0, net.bump(grain, 0.9, 0.025))


def _birch(net):
    dash = net.step(net.noise(4.0, 4, 0.6, 0.3, net.stretch((5.0, 0.8, 0.8))), 0.60, 0.66)
    color = net.mix(dash, net.scale(net.tint, 1.0), GRIME)
    return net.finish(color, 0.8, 0.0, net.bump(net.math("SUBTRACT", 1.0, dash), 0.5, 0.02))


def _glow(net):
    """自己发光的东西。中间比边上亮，用伽马提亮，不掺白，火才不会发粉。"""
    facing = net.node("LayerWeight")
    facing.inputs[0].default_value = 0.35
    flow = net.noise(3.0, 4, 0.6, 0.8)
    light = net.node("Gamma")
    net.set(light.inputs[0], net.tint)
    net.set(light.inputs[1], net.math("ADD", net.math("MULTIPLY", facing.outputs[1], 0.75), 0.42))
    shine = net.node("Emission")
    net.set(shine.inputs[0], net.scale(light.outputs[0], net.math("ADD", net.math("MULTIPLY", flow, 0.7), 0.62)))
    net.tree.links.new(shine.outputs[0], net.node("OutputMaterial").inputs[0])
    return net.mat


def _gem(net):
    inside = net.noise(2.2, 4, 0.6, 1.4)
    crack = net.step(net.cells(2.6, "DISTANCE_TO_EDGE"), 0.0, 0.035)
    facing = net.node("LayerWeight")
    facing.inputs[0].default_value = 0.4
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", inside, 1.3), 0.35))
    color = net.mix(net.math("MULTIPLY", net.math("SUBTRACT", 1.0, crack), 0.5), color, net.scale(net.mix(0.6, net.tint, (1, 1, 1)), 1.3))
    color = net.mix(net.math("MULTIPLY", net.edge(0.035), 0.85), color, net.mix(0.7, net.tint, (1, 1, 1)))
    shine = net.scale(net.tint, net.math("MULTIPLY", net.step(inside, 0.42, 0.75), 0.75))
    return net.finish(color, 0.08, 0.0, None, Emission_Color=shine, Emission_Strength=1.0, Coat_Weight=1.0,
        Coat_Roughness=0.03, Transmission_Weight=0.25, IOR=1.7)


def _print(net):
    """印上去的标记：图纸线、标签。颜色准，只有一点磨损。"""
    small = net.noise(12.0, 5, 0.7)
    color = net.scale(net.tint, net.math("ADD", net.math("MULTIPLY", small, 0.45), 0.72))
    color = net.mix(net.step(small, 0.66, 0.72), color, net.scale(net.tint, 0.45))
    return net.finish(color, 0.55)


def _foliage():
    """游戏里的叶子贴图。"""
    net = Net("leafcard")
    image = net.node("TexImage", image=bpy.data.images.load(os.path.join(HERE, "../../assets/paint/leaves.png")))
    net.set(image.inputs[0], net.node("UVMap").outputs[0])
    color = net.mix(1.0, image.outputs[0], net.scale(net.tint, 1.5), "MULTIPLY")
    return net.finish(color, 0.6, 0.0, None, Alpha=image.outputs[1])


def _gear(title):
    net = Net(title)
    image = net.node("TexImage", image=bpy.data.images.load(os.path.join(HERE, "../../assets/people/%s.png" % title)))
    image.image.alpha_mode = "CHANNEL_PACKED"  # 透明度里存的是粗糙度
    net.set(image.inputs[0], net.node("UVMap").outputs[0])
    color = net.scale(image.outputs[0], 1.45)
    small = net.noise(14.0, 5, 0.7)
    scratch = net.step(net.noise(3.0, 2, 0.5, 0.0, net.stretch((1.0, 20.0, 4.0))), 0.66, 0.69)
    color = net.scale(color, net.math("ADD", net.math("MULTIPLY", small, 0.7), 0.65))
    color = net.mix(net.math("MULTIPLY", net.math("MAXIMUM", net.math("MULTIPLY", net.edge(0.03), 0.6), net.math("MULTIPLY", scratch, 0.4)), 0.7), color, net.scale(net.mix(0.5, color, (0.7, 0.7, 0.72)), 1.3))
    color = net.mix(net.math("MULTIPLY", net.hollow(0.1), 0.7), color, GRIME)
    luster = 0.55 if "cloth" not in title and "suit" not in title else 0.0
    return net.finish(color, net.math("ADD", net.math("MULTIPLY", small, 0.35), 0.28 if luster else 0.6), luster * 0.6, net.bump(small, 0.35, 0.012))


_MAKERS = {PLAIN: _plain, WOOD: _wood, PAINT: _paint, METAL: _metal, CLOTH: _cloth, RUBBER: _rubber, GLASS: _glass,
    STONE: _stone, SKIN: _skin, LEAF: _leaf, BRICK: _brick, BIRCH: _birch, GLOW: _glow, GEM: _gem, BARK: _bark, PRINT: _print}
_made = {}
# 游戏里 12 到 15 号材质是树皮、新车漆、镀铬、瓦片，和这里的编号对不上，换成最像的。
GAME = {12: BARK, 13: PAINT, 14: METAL, 15: BRICK}


def material(kind):
    if kind not in _made:
        if isinstance(kind, int):
            _made[kind] = _MAKERS[kind](Net("kind%d" % kind))
        else:
            _made[kind] = _foliage() if kind == "leafcard" else _gear(kind)
    return _made[kind]


# ---------- 形状 ----------

def linear(color):
    return [((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in color]


class Heap:
    """攒一个图标的所有面，最后合成一个网格。"""

    def __init__(self, seed):
        self.dice = random.Random(seed)
        self.tires = self.leafy = True
        self.points, self.faces, self.loc, self.tint, self.wear, self.kinds = [], [], [], [], [], []

    def add(self, points, faces, pose, color, kind, worn=(), loc=None):
        first = len(self.points)
        spread = np.ptp(np.array(points), axis=0)
        order = list(np.argsort(-spread, kind="stable"))
        shift = [self.dice.uniform(-40, 40) for _ in range(3)]
        for i, p in enumerate(points):
            self.points.append(pose @ Vector(p))
            q = loc[i] if loc else p
            self.loc.append([q[order[k]] + shift[k] for k in range(3)])
        self.faces.extend([[first + i for i in face] for face in faces])
        self.kinds.extend([kind] * len(faces))
        self.tint.extend([linear(color)] * len(points))
        self.wear.extend([1.0 if i in worn else 0.0 for i in range(len(points))])

    def solid(self, bm, pose, color, kind, loc=None):
        bm.verts.index_update()
        self.add([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], pose, color, kind, loc=loc)
        bm.free()

    def build(self):
        mesh = bpy.data.meshes.new("icon")
        mesh.from_pydata(self.points, [], self.faces)
        slots = {}
        index = []
        for kind in self.kinds:
            if kind not in slots:
                slots[kind] = len(slots)
                mesh.materials.append(material(kind))
            index.append(slots[kind])
        mesh.polygons.foreach_set("material_index", index)
        mesh.attributes.new("loc", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", np.array(self.loc, "f").ravel())
        mesh.attributes.new("tint", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[np.array(self.tint, "f"), np.ones(len(self.tint), "f")].ravel())
        mesh.attributes.new("wear", "FLOAT", "POINT").data.foreach_set("value", np.array(self.wear, "f"))
        mesh.validate()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(34))
        made = bpy.data.objects.new("icon", mesh)
        bpy.context.scene.collection.objects.link(made)
        return made


def bend(value, power):
    return math.copysign(abs(value) ** power, value)


def shape_box(size, bevel, segments=3):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((*size, 1.0)))
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.42), segments=segments, profile=0.6, affect="EDGES")
    return bm


def shape_turned(profile, size, spokes=56):
    """沿 Y 轴转一圈的轮廓，轮廓是 [(半径, 高)…]，单位是 size 的几分之几。"""
    bm = bmesh.new()
    rows = []
    for radius, high in profile:
        if radius < 1e-5:
            rows.append([bm.verts.new((0, high * size[1], 0))])
        else:
            rows.append([bm.verts.new((radius * math.cos(math.tau * j / spokes) * size[0], high * size[1], radius * math.sin(math.tau * j / spokes) * size[2])) for j in range(spokes)])
    for low, top in zip(rows, rows[1:]):
        for j in range(spokes):
            k = (j + 1) % spokes
            ring = [low[j % len(low)], top[j % len(top)], top[k % len(top)], low[k % len(low)]]
            ring = list(dict.fromkeys(ring))
            if len(ring) > 2:
                bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    return bm


def shape_pillow(size, soft, dented=0.0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=64, v_segments=32, radius=1.0)
    for v in bm.verts:
        x, z, y = v.co
        flat = math.hypot(x, z) or 1e-6
        up = bend(max(-1, min(1, y)), soft)
        out = max(0.0, 1.0 - y * y) ** 0.5
        v.co = (bend(out, soft) * bend(x / flat, soft) * size[0] * 0.5, up * size[1] * 0.5, bend(out, soft) * bend(z / flat, soft) * size[2] * 0.5)
        if dented:
            v.co *= 1.0 + dented * noise.noise(v.co * 3.0 + Vector((size[0] * 9, 0, 0)))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    return bm


def shape_rock(size, seed):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=0.5)
    for v in bm.verts:
        at = v.co * 2.0
        # 几刀平面切出棱角，再加细碎的起伏。
        far = 1.0
        for i in range(16):
            way = Vector(noise.noise_vector(Vector((i * 7.3 + seed, i * 1.7, seed * 0.37)))).normalized()
            reach = at.normalized().dot(way)
            if reach > 0.05:
                far = min(far, (0.80 + 0.14 * noise.noise(Vector((i * 3.1, seed, 0)))) / reach)
        at = at.normalized() * far * (1.0 + 0.05 * noise.fractal(at * 3.0 + Vector((seed, 0, 0)), 1.0, 2.0, 4))
        v.co = Vector((at.x * size[0], at.y * size[1], at.z * size[2])) * 0.55
    return bm


def shape_taper(size, thin, narrow):
    bm = shape_box((1, 1, 1), 0.0)
    for v in bm.verts:
        up = v.co.y > 0
        v.co = (v.co.x * size[0] * (thin if up else 1.0), v.co.y * size[1], v.co.z * size[2] * (1.0 if up else narrow))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(size[0] * thin * 0.4, 0.012), segments=2, profile=0.6, affect="EDGES")
    return bm


# ---------- 自动加细节 ----------

def tone(color, amount):
    return [max(0.0, min(1.0, c * amount)) for c in color]


def screw(heap, pose, radius, color=(0.62, 0.62, 0.64)):
    """朝 +Y 的一颗一字螺丝。"""
    heap.solid(shape_turned([(0, -0.5), (0.5, -0.5), (0.5, 0.1), (0.38, 0.5), (0, 0.5)], (radius * 2, radius * 0.9, radius * 2), 18), pose, color, METAL)
    turn = Matrix.Rotation(heap.dice.uniform(0, math.pi), 4, "Y")
    heap.solid(shape_box((radius * 1.5, radius * 0.25, radius * 0.34), 0), pose @ Matrix.Translation((0, radius * 0.42, 0)) @ turn, (0.05, 0.05, 0.05), RUBBER)


def fur(heap, part, scale, pose):
    """绒毛：椭球表面一根根往下顺的短毛。"""
    size, count, long = [s * scale for s in part["fur"][0]], part["fur"][1], part["fur"][2] * scale
    dice = heap.dice
    heap.solid(shape_pillow(size, 1.0), pose, tone(part["color"], 0.75), CLOTH)
    points, faces, loc, shades = [], [], [], []
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        spin = i * 2.39996
        out = Vector((math.cos(spin) * math.sqrt(1 - y * y), y, math.sin(spin) * math.sqrt(1 - y * y)))
        root = Vector([out[k] * size[k] * 0.495 for k in range(3)])
        way = (out + Vector((dice.uniform(-0.5, 0.5), dice.uniform(-1.1, -0.1), dice.uniform(-0.5, 0.5)))).normalized() * long * dice.uniform(0.6, 1.2)
        side = way.cross(out).normalized() * long * 0.13
        first = len(points)
        points += [root - side, root + side, root + way * 0.6 + side * 0.7, root + way * 0.6 - side * 0.7, root + way]
        loc += [(0, 0, i * 0.3)] * 5
        faces += [[first, first + 1, first + 2, first + 3], [first + 3, first + 2, first + 4]]
        shades.append(dice.uniform(0.7, 1.35))
    begin = len(heap.tint)
    heap.add(points, faces, pose, part["color"], PRINT, loc=loc)
    base = heap.tint[begin]
    for i, shade in enumerate(shades):
        for j in range(5):
            heap.tint[begin + i * 5 + j] = [c * shade * (0.75 if j < 2 else 1.15) for c in base]


def leaves(heap, pose, size, color, count, long=0.17):
    """椭球外面铺一层叶子。"""
    points, faces, loc = [], [], []
    heap.solid(shape_pillow([s * 0.52 for s in size], 1.0, 0.25), pose, tone(color, 0.35), CLOTH)
    dice = heap.dice
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        spin = i * 2.39996 + dice.uniform(-0.3, 0.3)
        out = Vector((math.cos(spin) * math.sqrt(1 - y * y), y, math.sin(spin) * math.sqrt(1 - y * y)))
        root = Vector([out[k] * size[k] * 0.5 * dice.uniform(0.50, 0.96) for k in range(3)])
        side = out.cross(Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-1, 1)))).normalized()
        ahead = (side.cross(out) * 0.8 + out * dice.uniform(0.35, 0.9) + Vector((0, 0.15, 0))).normalized()
        up = side.cross(ahead)
        length = long * dice.uniform(0.75, 1.25)
        first = len(points)
        for along, wide, lift in ((0, 0, 0), (0.35, 0.30, 0.10), (0.35, 0, -0.02), (0.35, -0.30, 0.10), (0.72, 0.22, 0.02), (0.72, 0, -0.10), (0.72, -0.22, 0.02), (1.0, 0, -0.20)):
            points.append(root + ahead * along * length + side * wide * length + up * lift * length)
            loc.append((along * length, wide * length, i * 0.37))
        faces += [[first + a for a in f] for f in ((0, 1, 2), (0, 2, 3), (1, 4, 5, 2), (2, 5, 6, 3), (4, 7, 5), (5, 7, 6))]
    tint = len(heap.tint)
    heap.add(points, faces, pose, color, LEAF, loc=loc)
    for i in range(count):
        shade = dice.uniform(0.65, 1.45)
        for j in range(8):
            heap.tint[tint + i * 8 + j] = [c * shade for c in heap.tint[tint]] if i else heap.tint[tint + j]


def draw(heap, part, pose, plain=False):
    """画一个部分。plain 是不再自动加东西。"""
    size, color, shape = part["size"], part["color"], part["shape"]
    kind = GLOW if part.get("glow") else part["kind"]
    smallest = min(size)
    order = sorted(range(3), key=lambda i: -size[i])
    long, wide, thin = (size[i] for i in order)
    axes = Matrix.Identity(3)
    plain = plain or part.get("plain")
    if shape in (BOX, SLAB):
        if kind == WOOD and wide > 0.26 and not plain:
            _planks(heap, pose, size, color, order)
            return
        if kind == BRICK and long > 0.5 and not plain:
            _bricks(heap, pose, size, color)
            return
        bevel = min(0.030, smallest * 0.26)
        heap.solid(shape_box(size, bevel), pose, color, kind)
        if plain or kind not in (PAINT, METAL, PLAIN) or wide < 0.42:
            return
        for axis in range(3):
            rest = [i for i in range(3) if i != axis]
            if min(size[i] for i in rest) < 0.42:
                continue
            for side in (-1, 1):
                # 朝外的面：镶一块凸起的板，四角上螺丝。
                spin = Matrix.Rotation(0 if side > 0 else math.pi, 3, Vector(axes[rest[0]])) @ _to_up(axis)
                face = pose @ Matrix.Translation(Vector(axes[axis]) * side * size[axis] * 0.5)
                margin = 0.10 if min(size[i] for i in rest) > 0.6 else 0.07
                plate = [0.0, 0.0, 0.0]
                plate[axis] = 0.022
                for i in rest:
                    plate[i] = size[i] - margin * 2
                heap.solid(shape_box(plate, 0.010, 2), face, tone(color, 0.94), kind)
                if min(size[i] for i in rest) > 0.55 and thin > 0.05:
                    for a in (-1, 1):
                        for b in (-1, 1):
                            at = Vector((0, 0, 0))
                            at[rest[0]] = a * (size[rest[0]] * 0.5 - margin * 0.52)
                            at[rest[1]] = b * (size[rest[1]] * 0.5 - margin * 0.52)
                            screw(heap, face @ Matrix.Translation(at) @ spin.to_4x4(), 0.021)
        return
    if shape == ROD:
        around = max(size[0], size[2])
        if kind == RUBBER and heap.tires and around > 0.35 and around * 0.12 < size[1] < around and not plain:
            _tire(heap, pose, size, color)
            return
        if size[1] < 0.03 or plain or around < 0.10:
            heap.solid(shape_turned([(0, -0.5), (0.45, -0.5), (0.5, -0.44), (0.5, 0.44), (0.45, 0.5), (0, 0.5)], size, 40), pose, color, kind)
            return
        lip = min(0.018 / size[1], 0.2)
        rim = 0.5 - min(0.02 / around, 0.1)
        rows = [(0, -0.5), (rim, -0.5), (0.5, -0.5 + lip)]
        if kind in (METAL, PAINT, PLAIN, RUBBER) and size[1] > 0.22:
            deep = 0.5 - min(0.014 / around, 0.06)
            for at in (-0.5 + 0.055 / size[1], 0.5 - 0.055 / size[1]):
                w = 0.012 / size[1]
                rows += [(0.5, at - w * 1.6), (deep, at - w * 0.6), (deep, at + w * 0.6), (0.5, at + w * 1.6)]
        rows += [(0.5, 0.5 - lip), (rim, 0.5), (0, 0.5)]
        if kind in (METAL, PAINT) and around > 0.3:
            # 顶上凹下去一圈，像盖子。
            rows = [(0, -0.5)] + rows[1:-1] + [(rim * 0.86, 0.5), (rim * 0.82, 0.5 - min(0.03 / size[1], 0.2)), (0, 0.5 - min(0.03 / size[1], 0.2))]
        heap.solid(shape_turned(rows, size), pose, color, kind)
        return
    if shape == CONE:
        heap.solid(shape_turned([(0, -0.5), (0.47, -0.5), (0.5, -0.47), (0.06, 0.48), (0.03, 0.5), (0, 0.5)], size), pose, color, kind)
        return
    if shape == BALL:
        if kind == STONE:
            heap.solid(shape_rock(size, heap.dice.uniform(0, 90)), pose, color, kind)
        elif kind == LEAF and heap.leafy and smallest > 0.16 and not plain:
            leaves(heap, pose, [s * 1.05 for s in size], color, int(90 + 240 * long * wide), 0.10 + 0.10 * smallest)
        else:
            heap.solid(shape_pillow(size, 1.0, 0.04 if kind in (CLOTH, LEAF) else 0.0), pose, color, kind)
        return
    if shape in (SOFT, ROUND):
        soft = 0.42 if shape == SOFT else 0.22
        heap.solid(shape_pillow(size, soft, 0.05 if shape == SOFT else 0.0), pose, color, kind)
        if kind == CLOTH and wide > 0.3 and thin > 0.08 and not plain:
            # 接缝的滚边。
            axis = order[2]
            rope = list(size)
            rope[axis] = 0.030
            for i in order[:2]:
                rope[i] = size[i] + 0.022
            heap.solid(shape_pillow(rope, 0.30), pose, tone(color, 0.72), kind)
        return
    heap.solid(shape_taper(size, 0.10, 1.0 if shape == WEDGE else 0.42), pose, color, kind)


def _tire(heap, pose, size, color):
    """轮胎：两圈花纹块、胎侧的凸圈。中间是空的，轮毂由后面的部分画。"""
    wide = size[1]
    heap.solid(shape_turned([(0.30, -0.40), (0.33, -0.48), (0.40, -0.50), (0.41, -0.47), (0.44, -0.47), (0.465, -0.40), (0.468, 0.40), (0.44, 0.47), (0.41, 0.47),
        (0.40, 0.50), (0.33, 0.48), (0.30, 0.40), (0.30, -0.40)], size, 72), pose, color, RUBBER)
    heap.solid(shape_turned([(0, -0.30), (0.31, -0.30), (0.31, 0.30), (0, 0.30)], size, 48), pose, (0.12, 0.12, 0.13), METAL)
    count = 26
    for i in range(count):
        for row, side in enumerate((-1, 0, 1)):
            turn = Matrix.Rotation(math.tau * (i + 0.5 * (row % 2)) / count, 4, "Y")
            block = shape_box((size[0] * 0.05, wide * (0.30 if side else 0.26), math.tau * 0.5 * size[2] / count * 0.70), 0.008, 2)
            lean = Matrix.Rotation(0.35 * (1 if side else -1), 4, "X")
            heap.solid(block, pose @ turn @ Matrix.Translation((size[0] * 0.476, side * wide * 0.32, 0)) @ lean, color, RUBBER)


def _to_up(axis):
    """把 +Y 转到某个轴。"""
    return (Matrix.Rotation(-math.pi / 2, 3, "Z"), Matrix.Identity(3), Matrix.Rotation(math.pi / 2, 3, "X"))[axis]


def _planks(heap, pose, size, color, order):
    """大块木头拆成一条条木板，缝里露黑，两头钉钉子。"""
    dice = heap.dice
    along, across, deep = order
    count = max(2, min(7, round(size[across] / 0.19)))
    step = size[across] / count
    core = [s - 0.03 for s in size]
    core[deep] = max(size[deep] - 0.04, size[deep] * 0.5)
    heap.solid(shape_box(core, 0), pose, tone(color, 0.25), WOOD)
    for i in range(count):
        board = list(size)
        board[across] = step - 0.012
        board[along] = size[along] - dice.uniform(0, 0.025)
        board[deep] = size[deep] + dice.uniform(-0.012, 0.012) * min(1.0, size[deep] / 0.1)
        at = Vector((0, 0, 0))
        at[across] = -size[across] / 2 + step * (i + 0.5)
        heap.solid(shape_box(board, min(0.014, board[deep] * 0.3), 2), pose @ Matrix.Translation(at), tone(color, dice.uniform(0.80, 1.18)), WOOD)
        for end in (-1, 1):
            for side in (-1, 1):
                nail = Vector(at)
                nail[along] = end * (size[along] / 2 - 0.05)
                nail[deep] = side * board[deep] / 2
                flat = [0.026, 0.026, 0.026]
                flat[deep] = 0.014
                heap.solid(shape_pillow(flat, 1.0), pose @ Matrix.Translation(nail), (0.35, 0.33, 0.33), METAL)


def _bricks(heap, pose, size, color):
    """一块砖墙拆成错缝的砖。"""
    dice = heap.dice
    heap.solid(shape_box([s - 0.035 for s in size], 0), pose, (0.62, 0.58, 0.52), STONE)
    rows = max(1, round(size[1] / 0.13))
    high = size[1] / rows
    def cuts(length, odd):
        count = max(1, round(length / 0.27))
        step = length / count
        edges = [-length / 2 + step * i for i in range(count + 1)]
        if odd and count > 1:
            edges = [edges[0]] + [e + step / 2 for e in edges[:-1]] + [edges[-1]]
        return zip(edges, edges[1:])
    for row in range(rows):
        y = -size[1] / 2 + high * (row + 0.5)
        for x0, x1 in cuts(size[0], row % 2):
            for z0, z1 in cuts(size[2], (row + 1) % 2):
                bump = dice.uniform(-0.008, 0.012)
                heap.solid(shape_box((x1 - x0 - 0.018 + bump, high - 0.018, z1 - z0 - 0.018 + bump), 0.012, 2),
                    pose @ Matrix.Translation(((x0 + x1) / 2, y, (z0 + z1) / 2)), tone(color, dice.uniform(0.72, 1.22)), BRICK)


def draw_sculpt(part, scale, shift, heap):
    """雕好的模型本来就细，换上精细材质就行。"""
    for look in part["looks"]:
        if not look["points"]:
            continue
        points = np.array(look["points"], "f").reshape(-1, 3)
        points = (points - shift) * scale
        faces = np.array(look["corners"], "i").reshape(-1, 3)[:, ::-1]
        uv = np.array(look["uv"], "f").reshape(-1, 2)
        mesh = bpy.data.meshes.new("sculpt")
        mesh.from_pydata(points.tolist(), [], faces.tolist())
        count = len(points)
        colors = np.ones((count, 4), "f")
        if look["colors"]:
            colors = np.array(look["colors"], "f").reshape(-1, 4).copy()
            colors[:, :3] = np.where(colors[:, :3] > 0.04045, ((colors[:, :3] + 0.055) / 1.055) ** 2.4, colors[:, :3] / 12.92)
            colors[:, 3] = 1.0
        loc = np.c_[uv * scale, np.zeros(count, "f")]
        wear = np.zeros(count, "f")
        index = np.zeros(len(faces), "i")
        if look["look"] == "solid":
            paint = np.array(look["paint"], "i").reshape(-1, 4)
            loc[:, 2] = paint[:, 2] * 0.37
            wear = paint[:, 1] / 255.0 * 0.4
            kinds = paint[faces[:, 0], 3] // 16
            for slot, kind in enumerate(np.unique(kinds)):
                mesh.materials.append(material(GAME.get(int(kind), int(kind))))
                index[kinds == kind] = slot
        elif look["look"] == "bright":
            mesh.materials.append(material(GLOW))
        else:
            mesh.materials.append(material("leafcard" if look["look"] == "leaf" else look["look"]))
            loc = np.c_[points]
        mesh.polygons.foreach_set("material_index", index)
        mesh.attributes.new("loc", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", loc.astype("f").ravel())
        mesh.attributes.new("tint", "FLOAT_COLOR", "POINT").data.foreach_set("color", colors.ravel())
        mesh.attributes.new("wear", "FLOAT", "POINT").data.foreach_set("value", wear.astype("f"))
        layer = mesh.uv_layers.new(name="UVMap")
        corners = faces.ravel()
        layer.data.foreach_set("uv", np.c_[uv[corners, 0], 1.0 - uv[corners, 1]].astype("f").ravel())
        mesh.shade_smooth()
        mesh.normals_split_custom_set_from_vertices(np.array(look["normals"], "f").reshape(-1, 3).tolist())
        made = bpy.data.objects.new("sculpt", mesh)
        bpy.context.scene.collection.objects.link(made)


# ---------- 拍照 ----------

def stage(size, spp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _made.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = spp
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.transparent_max_bounces = 12
    scene.cycles.sample_clamp_indirect = 3.0
    scene.cycles.caustics_reflective = scene.cycles.caustics_refractive = False
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.use_persistent_data = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    tree = world.node_tree
    tree.nodes.clear()
    # 上面暖、下面冷的一圈天光，加几条亮带，金属和玻璃才有东西可反射。
    where = tree.nodes.new("ShaderNodeTexCoord")
    split = tree.nodes.new("ShaderNodeSeparateXYZ")
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    shift = tree.nodes.new("ShaderNodeMapRange")
    shift.inputs[1].default_value = -1.0
    back = tree.nodes.new("ShaderNodeBackground")
    out = tree.nodes.new("ShaderNodeOutputWorld")
    tree.links.new(where.outputs["Generated"], split.inputs[0])
    tree.links.new(split.outputs[1], shift.inputs[0])
    tree.links.new(shift.outputs[0], ramp.inputs[0])
    tree.links.new(ramp.outputs[0], back.inputs[0])
    tree.links.new(back.outputs[0], out.inputs[0])
    stops = ramp.color_ramp.elements
    stops[0].color = (0.10, 0.10, 0.17, 1)
    stops[1].color = (0.62, 0.72, 0.95, 1)
    for at, color in ((0.46, (0.20, 0.17, 0.20, 1)), (0.52, (0.95, 0.72, 0.52, 1)), (0.62, (0.42, 0.46, 0.60, 1)), (0.80, (1.3, 1.25, 1.15, 1)), (0.88, (0.55, 0.65, 0.90, 1))):
        stops.new(at).color = color
    back.inputs[1].default_value = 0.55
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 2.12
    camera.data.clip_end = 60
    scene.collection.objects.link(camera)
    scene.camera = camera
    for name, power, width, color in (("key", 330, 1.6, (1.0, 0.90, 0.76)), ("fill", 60, 4.0, (0.62, 0.72, 1.0)), ("rim", 420, 1.4, (0.62, 0.80, 1.0)), ("rim2", 260, 1.4, (1.0, 0.72, 0.45))):
        lamp = bpy.data.lights.new(name, "AREA")
        lamp.energy, lamp.size, lamp.color = power, width, color
        scene.collection.objects.link(bpy.data.objects.new(name, lamp))
    return scene


# 灯跟着镜头走：主光在左上前方，两盏轮廓光在后面。
_LAMPS = {"key": (-2.6, 3.4, 3.2), "fill": (3.6, 0.2, 3.2), "rim": (3.0, 2.2, -3.0), "rim2": (-3.4, 0.4, -2.8)}


# 黑圆盘不是轮胎的，绿圆球不是树叶的。
_NOT_TIRES = {"part:pan", "part:dumbbell", "facility:radio", "facility:record", "junk:dumbbells", "facility:dartboard", "junk:stove", "part:burner", "part:scope"}
_NOT_LEAFY = {"facility:cactus", "facility:globe", "facility:vase", "facility:desk_lamp", "gem:leech"}
# 这些图标里的米白色是布，别处是漆。
_SOFT_CREAM = {"facility:beanbag", "facility:sofa", "facility:armchair", "facility:bed", "facility:screen", "facility:curtain", "facility:cat_bed", "material:cloth",
    "junk:sofa", "junk:bed", "tool:straw", "supply:bag", "junk:potatoes", "junk:scarecrow"}


def shoot(scene, key, icon, path):
    for made in [o for o in bpy.data.objects if o.type == "MESH"]:
        bpy.data.meshes.remove(made.data)
    view = Matrix((icon["view"][0:3], icon["view"][3:6], icon["view"][6:9]))
    parts = icon["parts"]
    if key in icon_details.WHOLE:
        parts = icon_details.WHOLE[key]()
    elif key in icon_details.MORE:
        parts = parts + icon_details.MORE[key]()
    if key in icon_details.VIEWS:
        view = Euler(icon_details.VIEWS[key], "XYZ").to_matrix()
    # 镜头里看，东西占多大。
    cloud = []
    for part in parts:
        if "cloud" in part:
            cloud.append(np.array(part["cloud"], float) * (1.16 if "leaves" in part else 1.0) @ np.array(part["turn"]).reshape(3, 3).T + np.array(part["at"]))
        elif "sculpt" in part:
            for look in part["looks"]:
                if look["points"]:
                    cloud.append(np.array(look["points"]).reshape(-1, 3))
        else:
            turn = np.array(part["turn"]).reshape(3, 3)
            half = np.array(part["size"]) / 2
            if part["shape"] in (ROD, CONE):
                ring = [(math.cos(a) * half[0], y * half[1], math.sin(a) * half[2]) for a in np.linspace(0, math.tau, 24) for y in ((-1, 1) if part["shape"] == ROD else (-1,))]
                corners = np.array(ring + [(0, half[1], 0)])
            elif part["shape"] in (BALL, SOFT, ROUND):
                bulge = 1.35 if part["shape"] != BALL else 1.0
                corners = np.array([np.clip(np.array((math.cos(a) * math.cos(b), math.sin(b), math.sin(a) * math.cos(b))) * bulge, -1, 1) * half for a in np.linspace(0, math.tau, 16) for b in np.linspace(-1.5, 1.5, 9)])
            else:
                corners = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * half
            cloud.append(corners @ turn.T + np.array(part["at"]))
    cloud = np.concatenate(cloud)
    if key.startswith("part:"):
        # 细长的部件斜着放，占满格子。
        flat = cloud @ np.array(view)
        flat = flat[:, :2] - flat[:, :2].mean(0)
        long = np.linalg.svd(flat, full_matrices=False)
        if long[1][0] > long[1][1] * 2.2:
            lean = math.atan2(long[2][0][1], long[2][0][0])
            lean = (lean + math.pi / 2) % math.pi - math.pi / 2
            view = view @ Matrix.Rotation(lean - math.radians(42), 3, "Z")
    seen = cloud @ np.array(view)
    low, high = seen.min(0), seen.max(0)
    center = np.array(view) @ ((low + high) / 2)
    scale = 1.0 / max(1e-6, (high - low)[:2].max() / 2)
    heap = Heap(sum(map(ord, key)))
    heap.tires = key not in _NOT_TIRES
    heap.leafy = key not in _NOT_LEAFY
    soft = key in _SOFT_CREAM
    for nth, part in enumerate(parts):
        if "sculpt" in part:
            draw_sculpt(part, scale, center, heap)
            continue
        if "cloud" in part:
            turn = Matrix((part["turn"][0:3], part["turn"][3:6], part["turn"][6:9])).to_4x4()
            pose = Matrix.Translation((Vector(part["at"]) - Vector(center)) * scale) @ turn
            if "leaves" in part:
                leaves(heap, pose, [s * scale for s in part["leaves"][0]], part["color"], *part["leaves"][1:])
                continue
            if "fur" in part:
                fur(heap, part, scale, pose)
                continue
            bm = part["solid"]()
            bmesh.ops.scale(bm, vec=(scale, scale, scale), verts=list(bm.verts))
            heap.solid(bm, pose, part["color"], part["kind"])
            continue
        kind = part["kind"]
        if part.get("fixed"):
            pass
        elif kind == STONE and min(part["color"]) > 0.55 or kind == PLAIN and soft and min(part["color"]) > 0.6:
            kind = CLOTH if soft else PLAIN
        elif key == "facility:beanbag":
            kind = CLOTH
        part = dict(part, kind=kind)
        turn = Matrix((part["turn"][0:3], part["turn"][3:6], part["turn"][6:9])).to_4x4()
        pose = Matrix.Translation((Vector(part["at"]) - Vector(center)) * scale) @ turn
        draw(heap, dict(part, size=[s * scale + 0.0016 * (nth % 9) for s in part["size"]]), pose)
    if heap.points:
        heap.build()
    camera = scene.camera
    camera.matrix_world = view.to_4x4() @ Matrix.Translation((0, 0, 20))
    for name, at in _LAMPS.items():
        place = view @ Vector(at)
        lamp = bpy.data.objects[name]
        lamp.location = place
        lamp.rotation_euler = (-place).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    sys.modules["icon_paint"] = sys.modules["__main__"]
    import icon_details
    args = sys.argv[1:]
    options = {"--size": 288, "--spp": 24, "--slice": "0/1"}
    for name in list(options):
        if name in args:
            i = args.index(name)
            options[name] = type(options[name])(args[i + 1])
            del args[i:i + 2]
    book = json.load(open(args[0]))
    keys = args[2:] or book["order"]
    nth, total = map(int, options["--slice"].split("/"))
    os.makedirs(args[1], exist_ok=True)
    scene = stage(options["--size"], options["--spp"])
    scene.render.threads_mode = "FIXED"
    scene.render.threads = max(1, (os.cpu_count() or 4) // total)
    for key in keys[nth::total]:
        shoot(scene, key, book["icons"][key], os.path.abspath(os.path.join(args[1], key.replace(":", "_") + ".png")))
