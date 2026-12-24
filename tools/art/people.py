"""主角，和大家共用的骨架、头、手脚。其他人在 crowd.py。用法：python people.py <输出目录>，每人出一个 .json（网格）和两张 .png（颜色、法线），
再由 tools/bake_people.gd 转成游戏用的。捏人的工具在 clay.py。"""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from clay import *

OUT = sys.argv[1] + '/'; ONLY = sys.argv[2:]

# 骨头：上一级、关节位置。胳膊斜着向下放，肩膀和腋下变形最小。
A = math.radians(52); DOWN = np.array([-math.cos(A), -math.sin(A), 0])
BONES = {}
def frame(wide=0.0, hips=0.0):
    """搭骨架。wide 是肩膀比主角宽多少，hips 是两腿分开多少，胖子和大块头用。"""
    global SHO, ELB, WRI, HIP, KNE, ANK
    SHO = np.array([-.128 - wide, .905, .005]); ELB = SHO + DOWN * .180; WRI = ELB + DOWN * .165
    HIP = np.array([-.072 - hips, .545, .0]); KNE = np.array([-.082 - hips, .305, -.004]); ANK = np.array([-.088 - hips, .085, .012])
    BONES.clear(); BONES.update({'hips': ['', 0, .565, 0], 'spine': ['hips', 0, .665, 0], 'chest': ['spine', 0, .775, 0], 'head': ['chest', 0, .975, .008]})
    for s, m in (('_L', 1), ('_R', -1)):
        for b, up, at in (('arm', 'chest', SHO), ('fore', 'arm', ELB), ('hand', 'fore', WRI), ('leg', 'hips', HIP), ('shin', 'leg', KNE), ('foot', 'shin', ANK)):
            BONES[b + s] = [up if up in ('chest', 'hips') else up + s, float(at[0] * m), float(at[1]), float(at[2])]
frame()

def loose_bones():
    """主角身上会甩的东西：四片头发、背包、领巾的两个角。排在大家共用的 16 根后面，由弹簧带着走，动作里没有它们。"""
    BONES.update({'hair_F': ['head', 0, 1.29, -.07], 'hair_B': ['head', 0, 1.24, .13], 'hair_L': ['head', -.13, 1.26, 0], 'hair_R': ['head', .13, 1.26, 0],
        'pack': ['chest', 0, .925, .10], 'tail': ['chest', -.040, .905, -.105]})


# ---- 骨骼权重 ----

def rigid(b): return lambda p: {b: np.ones(len(p), F)}

def arm_skin(p, side='_L'):
    t = (p - SHO.astype(F)) @ DOWN.astype(F); a = smooth(.180 - .035, .180 + .035, t); b = smooth(.345 - .02, .345 + .02, t)
    return {'arm' + side: 1 - a, 'fore' + side: a * (1 - b), 'hand' + side: a * b}

def torso_skin(p):
    y = p[:, 1]; up = smooth(.62, .72, y); top = smooth(.73, .83, y); w = {'hips': 1 - up, 'spine': up * (1 - top), 'chest': up * top}
    for side, m in (('_L', 1), ('_R', -1)):
        q = p * vec(m, 1, 1); t = (q - SHO.astype(F)) @ DOWN.astype(F); s = smooth(-.03, .055, t) * smooth(SHO[0] + .043, SHO[0] - .007, q[:, 0])
        for k in list(w): w[k] = w[k] * (1 - s)
        for k, v in arm_skin(q, side).items(): w[k] = v * s
    return w

def body_skin(p):
    """主角的上衣。只有离胳膊够近的地方才跟着胳膊走，抬手时腰侧不会被扯开。"""
    w = torso_skin(p); q = mirror(p); v = q - SHO.astype(F); far = np.linalg.norm(v - (v @ DOWN.astype(F))[:, None] * DOWN.astype(F), axis=1); keep = smooth(.104, .070, far); y = p[:, 1]
    up = smooth(.62, .72, y); top = smooth(.73, .83, y); rest = {'hips': 1 - up, 'spine': up * (1 - top), 'chest': up * top}
    return {k: a * keep + rest.get(k, 0) * (1 - keep) for k, a in w.items()}

def leg_skin(p):
    w = {}; y = p[:, 1]; up = smooth(.50, .60, y); side = smooth(.02, -.02, p[:, 0])
    k = smooth(.305 + .04, .305 - .04, y); f = smooth(.115, .075, y); w['hips'] = up
    for s, v in (('_L', side), ('_R', 1 - side)):
        w['leg' + s] = (1 - up) * v * (1 - k); w['shin' + s] = (1 - up) * v * k * (1 - f); w['foot' + s] = (1 - up) * v * k * f
    return w

def boot_skin(p): f = smooth(.125, .075, p[:, 1]); return {'shin_L': 1 - f, 'foot_L': f}

def hair_skin(p):
    """贴着头皮的跟着头，翘在外面的发尖按朝哪边分给四片。"""
    v = p - HC.astype(F); r = np.linalg.norm(v, axis=1); go = smooth(.160, .215, r) * smooth(1.36, 1.20, p[:, 1]) * .95; flat = np.maximum(np.hypot(v[:, 0], v[:, 2]), 1e-4); x, z = v[:, 0] / flat, v[:, 2] / flat
    return {'head': 1 - go, 'hair_F': go * np.maximum(-z, 0) ** 2, 'hair_B': go * np.maximum(z, 0) ** 2, 'hair_L': go * np.maximum(-x, 0) ** 2, 'hair_R': go * np.maximum(x, 0) ** 2}

def pack_skin(p): k = smooth(.085, .125, p[:, 2]); return {'chest': 1 - k, 'pack': k} # 背带贴着人，包自己颠

def scarf_skin(p): k = smooth(.905, .865, p[:, 1]) * smooth(-.090, -.100, p[:, 2]); return {'chest': 1 - k, 'tail': k}


# ---- 头 ----

EYE = (.062, 1.128)
def head_shape(p):
    q = mirror(p)
    d = ball(p, (0, 1.185, .012), (.150, .150, .158))
    d = join(d, ball(q, (-.052, 1.095, -.040), (.090, .078, .098)), .05) # 脸颊
    d = join(d, ball(p, (0, 1.040, -.070), (.058, .040, .058)), .055) # 下巴
    d = join(d, limb(p, (0, 1.03, .015), (0, .91, .012), .050, .058), .025) # 脖子
    d = carve(d, ball(q, (-.064, 1.128, -.170), (.050, .030, .026)), .022) # 眼窝
    d = join(d, ball(q, (-.062, 1.126, -.108), (.045, .036, .045)), .010) # 眼球
    d = join(d, limb(q, (-.028, 1.170, -.150), (-.100, 1.168, -.122), .012, .010), .022) # 眉骨
    d = join(d, limb(p, (0, 1.128, -.136), (0, 1.098, -.148), .009, .0135), .022) # 鼻子
    d = join(d, ball(p, (0, 1.049, -.134), (.022, .008, .010)), .012) # 嘴唇
    d = carve(d, limb(p, (-.022, 1.0575, -.147), (.022, 1.0585, -.147), .002, .002), .006)
    e = ball(q, (-.158, 1.115, .022), (.018, .040, .028)); e = carve(e, ball(q, (-.176, 1.118, .014), (.012, .024, .016)), .008)
    return join(d, e, .012)

def almond(x, y, grow=0.0):
    """眼睛的轮廓，里面是正的。x 朝外。"""
    u = x / (.037 + grow); y = y - .10 * x
    return np.minimum((.0245 + grow) * (1 - np.abs(u) ** 2.4) - y, y + (.0195 + grow) * (1 - np.abs(u) ** 2.0))

def face_paint(skin, iris, brow, who='hero'):
    """who 是 hero（胡茬、疤和创可贴）、lin（皱纹）或 can（雀斑）。"""
    skin, iris, brow = rgb(skin), rgb(iris), rgb(brow)
    def f(p, n, bend):
        x, y = np.abs(p[:, 0]), p[:, 1]; s = np.sign(p[:, 0]); front = smooth(-.03, -.07, p[:, 2])
        c = np.tile(skin, (len(p), 1))
        blot = lambda cx, cy, r: np.exp(-(((x - cx) / r) ** 2 + ((y - cy) / (r * .75)) ** 2))
        c = mix(c, c * vec(1.10, .72, .66), .34 * front * blot(.092, 1.085, .036)) # 脸颊发红
        c = mix(c, c * vec(1.10, .76, .70), .3 * front * blot(0, 1.096, .018)); c = mix(c, c * vec(1.05, .74, .70), .5 * smooth(.145, .165, x))
        c = mix(c, c * vec(.80, .66, .68), .45 * front * blot(EYE[0], EYE[1] - .006, .050)) # 眼圈
        if who == 'hero': c = mix(c, c * vec(.86, .80, .82), .55 * front * smooth(1.075, 1.03, y) * smooth(.012, .04, np.hypot(x, y - 1.055))) # 胡茬
        c = mix(c, c * vec(.72, .60, .62), smooth(1.02, .985, y))
        # 眼睛
        ex, ey = x - EYE[0], y - EYE[1]; a = almond(ex, ey); inside = smooth(-.0006, .0010, a) * front
        white = mix(np.tile(rgb('f3ede2'), (len(p), 1)), np.tile(rgb('9d97a6'), (len(p), 1)), smooth(.004, .020, ey) * .85)
        r = np.hypot(ex + .004, ey - .001); R = .0180
        i = mix(np.tile(iris * 1.35, (len(p), 1)), np.tile(iris * .5, (len(p), 1)), smooth(-.010, .012, ey)); i = i * (.85 + .3 * noise(np.stack([np.arctan2(ey, ex + .004) * 6, r * 0, r * 0], 1) + 9, 1.0))[:, None]
        i = mix(i, i * .28, smooth(R * .78, R, r)); i = mix(np.tile(rgb('120e14'), (len(p), 1)), i, smooth(R * .40, R * .50, r))
        white = mix(i, white, smooth(R - .0004, R + .0010, r))
        g = np.hypot(ex + .004 + s * .0055, ey - .0075); white = mix(np.ones_like(c), white, smooth(.0034, .0046, g)); g = np.hypot(ex + .004 - s * .006, ey + .007); white = mix(np.ones_like(c), white, .45 + .55 * smooth(.0016, .003, g))
        c = mix(c, white, inside)
        top = (.0245) * (1 - np.abs(np.clip(ex / .037, -1.15, 1.15)) ** 2.4) + .10 * ex; lash = np.abs(ey - top - .0012); w = .0022 + .0026 * smooth(-.03, .035, ex)
        c = mix(c, rgb('1c141a'), front * smooth(w + .0012, w, lash) * smooth(.0435, .040, np.abs(ex)) * (ey > -.012)) # 上睫毛
        low = -.0195 * (1 - np.clip(ex / .037, -1, 1) ** 2) + .10 * ex; c = mix(c, c * .52, front * .65 * smooth(.0030, .0008, np.abs(ey - low)) * smooth(.038, .030, np.abs(ex)))
        fold = np.abs(ey - top - .0100); c = mix(c, c * vec(.62, .50, .52), front * .7 * smooth(.0028, .0006, fold) * smooth(.036, .020, np.abs(ex))) # 双眼皮
        # 眉毛：里粗外细，外头往上挑
        t = np.clip((x - .024) / .084, 0, 1); by = 1.1755 + .008 * np.sin(t * 2.7) - .010 * t; bw = .0068 * (1 - t) ** .6 + .0012
        hair = (noise(np.stack([x * 1.0 - y * .9, y * 0, y * 0], 1), 420) - .5) * .0014
        c = mix(c, brow, front * smooth(bw + .0012, bw - .0008, np.abs(y - by + hair)) * smooth(.020, .025, x) * smooth(.110, .106, x))
        # 嘴
        m = np.abs(y - 1.0578 - .25 * np.abs(p[:, 0]) ** 1.5 * 0 + .16 * x ** 1.3); c = mix(c, rgb('5e2a28'), front * smooth(.0022, .0007, m) * smooth(.030, .024, x)); c = mix(c, c * vec(.98, .70, .68), front * .7 * smooth(.011, .004, np.hypot(x * .42, y - 1.050)))
        c = mix(c, c * .55, front * smooth(.0036, .0014, np.hypot(x - .0068, (y - 1.0835) * 1.3))) # 鼻孔
        if who == 'hero': # 左脸一道旧疤，鼻梁上贴了块创可贴
            k = p[:, 0] + .098 + (y - 1.09) * .35; c = mix(c, c * vec(1.12, .70, .66), front * .8 * smooth(.0028, .0008, np.abs(k)) * smooth(.022, .016, np.abs(y - 1.092)))
            bx = p[:, 0] * .985 + (y - 1.116) * .17; bz = (y - 1.116) * .985 - p[:, 0] * .17; b = np.maximum(np.abs(bx) - .023, np.abs(bz) - .0065); tape = front * smooth(.0008, -.0004, b)
            t2 = np.tile(rgb('d9a877'), (len(p), 1)); t2 = mix(t2, t2 * 1.13, smooth(.009, .008, np.abs(bx))); c = mix(c, t2, tape); c = mix(c, c * .6, front * .6 * smooth(.0016, .0002, np.abs(b)))
        if who == 'lin': # 眼角和嘴边的皱纹
            w = np.abs((y - 1.123) - (x - .108) * .35 * np.sign(y - 1.123)) ; c = mix(c, c * vec(.72, .60, .58), front * .6 * smooth(.0022, .0006, w) * smooth(.106, .110, x) * smooth(.128, .120, x))
            w = np.abs(x - .040 - (1.095 - y) * .42); c = mix(c, c * vec(.72, .60, .58), front * .38 * smooth(.0036, .0006, w) * smooth(.020, .006, np.abs(y - 1.078))); c = mix(c, c * vec(.8, .7, .68), front * .5 * smooth(.0022, .0006, np.abs(np.abs(y - 1.210) - .006)) * smooth(.06, .03, x))
        if who == 'can': c = mix(c, c * vec(.74, .55, .46), front * .75 * smooth(.62, .74, noise(p + 1, 170)) * smooth(.030, .012, np.abs(y - 1.092)) * smooth(.105, .085, x))
        dirt = smooth(.56, .74, fbm(p + 2, (26, 20, 26))); c = mix(c, c * vec(.70, .62, .58), .38 * dirt)
        return np.concatenate([c, mix(np.full((len(p), 1), .62, F), np.full((len(p), 1), .18, F), inside)], 1)
    return f


# ---- 头发 ----

HC = np.array([0, 1.200, .012])
def lock(az, up, turn, length, w, lift=.0, curl=.0, start=0.0):
    """一绺头发。从头上 (az, up) 这个方向长出来，朝 turn 的方向贴着头皮走 length。角度都是度，az 0 是正前，90 是人的左边。"""
    az, up = math.radians(az), math.radians(up); d = np.array([-math.sin(az) * math.cos(up), math.sin(up), -math.cos(az) * math.cos(up)]); pts = []; rad = []
    e1 = np.cross([0, 1, 0], d); e1 = e1 / max(np.linalg.norm(e1), 1e-6); e2 = np.cross(d, e1); N = 13
    a = math.radians(turn); go = e1 * math.sin(a) + e2 * math.cos(a)
    for i in range(N):
        u = i / (N - 1); L = u * length / .165; c = go * math.cos(curl * u) + np.cross(d, go) * math.sin(curl * u)
        q = d * math.cos(L) + c * math.sin(L); r = np.array([.168, .172, .174]) + .010 * math.sin(min(u * 2.2, 1) * math.pi / 2) + lift * u ** 1.5
        pts.append(HC + q * r); rad.append(w * (.55 + .45 * math.sin(min(u * 2.4, 1) * math.pi / 2)) * (1 - max(0, (u - .45) / .55) ** 1.7 * .93))
    return pts, rad

def hair_part(locks, tone, cap, tris, line=0.0):
    tone = rgb(tone)
    def one(p):
        best = np.full(len(p), 9, F); side = np.zeros(len(p), F); al = np.zeros(len(p), F); who = np.zeros(len(p), F)
        for i, (pts, rad) in enumerate(locks):
            d, s, a = path(p, pts, rad, .42, HC); m = d < best; side = np.where(m, s, side); al = np.where(m, a, al); who = np.where(m, i, who); best = join(best, d, .006)
        return best, side, al, who
    def shape(p):
        d, s, a, _ = one(p); d = d + .0011 * np.sin(s * 9.0) * smooth(.02, .0, d)
        return join(d, cap(p), .012)
    def paint(p, n, bend):
        d, s, a, who = one(p); on = smooth(.010, .002, d)
        c = np.tile(tone, (len(p), 1)); c = c * (.82 + .36 * ((who * .618) % 1))[:, None]
        strand = noise(np.stack([s * 7 + who * 3.7, a * .6, a * 0], 1), 1.0) * .7 + noise(np.stack([s * 17 + who * 5.1, a * .8, a * 0], 1), 1.0) * .3; c = c * (.74 + .52 * strand)[:, None]
        c = c * (.86 + .30 * smooth(.0, .7, a))[:, None]
        shine = np.exp(-((a - .46 - .10 * (strand - .5)) / .11) ** 2) * smooth(1.0, .3, np.abs(s)) * smooth(-.1, .7, n[:, 1] + .4)
        c = mix(c, c * 1.45 + vec(.05, .055, .06), on * shine * .75)
        return np.concatenate([c, np.full((len(p), 1), .72, F)], 1)
    P = np.concatenate([np.array(l[0]) for l in locks]); m = .05; low = np.minimum(P.min(0) - m, (-.19, 1.0, -.19)); high = np.maximum(P.max(0) + m, (.19, 1.40, .21))
    return Part('hair', shape, low, high, tris, paint, hair_skin if 'hair_F' in BONES else rigid('head'), .8, res=.0035, edge=.15)

def hair_mass(p):
    """头发的整体：头顶厚，两侧和后脑剃薄，发际线从额角斜到耳后。发绺都从它上面鼓出来。"""
    d = ball(p, (.004, 1.205, .016), (.173, .176, .178)); y, z = p[:, 1], p[:, 2]
    thin = ball(p, (0, 1.192, .018), (.156, .156, .161)); line = 1.245 - .16 * smooth(-.09, -.02, z) - .035 * smooth(.02, .09, z)
    d = -join(-d, -(line + .035 - y + .3 * np.abs(p[:, 0]) * (z < -.05)), .014); low = -join(-thin, -(line - .030 - y), .006)
    return join(d, low, .016)

def hero_locks():
    """往人的左边甩的短发。先是盖住头顶的几大片，再是刘海，再是两侧和后脑的发尖。"""
    L = []
    for az, up, turn, ln, w, li, cu in (
        (300, 58, 92, .250, .052, .022, .10), (318, 40, 98, .225, .048, .034, -.22), (335, 30, 108, .165, .040, .030, -.42), (285, 74, 80, .260, .054, .018, .15), # 从右边的发缝扫到左前
        (240, 66, 60, .250, .054, .016, .20), (205, 50, 100, .215, .052, .014, -.35), (175, 30, 120, .190, .050, .012, -.45), # 后脑往左后
        (308, 30, 176, .085, .032, .014, .10), (290, 34, 196, .110, .038, .012, .10), (268, 34, 204, .115, .040, .012, .05), (246, 28, 200, .115, .042, .012, .0), (224, 18, 190, .105, .042, .012, -.1),
        (60, 34, 172, .115, .038, .024, -.2), (82, 34, 162, .125, .040, .018, -.1), (106, 28, 160, .120, .042, .014, .0), (130, 16, 168, .110, .042, .012, .1), (152, 4, 172, .090, .040, .010, .0), (180, 0, 180, .085, .040, .010, .0), (205, 0, 186, .085, .038, .010, .0)):
        L.append(lock(az, up, turn, ln, w, li, cu))
    return L


# ---- 衣服 ----

def folds(p, f, amp):
    """衣褶：几道长长的软棱，不要一片碎皱。"""
    f = np.asarray(f, F) * .55; w = p + .02 * (noise(p, 14) - .5)[:, None]; r = 1 - np.abs(noise(w, f) * 2 - 1); return (smooth(.55, 1.0, r) - .25) * amp

def cloth(tone, dirt='6b5643', stripe=None):
    tone, dirt = rgb(tone), rgb(dirt)
    def f(p, n, bend):
        c = np.tile(tone, (len(p), 1)); c = c * (.90 + .2 * fbm(p + 1, 9))[:, None]
        c = mix(c, c * .5 + dirt * .5, .55 * smooth(.52, .75, fbm(p + 4, (14, 9, 14))))
        if stripe: c = stripe(p, n, c)
        return c
    return f

def shirt_shape(p):
    q = mirror(p)
    d = limb(p, (0, .66, .004), (0, .845, .004), .098, .104, (1.14, .86))
    d = join(d, limb(p, (0, .64, .002), (0, .66, .004), .098, .098, (1.10, .88)), .03)
    d = join(d, limb(q, (-.050, .897, .006), SHO + DOWN * .01, .050, .053), .045)
    d = join(d, limb(p, (0, .90, .010), (0, .935, .012), .064, .054), .025) # 领子
    a = limb(q, SHO, SHO + DOWN * .150, .053, .050); a = a + folds(q, (30, 60, 30), .006)
    d = join(d, a, .028); d = join(d, limb(q, SHO + DOWN * .138, SHO + DOWN * .160, .0535, .0535), .008) # 卷起的袖口
    d = np.maximum(d, np.where(q[:, 0] < -.17, (q - SHO.astype(F)) @ DOWN.astype(F) - .184, -1)) # 袖口切平，弯胳膊时边才整齐
    return d - folds(p, (16, 34, 16), .006)

def fore_shape(p): return limb(p, SHO + DOWN * .13, WRI, .040, .031) + .004 * np.sin(np.clip(((p - ELB) @ DOWN) / .16, 0, 1) * math.pi) * -1

# 手：手心朝身体，五指微微弯着，像要握东西
FWD = np.array([0, 0, -1.0]); PALM = np.cross(DOWN, FWD); PALM = PALM * np.sign(PALM[0])
def hand_shape(p):
    at = lambda a, f, i: WRI + DOWN * a + FWD * f + PALM * i
    d = limb(p, at(-.004, 0, 0), at(.020, 0, .0), .036, .033)
    d = join(d, box(p, at(.043, 0, .002), (.030, .031, .017), .015, np.stack([DOWN, FWD, PALM], 1)), .012)
    for i, (f, ln) in enumerate(((.0245, .036), (.0085, .041), (-.0075, .038), (-.0225, .031))):
        a, b, c = at(.062, f, .000), at(.062 + ln * .62, f * 1.04, .012), at(.062 + ln * .78, f * 1.0, .034)
        d = join(d, np.minimum(limb(p, a, b, .0098, .0094), limb(p, b, c, .0094, .0084)), .0035)
    a, b, c = at(.022, .024, .008), at(.045, .046, .020), at(.066, .047, .032)
    return join(d, np.minimum(limb(p, a, b, .0125, .0112), limb(p, b, c, .0112, .0095)), .007)

def glove_paint(tone, skin):
    tone, skin = rgb(tone), rgb(skin)
    def f(p, n, bend):
        t = (p - WRI.astype(F)) @ DOWN.astype(F); i = (p - WRI.astype(F)) @ PALM.astype(F); bare = smooth(.078, .080, t + .35 * np.maximum(i - .008, 0)); c = np.tile(tone, (len(p), 1)) * (.85 + .3 * fbm(p, 40))[:, None]
        c = mix(c, c * .55, smooth(.004, .001, np.abs(t - .012))); c = mix(c, rgb('b08a55'), smooth(.0045, .003, np.abs(t - .004)) * .0)
        c = mix(c, c * .5, smooth(.0035, .001, np.abs(t - .078 + .35 * np.maximum(i - .008, 0))))
        k = np.tile(skin, (len(p), 1)); k = mix(k, k * vec(1.05, .76, .70), .5 * smooth(.085, .10, t)); return mix(c, k, bare)
    return f

def pants_shape(p):
    q = mirror(p); d = limb(p, (0, .575, .002), (0, .628, .002), .113, .110, (1.10, .90))
    l = limb(q, HIP + [0, .005, 0], KNE, .080, .058, (1.0, 1.0)); l = join(l, limb(q, KNE, ANK + [0, .055, 0], .058, .052), .02); l = join(l, limb(q, ANK + [0, .078, .002], ANK + [0, .058, .004], .069, .070), .02) # 裤脚堆在靴口
    l = l - folds(q, (18, 46, 18), .009) * (1 - .4 * smooth(.45, .55, q[:, 1]))
    l = join(l, box(q, (KNE[0], KNE[1], KNE[2] - .046), (.036, .044, .022), .016), .006) # 护膝补丁
    l = join(l, box(q, (-.150, .435, .002), (.017, .045, .042), .012), .005); l = join(l, box(q, (-.158, .468, .002), (.016, .014, .046), .008), .003) # 腿侧的大口袋
    return join(d, l, .022)

def pants_paint(tone, patch):
    base = cloth(tone); patch = rgb(patch)
    def f(p, n, bend):
        c = base(p, n, bend); q = mirror(p); k = np.maximum(np.abs(q[:, 0] - KNE[0]) - .035, np.abs(q[:, 1] - KNE[1]) - .043); m = smooth(.001, -.001, k) * smooth(-.02, -.035, q[:, 2])
        t = np.tile(patch, (len(p), 1)) * (.85 + .3 * fbm(p, 30))[:, None]; stitch = smooth(.0016, .0006, np.abs(k + .006)) * (np.sin((q[:, 0] + q[:, 1]) * 900) > 0)
        c = mix(c, mix(t, rgb('d8c49a'), stitch * .8), m); c = mix(c, c * .5, smooth(.002, .0005, np.abs(q[:, 0] + .150 - .02 * 0)) * smooth(.40, .38, q[:, 1]) * .0)
        return mix(c, c * vec(.62, .55, .50), .6 * smooth(.30, .12, p[:, 1] + .08 * fbm(p, 12)))
    return f

def boot_shape(p):
    d = limb(p, ANK + [0, .058, .002], ANK + [0, -.01, .004], .054, .052)
    d = join(d, ball(p, (ANK[0], .052, .012), (.054, .052, .062)), .02); d = join(d, ball(p, (ANK[0] - .002, .046, -.068), (.058, .046, .074)), .03)
    d = np.maximum(d, .018 - p[:, 1]); d = join(d, ring(p, ANK + np.array([0, .062, .002]), .050, .011), .006)
    s = np.minimum(limb(p, (ANK[0], .015, .030), (ANK[0] - .002, .015, -.082), .064, .067), 9); s = np.maximum(s, np.abs(p[:, 1] - .014) - .014)
    return np.minimum(d, s)

def boot_paint(tone, sole='2a2427'):
    tone, sole = rgb(tone), rgb(sole)
    def f(p, n, bend):
        c = np.tile(tone, (len(p), 1)) * (.8 + .4 * fbm(p, 26))[:, None]; x, y, z = p[:, 0] - ANK[0], p[:, 1], p[:, 2]
        toe = smooth(-.078, -.082, z + .10 * (y - .05)); c = mix(c, c * .72, toe); c = mix(c, c * .45, smooth(.003, .001, np.abs(z + .080 + .10 * (y - .05))) * (y > .03))
        up = smooth(-.03, -.05, z) * (y > .055); lace = smooth(.0042, .0026, np.abs(((y - z * .55) % .019) - .0095)) * smooth(.022, .018, np.abs(x)); tongue = smooth(.024, .021, np.abs(x)); c = mix(c, c * .55, up * tongue * (1 - toe)); c = mix(c, rgb('cdbb93'), up * lace * (1 - toe))
        c = mix(c, mix(np.tile(sole, (len(p), 1)), np.tile(rgb('8d7a5c'), (len(p), 1)), .35 * fbm(p, 50)), smooth(.0295, .0280, y)); return mix(c, rgb('8a7354'), .35 * smooth(.055, .02, y) * fbm(p, 24))
    return f

# 上身的背心、皮带、肩甲
def vest_shape(p):
    q = mirror(p); core = np.minimum(shirt_core(p), 9); shell = np.abs(core - .010) - .0065
    neck = np.hypot(p[:, 0] / 1.0, (p[:, 1] - .965) / 1.25) - .078; arm = np.hypot((q[:, 0] + .172), (q[:, 1] - .885) / 1.5) - .072
    d = np.maximum(shell, np.maximum(p[:, 1] - .955, .668 - p[:, 1])); d = -join(-d, neck, .006); d = -join(-d, arm, .006)
    for x, y, w, h in ((-.055, .725, .037, .030), (.055, .725, .037, .030), (-.056, .815, .030, .024)):
        d = join(d, box(p, (x, y, -.098), (w, h, .020), .009), .003); d = join(d, box(p, (x, y + h * .75, -.103), (w * 1.06, h * .34, .020), .006), .002)
    return d

def shirt_core(p):
    d = limb(p, (0, .66, .004), (0, .845, .004), .098, .104, (1.14, .86)); return join(d, limb(mirror(p), (-.050, .897, .006), SHO + DOWN * .01, .050, .053), .045)

def vest_paint(tone):
    base = cloth(tone); web = rgb('3a3029')
    def f(p, n, bend):
        c = base(p, n, bend); front = p[:, 2] < 0
        c = mix(c, rgb('b9a26a') * (.7 + .6 * (np.sin(p[:, 1] * 900) > 0))[:, None], smooth(.0042, .003, np.abs(p[:, 0])) * front)
        c = mix(c, web, smooth(.0085, .0075, np.abs(p[:, 1] - .770)) * .85)
        for x, y in ((-.055, .737), (.055, .737), (-.056, .823)): c = mix(c, rgb('c7b074'), front * smooth(.0052, .0042, np.hypot(p[:, 0] - x, p[:, 1] - y)))
        return c
    return f

def belt_shape(p):
    d = np.maximum(np.abs(limb(p, (0, .55, .002), (0, .70, .002), .1125, .1095, (1.11, .90))) - .007, np.abs(p[:, 1] - .640) - .0165) - .002
    d = np.minimum(d, box(p, (0, .640, -.108), (.024, .021, .010), .005)); d = np.minimum(d, box(p, (.098, .622, -.062), (.026, .034, .024), .010, [[.8, 0, -.6], [0, 1, 0], [.6, 0, .8]]))
    return np.minimum(d, box(p, (-.122, .620, .030), (.016, .036, .030), .009))

def belt_paint(p, n, bend):
    c = np.tile(rgb('6a4326'), (len(p), 1)) * (.8 + .4 * fbm(p, 30))[:, None]; b = smooth(.0265, .025, np.abs(p[:, 0])) * smooth(-.10, -.106, p[:, 2]); m = np.tile(rgb('c9a75c'), (len(p), 1)); hole = np.maximum(np.abs(p[:, 0]) - .014, np.abs(p[:, 1] - .640) - .011)
    m = mix(m, m * .35, smooth(.0005, -.0005, hole)); c = mix(c, m, b); r = np.full((len(p), 1), .6, F); return np.concatenate([c, mix(r, r * .5, b)], 1)

def scarf_shape(p):
    d = ring(p, (0, .942, .006), .073, .024, tilt=.30, sq=1.0, tall=.95) - folds(p, (24, 60, 24), .010)
    d = join(d, ring(p, (0, .920, .000), .080, .017, tilt=.42), .008); tail = limb(p, (-.040, .905, -.108), (-.066, .842, -.120), .012, .022, (1.0, .34)); tail = np.minimum(tail, limb(p, (-.034, .905, -.110), (-.020, .850, -.122), .012, .020, (1.0, .34)))
    tail = -join(-tail, (p[:, 1] - .835) - .35 * np.abs(p[:, 0] + .043), .004); d = join(d, tail + .002 * np.sin(p[:, 0] * 260), .008)
    return join(d, ball(p, (-.036, .915, -.100), (.022, .019, .018)), .008)

def pad_shape(p):
    """右肩一块旧铁皮护肩。"""
    at = SHO * [-1, 1, 1]; d = np.abs(ball(p, at + [.004, -.008, 0], (.074, .070, .078))) - .0055; d = np.maximum(d, -((p - at.astype(F)) @ vec(.62, .78, 0)) - .012)
    for z in (-.045, .045): d = np.minimum(d, ball(p, at + [.052, .026, z], .008))
    return d - .001

def pad_paint(p, n, bend):
    at = SHO * [-1, 1, 1]; c = np.tile(rgb('c8a24e'), (len(p), 1)); worn = smooth(.50, .62, fbm(p, (34, 34, 34)) + np.clip(bend, 0, .4)); c = mix(c, rgb('7d7a78'), worn); c = mix(c, rgb('7a4326'), .8 * smooth(.60, .74, fbm(p + 9, 40)))
    s = np.abs(p[:, 2]) ; c = mix(c, rgb('2b262a'), (1 - worn) * smooth(.0085, .0075, np.abs(s - .018))); return np.concatenate([c, np.full((len(p), 1), .48, F)], 1)

def pack_shape(p):
    d = box(p, (0, .785, .158), (.098, .110, .050), .034); d = join(d, box(p, (0, .888, .160), (.102, .030, .056), .024), .006) # 包和盖子
    d = join(d, box(p, (0, .742, .212), (.062, .046, .022), .014), .005); q = mirror(p); d = join(d, box(q, (-.105, .745, .155), (.018, .046, .034), .013), .005)
    d = np.minimum(d, rod(p, (-.118, .938, .160), (.118, .938, .160), .036, .010)) # 铺盖卷
    for x in (-.055, .055): d = np.minimum(d, box(p, (x, .835, .211), (.0095, .075, .0045), .003)); d = np.minimum(d, box(p, (x, .800, .216), (.013, .010, .005), .003))
    for x in (-.075, .075): d = np.minimum(d, np.maximum(np.abs(np.hypot(p[:, 1] - .938, p[:, 2] - .160) - .037) - .003, np.abs(p[:, 0] - x) - .008))
    straps = path(q, [(-.072, .860, .108), (-.078, .945, .062), (-.080, .950, .0), (-.082, .905, -.082), (-.088, .820, -.112), (-.105, .745, -.085), (-.120, .705, .0), (-.095, .70, .10)], [.016] * 8, .30, (0, .82, 0))[0]
    return np.minimum(d, straps)

def pack_paint(p, n, bend):
    q = mirror(p); c = np.tile(rgb('9a5f35'), (len(p), 1)); lid = p[:, 1] > .860; c = np.where(lid[:, None], rgb('b0713f'), c); c = c * (.78 + .44 * fbm(p, (18, 30, 18)))[:, None]
    roll = (np.hypot(p[:, 1] - .938, p[:, 2] - .160) < .0385) & (p[:, 2] > .08); r = np.hypot(p[:, 1] - .938, p[:, 2] - .160); k = np.tile(rgb('5b8464'), (len(p), 1)) * (.85 + .3 * fbm(p, 30))[:, None]
    end = np.abs(p[:, 0]) > .114; k = np.where((end & (np.sin(r * 700 + np.arctan2(p[:, 1] - .938, p[:, 2] - .160)) > .2))[:, None], k * .55, k); c = np.where(roll[:, None], k, c)
    band = (np.abs(q[:, 0] + .075) < .0085) & (r > .0375) & (r < .0425) | (np.abs(q[:, 0] + .055) < .0100) & (p[:, 2] > .2065) | (p[:, 2] < .100); c = np.where(band[:, None], np.tile(rgb('54371f'), (len(p), 1)) * (.8 + .4 * fbm(p, 40))[:, None], c)
    m = (np.abs(q[:, 0] + .055) < .0135) & (np.abs(p[:, 1] - .800) < .0105) & (p[:, 2] > .2125); return np.where(m[:, None], rgb('c9a75c'), c)

def hero():
    loose_bones(); skin = 'e9ae88'; hair = '38261f'
    return [
        Part('head', head_shape, (-.19, .90, -.21), (.19, 1.36, .20), 900, face_paint(skin, '7a5a34', '2a1e24'), rigid('head'), 1.2, res=.0035, rough=.62, focus=lambda c: 1 + 1.1 * smooth(-.02, -.10, c[:, 2])),
        hair_part(hero_locks(), hair, hair_mass, 900),
        Part('shirt', shirt_shape, (-.31, .58, -.15), (.31, .98, .15), 420, cloth('d9ccb0'), body_skin, .85),
        Part('vest', vest_shape, (-.17, .65, -.15), (.17, .97, .13), 420, vest_paint('5d6242'), body_skin, 1.0, res=.0035),
        Part('scarf', scarf_shape, (-.13, .80, -.15), (.13, .99, .13), 200, cloth('b23f2c', '5a2a22'), scarf_skin, 1.0),
        Part('belt', belt_shape, (-.16, .57, -.14), (.16, .67, .13), 170, belt_paint, rigid('hips'), 1.0),
        Part('pants', pants_shape, (-.20, .10, -.14), (.20, .66, .13), 470, pants_paint('4c5f4e', '7b5a3c'), leg_skin, .85),
        Part('fore', fore_shape, (-.40, .60, -.07), (-.17, .85, .07), 60, lambda p, n, b: np.tile(rgb(skin), (len(p), 1)), arm_skin, .9, twin=True),
        Part('hand', hand_shape, (-.46, .46, -.09), (-.30, .66, .06), 190, glove_paint('6b4a30', skin), arm_skin, 1.1, twin=True, res=.003),
        Part('boot', boot_shape, (-.18, -.01, -.17), (-.01, .18, .11), 175, boot_paint('6d4527'), boot_skin, 1.0, twin=True),
        Part('pad', pad_shape, (.04, .84, -.10), (.24, 1.00, .10), 90, pad_paint, lambda p: {'arm_R': np.full(len(p), .6, F), 'chest': np.full(len(p), .4, F)}, 1.0, res=.003, loose=True),
        Part('pack', pack_shape, (-.15, .65, -.15), (.15, 1.00, .25), 440, pack_paint, pack_skin, .8, res=.0035, loose=True),
    ]

def main(people):
    # 名字后面可以带冒号和几块泥的名字，只捏那几块，改样子时看得快
    want = dict(o.partition(':')[::2] for o in ONLY)
    for name, (make, size) in people.items():
        if ONLY and name not in want: continue
        frame(); parts = make(); build([p for p in parts if not want.get(name) or p.name in want[name].split(',')], size, OUT + name, BONES)

if __name__ == '__main__': main({'hero': (hero, 1024)})
