"""丧尸、队友和狼。骨架、头、手脚都从 people.py 来，这里换体型、发型和衣服。
用法：python crowd.py <输出目录> [名字…]，名字见最下面的 ALL，之后同样交给 tools/bake_people.gd。
贴图里粗糙度画成 0 的地方会自己发光（眼睛、脓包）。"""
import random, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import people as P
from clay import *
from people import HC, cloth, face_paint, folds, glove_paint, hair_part, lock, rigid

BLOOD = rgb('4a0f0e')
def flat(tone, rough=None):
    """一种颜色，带点深浅。"""
    tone = rgb(tone)
    def f(p, n, bend):
        c = np.tile(tone, (len(p), 1)) * (.82 + .36 * fbm(p, 24))[:, None]
        return c if rough is None else np.concatenate([c, np.full((len(p), 1), rough, F)], 1)
    return f

def glowing(c, on, rough=.7): return np.concatenate([c[:, :3], (rough * (1 - np.clip(on, 0, 1)))[:, None]], 1)
def saw(p, step, amp):
    """撕破的边：绕着身子一圈高低不齐的尖。"""
    a = np.arctan2(p[:, 0], p[:, 2]) * step; return amp * (np.abs((a / math.pi) % 2 - 1) * .7 + noise(np.stack([a, a * 0, a * 0], 1) + 3, 1.7) * .9)

def scaled(part, k, at):
    """整块放大或缩小 k 倍，以 at 为中心。"""
    at = vec(*at); f, g = part.shape, part.paint; back = lambda p: (p - at) / k + at
    part.shape = lambda p: f(back(p)) * k; part.paint = lambda p, n, b: g(back(p), n, b); part.low = (part.low - at) * k + at; part.high = (part.high - at) * k + at
    if part.focus: h = part.focus; part.focus = lambda c: h(back(c))
    return part


# ---- 丧尸的头 ----

def dead_head(gaunt=1.0, jaw=1.0, chin=0.0):
    """gaunt 是脸颊凹进去多少，jaw 是嘴张多大，chin 是双下巴。"""
    def f(p):
        q = mirror(p); d = P.head_shape(p)
        d = join(d, ball(p, (0, 1.030 - .012 * jaw, -.078), (.054, .036, .056)), .035)
        if gaunt: d = carve(d, ball(q, (-.128, 1.072, -.104), (.036, .036, .040)), .040 * gaunt); d = join(d, limb(q, (-.075, 1.103, -.132), (-.135, 1.115, -.070), .012, .011), .022)
        if chin: d = join(d, ball(p, (0, 1.005, -.050), (.105, .055, .085)), .05); d = join(d, ball(q, (-.095, 1.060, -.060), (.062, .060, .070)), .04)
        d = carve(d, ball(q, (-.062, 1.126, -.178), (.034, .028, .030)), .016); d = join(d, ball(q, (-.062, 1.126, -.111), (.032, .030, .036)), .003)
        return carve(d, ball(p, (0, 1.046 - .006 * jaw, -.150), (.034 + .004 * jaw, .012 + .014 * jaw, .042)), .007)
    return f

def dead_face(skin, eye='f0e6a2', brow=None, jaw=1.0, seed=0, char=False):
    skin, eye = rgb(skin), rgb(eye)
    def f(p, n, bend):
        x, y = np.abs(p[:, 0]), p[:, 1]; right = p[:, 0] > 0; front = smooth(-.03, -.07, p[:, 2]); c = np.tile(skin, (len(p), 1))
        spot = lambda cx, cy, r: np.exp(-(((p[:, 0] - cx) / r) ** 2 + ((y - cy) / (r * .8)) ** 2))
        c = mix(c, c * vec(.66, .60, .74), .55 * smooth(.48, .72, fbm(p + seed, (20, 16, 20)))) # 尸斑
        vein = 1 - np.abs(noise(p + seed + 1, 34) * 2 - 1); c = mix(c, c * vec(.62, .58, .72), .30 * smooth(.92, .98, vein))
        e = np.hypot((x - .062) / 1.05, y - 1.126); c = mix(c, c * vec(.42, .30, .34), .85 * front * smooth(.050, .024, e)) # 深眼窝
        lid = np.where(right, .008, .014); ball_ = smooth(.0250, .0235, e) * smooth(lid + .001, lid - .001, y - 1.126 - (x - .062) * .45) * front
        r = np.hypot(x - .060, y - 1.124); w = mix(np.tile(eye, (len(p), 1)), np.tile(eye * vec(.95, .62, .42), (len(p), 1)), smooth(.010, .025, e)); w = mix(np.tile(rgb('1a0d0d'), (len(p), 1)), w, smooth(.0052, .0066, r)); c = mix(c, w, ball_)
        if brow: b = 1.156 + (x - .03) * .20; c = mix(c, rgb(brow), front * smooth(.0085, .0045, np.abs(y - b + .004 * noise(p, 300))) * smooth(.020, .028, x) * smooth(.105, .095, x))
        # 嘴：里面黑红，上下两排牙
        my = y - 1.046 + .006 * jaw; h, wd = .012 + .014 * jaw, .034 + .004 * jaw; m = (x / wd) ** 2 + (my / h) ** 2; inn = front * smooth(1.25, 1.0, m)
        t = np.tile(rgb('2a0a0c'), (len(p), 1)); row = np.abs(my) - h * .52 + .10 * h * np.sin(x * 700 + seed); gap = np.abs(((p[:, 0] + .1) % .0115) - .00575); tooth = smooth(-.0006, .0010, row) * smooth(.0055, .0045, gap); t = mix(t, rgb('d9c99a') * (.75 + .4 * noise(p + seed, 200))[:, None], tooth)
        c = mix(c, t, inn); c = mix(c, c * vec(.75, .42, .42), front * .7 * smooth(1.75, 1.3, m) * (1 - inn))
        drip = noise(np.stack([p[:, 0] * 120, y * 6, y * 0], 1) + seed, 1.0); c = mix(c, BLOOD, front * (1 - inn) * smooth(.40, .60, drip + .25 * smooth(1.05, 1.0, y) - .1) * smooth(.052, .034, x) * smooth(1.055, 1.045, y) * .9) # 嘴角流下来的血
        # 半边脸烂了一块
        s = 1 if seed % 2 else -1; k = spot(.105 * s, 1.150 if seed % 3 else 1.085, .034) + .35 * (fbm(p + seed, 40) - .5); c = mix(c, rgb('6e1f1c') * (.7 + .8 * noise(p, 90))[:, None], smooth(.46, .56, k) * (1 - ball_)); c = mix(c, c * .5, smooth(.10, .04, np.abs(k - .46)) * .7)
        if char: crack = 1 - np.abs(noise(p + 5, 26) * 2 - 1); c = mix(c, rgb('2c1d18'), .75 * smooth(.42, .62, fbm(p + 2, 12))); hot = smooth(.955, .985, crack) * (y > 1.14); return glowing(mix(c, rgb('ff8a2a'), hot), np.maximum(hot, ball_), .75)
        c = mix(c, c * vec(.70, .62, .55), .5 * smooth(.55, .75, fbm(p + 9, 20)))
        return glowing(c, ball_ * (r > .006), .66)
    return f

def head(shape, paint, tris=760): return Part('head', shape, (-.20, .88, -.22), (.20, 1.37, .20), tris, paint, rigid('head'), 1.3, res=.0038, focus=lambda c: 1 + 1.1 * smooth(-.02, -.10, c[:, 2]))


# ---- 头发 ----

def scalp(front=1.245, back=1.09, side=1.13, thick=.010):
    """贴着头皮的一层，front、side、back 是三处的发际线。"""
    def f(p):
        z = p[:, 2]; line = np.where(z < 0, side + (front - side) * smooth(-.02, -.10, z), side + (back - side) * smooth(.0, .09, z))
        return -join(-ball(p, (0, 1.192, .016), (.156 + thick, .156 + thick, .162 + thick)), -(line - p[:, 1]), .008)
    return f

def locks(seed, rows, w=.040, lift=.02, turn=180, messy=25):
    """rows 是几圈 (仰角, 几绺, 多长, 脸前面留多宽不长)。"""
    r = random.Random(seed); L = []
    for up, n, ln, face in rows:
        for i in range(n):
            az = 360 * (i + r.uniform(-.3, .3)) / n; a = min(az % 360, 360 - az % 360)
            if a < face: continue
            L.append(lock(az, up + r.uniform(-6, 6), turn + r.uniform(-messy, messy), ln * r.uniform(.75, 1.2), w * r.uniform(.85, 1.15), lift * r.uniform(.4, 1.5), r.uniform(-.4, .4)))
    return L

def curtain(az, end, w, r=.176, flare=0.0, top=50, wave=0.0):
    """直直垂下来的长发，从头顶 az 方向绕过脑袋一直挂到 end 高度。"""
    a = math.radians(az); d = np.array([-math.sin(a), 0, -math.cos(a)]); pts = []; rad = []
    for i in range(6): u = math.radians(top * (1 - i / 5)); pts.append(HC + d * r * math.cos(u) + [0, r * math.sin(u), 0]); rad.append(w * (.6 + .4 * i / 5))
    for i in range(1, 7): t = i / 6; pts.append(HC + d * (r + flare * t + wave * math.sin(t * 7 + az)) + [0, (end - HC[1]) * t, 0]); rad.append(w * (1 - max(0, t - .45) / .55 * .85))
    return pts, rad

def hang_skin(p): h = smooth(.90, 1.03, p[:, 1]); return {'head': h, 'chest': 1 - h}


# ---- 衣服 ----

def rags(tone, skin, holes=.35, blood=.5, seed=0, stripe=None, dirt='4d3f33'):
    """破衣服：洞里露出皮肉，胸前有血，越往下越脏。"""
    base = cloth(tone, dirt, stripe); skin = rgb(skin)
    def f(p, n, bend):
        c = base(p, n, bend); k = fbm(p + seed * 1.7, (13, 9, 13)); thr = .80 - .22 * holes; inn = smooth(thr, thr + .008, k)
        rib = .75 + .35 * (np.sin(p[:, 1] * 190) * .5 + .5); body = np.tile(skin, (len(p), 1)) * rib[:, None]; body = mix(body, BLOOD, .6 * smooth(.45, .65, noise(p + seed, 40)))
        c = mix(c, body, inn); c = mix(c, c * .42, smooth(.022, .004, np.abs(k - thr)) * (1 - inn))
        if blood: b = fbm(p + 6 + seed, (18, 7, 18)) + .35 * np.exp(-(p[:, 0] / .08) ** 2 - ((p[:, 1] - .86) / .12) ** 2) * (p[:, 2] < 0) - .45; c = mix(c, BLOOD * (.7 + .5 * noise(p, 60))[:, None], .85 * smooth(.62 - .32 * blood, .70 - .32 * blood, b + .22))
        return c
    return f

def top(hem=.600, left=.15, right=.15, jag=.0, fat=0.0, belly=None, puff=0.0, collar=True):
    """上衣。hem 是下摆高度，left、right 是袖子多长（.15 到肘，.33 到手腕，0 是没袖子），jag 是破边多深，fat 是胖多少，belly 是肚子 (高度, 半径)。"""
    def f(p):
        q = mirror(p); e = fat
        d = limb(p, (0, .64, .004), (0, .845, .004), .102 + e, .104 + e * .8, (1.14, .87)); d = join(d, limb(p, (0, .57, .003), (0, .66, .004), .108 + e, .102 + e, (1.10, .89)), .02)
        d = join(d, limb(q, (-.050, .897, .006), P.SHO + P.DOWN * .01, .050 + e * .7, .053 + e * .5), .045 + e * .4)
        if belly: d = join(d, ball(p, (0, belly[0], -.030), (belly[1], belly[1] * .92, belly[1] * .95)), .06)
        if collar: d = join(d, limb(p, (0, .90, .010), (0, .938, .012), .066 + e * .4, .055 + e * .3), .025)
        d = np.maximum(d, hem + (saw(p, 7, jag) if jag else 0) - p[:, 1])
        for side, ln in ((-1, left), (1, right)):
            if not ln: continue
            s = p * vec(-side, 1, 1); a = limb(s, P.SHO, P.SHO + P.DOWN * (ln - .02), .053 + puff + e * .5, (.048 if ln < .2 else .040) + puff + e * .45) + folds(s, (30, 60, 30), .006); t = (s - P.SHO.astype(F)) @ P.DOWN.astype(F)
            a = np.maximum(a, t - ln + (saw((s - P.SHO.astype(F))[:, [1, 0, 2]], 5, jag) if jag else 0)); d = join(d, a, .026)
        return d - folds(p, (16, 34, 16), .007)
    return f

def bare(fat=0.0):
    """露在外面的胳膊，从肩膀到手腕。"""
    def f(p): return limb(p, P.SHO + P.DOWN * .02, P.WRI, .044 + fat * .5, .029 + fat * .35) - .004 * np.sin(np.clip(((p - P.ELB) @ P.DOWN) / .16, 0, 1) * math.pi)
    return f

def flesh(skin, seed=0, hand=False):
    """皮肤：尸斑、青筋、伤口，手指发黑。"""
    skin = rgb(skin)
    def f(p, n, bend):
        c = np.tile(skin, (len(p), 1)); c = mix(c, c * vec(.66, .60, .74), .6 * smooth(.48, .72, fbm(p + seed, (20, 16, 20)))); c = mix(c, c * vec(.6, .56, .7), .28 * smooth(.92, .98, 1 - np.abs(noise(p + seed + 1, 34) * 2 - 1)))
        if hand is not None: c = mix(c, rgb('6e1f1c') * (.7 + .8 * noise(p, 90))[:, None], smooth(.68, .72, fbm(p + seed + 4, 22)))
        if hand: c = mix(c, c * vec(.42, .30, .30), smooth(.060, .100, (p - P.WRI.astype(F)) @ P.DOWN.astype(F)))
        return c
    return f

def living(skin):
    skin = rgb(skin)
    def f(p, n, bend): c = np.tile(skin, (len(p), 1)) * (.93 + .14 * fbm(p, 30))[:, None]; return mix(c, c * vec(1.04, .80, .74), .45 * smooth(.075, .095, (p - P.WRI.astype(F)) @ P.DOWN.astype(F)))
    return f

def legs(cut_l=0.0, cut_r=0.0, fat=0.0, thin=0.0, pads=False):
    """裤子。cut_l、cut_r 是左右裤腿撕到多高，0 是完整的。"""
    def f(p):
        q = mirror(p); d = limb(p, (0, .575, .002), (0, .628, .002), .113 + fat, .110 + fat, (1.10, .90)); e = fat * .55 - thin
        l = limb(q, P.HIP + [0, .005, 0], P.KNE, .080 + e, .056 + e * .8); l = join(l, limb(q, P.KNE, P.ANK + [0, .055, 0], .056 + e * .8, .050 + e * .6), .02); l = join(l, limb(q, P.ANK + [0, .078, .002], P.ANK + [0, .058, .004], .066 + e * .6, .067 + e * .6), .02)
        l = l - folds(q, (18, 46, 18), .009) * (1 - .4 * smooth(.45, .55, q[:, 1]))
        if pads: l = join(l, box(q, (P.KNE[0], P.KNE[1], P.KNE[2] - .050), (.042, .055, .026), .018), .004)
        cut = np.where(p[:, 0] < 0, cut_l, cut_r)
        if cut_l or cut_r: l = np.maximum(l, np.where(cut > 0, cut + saw(q - P.KNE.astype(F), 5, .035) - p[:, 1], -1))
        return join(d, l, .022)
    return f

def shin(p): return limb(p, P.KNE + [0, .04, 0], P.ANK + [0, .01, 0], .043, .036)

def foot(p):
    d = join(limb(p, P.ANK + [0, .05, 0], P.ANK + [0, -.02, 0], .036, .038), limb(p, P.ANK + [0, -.045, .02], P.ANK + [-.004, -.055, -.095], .038, .034, (1.15, 1)), .03)
    for i in range(4): d = join(d, ball(p, (P.ANK[0] - .034 + i * .022, .020, -.112 + abs(i - 2.4) * .006), (.012, .012, .018)), .004)
    return np.maximum(d, .004 - p[:, 1])

def scarred(paint, seed=0):
    """活人的鞋裤穿旧了：加血和泥。"""
    def f(p, n, bend): c = paint(p, n, bend); return mix(c, BLOOD * .8, .6 * smooth(.64, .74, fbm(p + seed + 3, (16, 10, 16))))
    return f

def body(shirt, shirt_paint, pants, pants_paint, skin, boots='4a3222', sole='2a2427', hand=None, seed=0, naked=True, arms=None, tris=(520, 420), fat=0.0, shins=False, feet=False, hand_size=1.0):
    """脖子以下的几块，除了衣服的花样都一样。"""
    w = -P.SHO[0] + .22; g = .10 + fat
    out = [Part('shirt', shirt, (-w - .16, .36, -.17 - g), (w + .16, 1.0, .10 + g), tris[0], shirt_paint, P.torso_skin, .9, res=.0045),
        Part('pants', pants, (-.24 - fat, .08, -.16 - fat), (.24 + fat, .67, .15 + fat), tris[1], pants_paint, P.leg_skin, .85, res=.0045),
        scaled(Part('hand', P.hand_shape, P.TIP_LOW, P.TIP_HIGH, 170, hand or flesh(skin, seed, True), P.arm_skin, 1.0, twin=True, res=.0032), hand_size, P.WRI)]
    if naked: out.append(Part('arm', bare(fat), (-w - .10, .58, -.09 - fat), (P.SHO[0] + .06, .98, .09 + fat), 110, arms or flesh(skin, seed), P.arm_skin, .8, twin=True))
    if shins: out.append(Part('shin', shin, (P.KNE[0] - .07, .06, -.07), (P.KNE[0] + .07, .38, .08), 60, flesh(skin, seed + 1), P.leg_skin, .8, twin=True))
    if feet: out.append(Part('foot', foot, (P.ANK[0] - .07, -.01, -.16), (P.ANK[0] + .07, .18, .09), 130, flesh(skin, seed + 2, None), P.boot_skin, .8, twin=True))
    else: out.append(scaled(Part('boot', P.boot_shape, (P.ANK[0] - .10, -.01, -.17), (P.ANK[0] + .09, .18, .11), 160, scarred(P.boot_paint(boots, sole), seed) if seed else P.boot_paint(boots, sole), P.boot_skin, .9, twin=True), 1 + fat * 1.2, (P.ANK[0], 0, 0)))
    return out


# ---- 各人 ----

def skirt(low, flare, jag=.03):
    def f(p):
        t = np.clip((.66 - p[:, 1]) / (.66 - low), 0, 1); r = .112 + flare * t + .006 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 9) * t; d = np.hypot(p[:, 0] / 1.08, p[:, 2] / .92) - r
        return np.maximum(d, np.maximum(p[:, 1] - .655, low + saw(p, 6, jag) - p[:, 1]))
    return f

def skirt_skin(p):
    k = smooth(.60, .48, p[:, 1]); s = smooth(.05, -.05, p[:, 0]); return {'hips': 1 - k * .85, 'leg_L': k * .85 * s, 'leg_R': k * .85 * (1 - s)}

def zombie_hero():
    skin = '93a383'; L = P.hero(); keep = {p.name: p for p in L}
    keep['head'] = head(dead_head(.6, .7), dead_face(skin, brow='2a1e24', jaw=.7, seed=4), 900); keep['fore'].paint = flesh(skin, 1); keep['hand'].paint = glove_paint('4d3826', skin)
    keep['shirt'].paint = rags('a39d86', skin, .5, .8, 2); keep['vest'].paint = scarred(P.vest_paint('4d523c'), 1); keep['pants'].paint = scarred(P.pants_paint('434f45', '63503a'), 2); keep['scarf'].paint = cloth('7d3227', '3a2020')
    return list(keep.values())

def walker():
    skin = '93a67c'; L = locks(5, [(62, 7, .13, 0), (34, 11, .13, 35), (8, 10, .10, 70)], .036, .030, messy=45)
    plaid = lambda p, n, c: mix(mix(c, c * .55, .8 * (np.sin(p[:, 1] * 150) > .55)), c * vec(1.5, 1.35, 1.0), .55 * (np.sin((p[:, 0] + p[:, 2] * .4) * 150) > .72))
    return [head(dead_head(), dead_face(skin, seed=1)), hair_part(L, '4a3a2c', scalp(1.27, 1.08, 1.13), 520)] + body(top(.545, .17, .09, .045), rags('8f4636', skin, .55, .6, 1, plaid), legs(0, .20), rags('55504e', skin, .30, .3, 3), skin, shins=True, seed=1)

def walker_b():
    skin = 'a9b39a'; L = [curtain(a, e, .046, .172, .012, 60) for a, e in ((38, .985), (62, .96), (86, .93), (110, .955), (134, .93), (158, .95), (182, .925), (206, .95), (230, .935), (254, .97), (280, .945), (304, .99), (330, 1.09))] + locks(9, [(60, 6, .16, 0)], .045, .006, 170)
    dots = lambda p, n, c: mix(c, rgb('d8cfae'), smooth(.30, .22, np.hypot((np.arctan2(p[:, 0], p[:, 2]) * 7) % 1 - .5, (p[:, 1] * 34) % 1 - .5)) * .75)
    h = hair_part(L, '3a2a26', scalp(1.255, 1.02, 1.05, .014), 560); h.skin = hang_skin
    return [head(dead_head(.8, .6), dead_face(skin, brow='2e2224', jaw=.6, seed=2)), h, Part('skirt', skirt(.33, .075, .05), (-.24, .28, -.22), (.24, .67, .22), 210, rags('6d86a8', skin, .3, .4, 5, dots), skirt_skin, .9)] \
        + body(top(.62, .11, .15, .02), rags('6d86a8', skin, .3, .6, 4, dots), legs(.0, .24, thin=.018), rags('3b3540', skin, .7, .2, 5), skin, '5b2e2a', shins=True, seed=2)

def hardhat(p):
    d = np.maximum(ball(p, (0, 1.232, .008), (.196, .172, .206)), 1.226 - p[:, 1]); brim = np.maximum(np.hypot(p[:, 0], (p[:, 2] + .018) / 1.12) - .212, np.abs(p[:, 1] - 1.226) - .008)
    for x in (-.052, 0, .052): d = join(d, np.maximum(ball(p, (0, 1.232, .008), (.206, .186, .216)), np.maximum(np.abs(p[:, 0] - x) - .011, 1.24 - p[:, 1])), .006)
    return join(d, brim, .010)
def hardhat_paint(p, n, bend):
    c = np.tile(rgb('e8892a'), (len(p), 1)); worn = smooth(.60, .70, fbm(p, 30) + np.clip(bend, 0, .3)); c = mix(c, rgb('b9a88e'), worn * .8); c = mix(c, c * .5, .7 * smooth(.62, .72, fbm(p + 4, (12, 20, 12)))); c = mix(c, BLOOD, .8 * smooth(.63, .70, fbm(p + 8, 14)) * (p[:, 0] > 0)); return np.concatenate([c, np.full((len(p), 1), .42, F)], 1)

def hivis(p, n, c):
    y = p[:, 1]; v = (np.abs(p[:, 0]) < .125) & (y > .60) & (np.hypot(p[:, 0], (y - .97) / 1.3) > .075); o = np.tile(rgb('e2762a'), (len(p), 1)) * (.8 + .35 * fbm(p, 16))[:, None]
    o = np.where(((np.abs(y - .70) < .017) | (np.abs(np.abs(p[:, 0]) - .068) < .014) & (y > .70))[:, None], rgb('e6e08a'), o); o = np.where((np.abs(p[:, 0]) < .004)[:, None] & (p[:, 2] < 0)[:, None], o * .4, o); return np.where(v[:, None], o, c)

def worker():
    skin = '9aa88a'; L = locks(7, [(10, 12, .10, 60)], .036, .012)
    return [head(dead_head(.8, 1.0), dead_face(skin, brow='4a3a30', seed=3)), hair_part(L, '51453a', scalp(1.24, 1.06, 1.10), 260), Part('hat', hardhat, (-.24, 1.20, -.28), (.24, 1.45, .24), 330, hardhat_paint, rigid('head'), .9)] \
        + body(top(.585, .30, .16, .025), rags('4d6484', skin, .25, .55, 6, hivis), legs(0, 0, pads=True), rags('4d6484', skin, .35, .3, 7), skin, '7a5426', hand=glove_paint('a88a52', skin), seed=3)

def hood(p):
    d = ball(p, (0, 1.180, .028), (.196, .200, .196)); d = join(d, ball(p, (0, 1.10, .150), (.090, .100, .070)), .05); d = join(d, limb(p, (0, .925, .012), (0, 1.03, .022), .105, .125), .05); d = d - folds(p, (18, 30, 18), .008)
    return -join(-d, ball(p, (0, 1.130, -.190), (.116, .132, .165)), .012)
def runner():
    skin = '8c9fa0'; pocket = lambda p, n, c: mix(c, c * .5, smooth(.004, .001, np.abs(np.maximum(np.abs(p[:, 0]) - .07 + (p[:, 1] - .66) * .4, np.abs(p[:, 1] - .67) - .045))) * (p[:, 2] < 0))
    side = lambda p, n, c: mix(c, rgb('dcd6c8'), smooth(.012, .009, np.abs(p[:, 2] - .004)) * (np.abs(p[:, 0]) > .10))
    hs = lambda p: {'head': smooth(.95, 1.04, p[:, 1]), 'chest': 1 - smooth(.95, 1.04, p[:, 1])}
    return [head(dead_head(1.0, 1.2), dead_face(skin, 'f2c24a', jaw=1.2, seed=5)), Part('hood', hood, (-.24, .86, -.20), (.24, 1.42, .26), 520, cloth('6b4a7d', '3a2c3c'), hs, .9)] \
        + body(top(.575, .325, .23, .03), rags('6b4a7d', skin, .30, .5, 8, pocket), legs(.0, .17, thin=.008), rags('8b8c8e', skin, .25, .35, 9, side), skin, 'b8402f', 'e2dccb', shins=True, seed=5)

def pustules(where, r, tone, hot):
    """身上鼓的包，中间发亮。返回形状和颜色。"""
    tone, hot = rgb(tone), rgb(hot); C = [vec(*c) for c in where]
    def shape(p): 
        d = np.full(len(p), 9, F)
        for c, k in zip(C, r): d = join(d, np.linalg.norm(p - c, axis=1) - k, .03)
        return d + .004 * noise(p, 60)
    def paint(p, n, bend):
        g = np.max([(((p - c) / np.maximum(np.linalg.norm(p - c, axis=1, keepdims=True), 1e-5)) * (np.sign(c) * vec(.25, .25, 1) / np.linalg.norm(vec(.25, .25, 1)))).sum(1) for c in C], 0); on = smooth(.72, .97, g + .3 * (noise(p, 60) - .5))
        return glowing(mix(np.tile(tone, (len(p), 1)) * (.7 + .6 * noise(p, 50))[:, None], hot, on), on, .5)
    return shape, paint

def spitter():
    skin = '9aa850'; s, c = pustules([(0, .978, -.066), (-.052, .950, -.050), (.050, .940, -.052), (.095, 1.24, -.080), (-.10, 1.26, .02), (.03, 1.32, .02), (-.075, .84, -.098), (.05, .76, -.098)], [.066, .040, .042, .026, .034, .030, .028, .030], '7f9440', 'c6f25a')
    slime = rags('6e4a38', skin, .8, .0, 10); acid = rgb('b5e04a')
    def shirt(p, n, bend): a = slime(p, n, bend); k = noise(np.stack([p[:, 0] * 45, p[:, 1] * 5, p[:, 0] * 0], 1), 1.0) + .5 * np.exp(-(p[:, 0] / .07) ** 2) * smooth(.62, .92, p[:, 1]); on = smooth(.98, 1.06, k) * (p[:, 2] < 0); return glowing(mix(a, acid, on), on * .6)
    skull = dead_head(.4, 1.6); face = dead_face(skin, 'e8f59a', jaw=1.6, seed=6)
    return [head(skull, face), Part('goo', s, (-.16, .72, -.17), (.16, 1.37, .07), 400, c, hang_skin, 1.0)] + body(top(.60, .12, .0, .05), shirt, legs(.22, .15), rags('4f4034', skin, .4, .2, 11), skin, shins=True, seed=6)

def screamer():
    skin = 'c9c6b2'; L = [curtain(a, e, .040, .172, .004, 62, .006) for a, e in ((44, .80), (54, .76), (66, .70), (88, .74), (112, .70), (136, .73), (160, .69), (184, .74), (208, .70), (232, .73), (256, .70), (280, .74), (300, .70), (318, .80))] + locks(4, [(64, 6, .15, 0)], .042, .004, 178)
    h = hair_part(L, '201b22', scalp(1.26, 1.0, 1.05, .012), 760); h.skin = hang_skin
    gown = rags('d9d8cc', skin, .25, .8, 12, lambda p, n, c: mix(c, rgb('8fb0b5'), .7 * smooth(.30, .22, np.hypot((np.arctan2(p[:, 0], p[:, 2]) * 6) % 1 - .5, (p[:, 1] * 26) % 1 - .5))))
    return [head(dead_head(1.3, 2.3), dead_face(skin, 'ff5a40', jaw=2.3, seed=8)), h, Part('skirt', skirt(.26, .095, .07), (-.26, .20, -.24), (.26, .67, .24), 260, gown, skirt_skin, .9)] \
        + body(top(.62, .20, .20, .03), gown, legs(.40, .40, thin=.02), flat('6d6a62'), skin, shins=True, feet=True, seed=8)

def bomber():
    P.frame(.018, .006); skin = 'a07a5c'; s, c = pustules([(-.10, .80, -.155), (.115, .72, -.165), (.0, .64, -.20), (.02, .84, -.15), (-.13, .66, -.13), (.13, .845, -.08), (-.02, .80, .125), (.09, .70, .13), (-.10, .90, .08), (-.10, 1.27, -.05), (.10, 1.29, .03)], [.046, .056, .046, .032, .038, .038, .055, .045, .042, .036, .042], '8a4a30', 'ff9a30')
    return [head(dead_head(.5, 1.0, .5), dead_face(skin, 'ffc040', seed=9, char=True)), Part('boils', s, (-.19, .58, -.26), (.19, 1.35, .20), 520, c, lambda p: {'head': smooth(1.0, 1.02, p[:, 1]), 'chest': smooth(.70, .84, p[:, 1]) * (1 - smooth(1.0, 1.02, p[:, 1])), 'spine': 1 - smooth(.70, .84, p[:, 1])}, .9)] \
        + body(top(.60, .10, .16, .05, .018, (.73, .165)), rags('97392c', skin, 1.0, .0, 13), legs(.18, 0, .025), rags('4d4a4c', skin, .4, .1, 14), skin, shins=True, seed=9, fat=.018)

def helmet(p):
    d = ball(p, (0, 1.195, .012), (.205, .200, .212)); d = np.maximum(d, 1.075 - p[:, 1]); d = -join(-d, box(p, (0, 1.10, -.20), (.150, .125, .165), .05), .010)
    d = join(d, np.maximum(np.abs(ball(p, (0, 1.195, .012), (.208, .203, .216))) - .010, np.abs(p[:, 1] - 1.236) - .012), .003); return d
def visor(p):
    d = np.abs(ball(p, (0, 1.150, -.005), (.196, .215, .212))) - .005; return np.maximum(np.maximum(d, np.abs(p[:, 1] - 1.150) - .078), p[:, 2] + .075)
def visor_paint(p, n, bend):
    c = mix(np.tile(rgb('27333d'), (len(p), 1)), np.tile(rgb('7d9aa6'), (len(p), 1)), smooth(1.12, 1.23, p[:, 1] + p[:, 0] * .35) * .8); a = np.arctan2(p[:, 1] - 1.17, p[:, 0] - .06); r = np.hypot(p[:, 1] - 1.17, p[:, 0] - .06)
    crack = smooth(.10, .02, np.abs(np.sin(a * 3.5 + noise(p, 30) * 1.5)) * r * 12) * smooth(.085, .03, r); c = mix(c, rgb('dfe8ea'), crack * .8); c = mix(c, BLOOD, .8 * smooth(.62, .68, fbm(p + 3, 18)))
    e = np.hypot(np.abs(p[:, 0]) - .058, (p[:, 1] - 1.128) * 1.25); on = smooth(.017, .010, e); c = mix(c, rgb('f5e08a'), on); c = np.where((np.abs(p[:, 1] - 1.150) > .068)[:, None], rgb('1f2228'), c); return glowing(c, on, .22)
def armor(p):
    q = mirror(p); core = top(.60, 0, 0, fat=.012, collar=False)(p); d = core - .020; d = np.maximum(d, np.maximum(p[:, 1] - .93, .67 - p[:, 1])); d = -join(-d, np.hypot(q[:, 0] - P.SHO[0] + .03, (p[:, 1] - .885) / 1.5) - .078, .008)
    d = join(d, ball(q, P.SHO + [-.012, .006, 0], (.082, .068, .086)), .004); d = join(d, box(p, (0, .845, -.128), (.085, .045, .022), .012), .004)
    for x in (-.075, 0, .075): d = join(d, box(p, (x, .725, -.135), (.030, .036, .026), .010), .003)
    return d
def riot():
    P.frame(.022, .004); skin = '93a283'
    def kit(p, n, bend): c = flat('343943')(p, n, bend); c = mix(c, c * 1.5 + .03, .5 * smooth(.62, .70, fbm(p, 34))); t = (np.abs(p[:, 1] - .850) < .016) & (np.abs(p[:, 0]) < .066) & (p[:, 2] < -.12); c = np.where(t[:, None], rgb('d9d4c2'), c); return np.concatenate([mix(c, BLOOD, .8 * smooth(.60, .68, fbm(p + 8, 11))), np.full((len(p), 1), .55, F)], 1)
    ask = lambda p: (lambda s: {'chest': 1 - s, 'arm_L': s * (p[:, 0] < 0), 'arm_R': s * (p[:, 0] > 0)})(.6 * smooth(-P.SHO[0] - .04, -P.SHO[0] + .02, np.abs(p[:, 0])) * (p[:, 1] > .83))
    return [head(dead_head(.8, 1.0), dead_face(skin, seed=10), 420), Part('helmet', helmet, (-.24, 1.05, -.24), (.24, 1.42, .25), 330, flat('2d323b', .4), rigid('head'), .9), Part('visor', visor, (-.23, 1.05, -.24), (.23, 1.25, -.05), 130, visor_paint, rigid('head'), 1.1, res=.0035),
        Part('armor', armor, (-.27, .64, -.21), (.27, 1.0, .20), 560, kit, ask, .9)] + body(top(.59, .335, .335, fat=.010), rags('3c4150', skin, .15, .3, 15), legs(0, 0, .010, pads=True), rags('30333d', skin, .2, .3, 16), skin, '26262a', hand=glove_paint('26282e', skin), seed=10, naked=False, fat=.010)

def fat():
    P.frame(.060, .022); skin = 'a3ad8a'; e = .058; L = [lock(az, 34, t, .20, .020, .004, .0) for az, t in ((262, 40), (270, 52), (278, 64), (255, 30))] + locks(2, [(6, 9, .06, 95)], .030, .006)
    tank = rags('d8cda9', skin, .35, .7, 17, lambda p, n, c: mix(c, c * .72, .5 * (np.sin(np.arctan2(p[:, 0], p[:, 2]) * 60) > .2))); raw = flesh(skin, 4)
    def tummy(p, n, bend): # 汗衫太短，肚子露在外头
        y = p[:, 1] - .05 * noise(np.stack([np.arctan2(p[:, 0], p[:, 2]) * 3, p[:, 1] * 0, p[:, 1] * 0], 1), 1.0); on = smooth(.700, .704, y) * smooth(.24, .23, np.abs(p[:, 0])); c = mix(raw(p, n, bend), tank(p, n, bend), on); c = mix(c, c * .5, smooth(.008, .001, np.abs(y - .700))); nav = np.hypot(p[:, 0], p[:, 1] - .645) ; return mix(c, c * .35, smooth(.013, .006, nav) * (p[:, 2] < 0))
    return [head(dead_head(0, .9, 1.4), dead_face(skin, jaw=.9, brow='3a2d24', seed=7)), hair_part(L, '46362a', scalp(1.34, 1.06, 1.12), 240)] \
        + body(top(.575, .06, .06, 0, e, (.72, .215)), tummy, legs(0, 0, .055), scarred(P.pants_paint('4a6386', '6b5a48'), 5), skin, '3a3230', seed=7, fat=e * .8, tris=(620, 420), hand_size=1.15)

def gas_hood(p):
    d = ball(p, (0, 1.175, .010), (.205, .205, .205)); d = join(d, limb(p, (0, .93, .008), (0, 1.05, .01), .135, .165), .06); d = d - folds(p, (14, 22, 14), .010)
    return d
def mask(p):
    q = mirror(p); d = box(p, (0, 1.155, -.168), (.142, .072, .050), .036); d = join(d, box(p, (0, 1.060, -.180), (.062, .055, .045), .030), .02)
    d = carve(d, box(p, (0, 1.160, -.236), (.112, .045, .026), .020), .006); return np.minimum(d, rod(q, (-.050, 1.050, -.185), (-.115, 1.015, -.265), .044, .008))
def mask_paint(p, n, bend):
    c = flat('2b2c31')(p, n, bend); w = (np.abs(p[:, 0]) < .112) & (np.abs(p[:, 1] - 1.160) < .045) & (p[:, 2] < -.18); g = mix(np.tile(rgb('1c2a24'), (len(p), 1)), np.tile(rgb('5f7d6a'), (len(p), 1)), smooth(1.13, 1.22, p[:, 1] + p[:, 0] * .3)); c = np.where(w[:, None], g, c)
    e = np.hypot(np.abs(p[:, 0]) - .052, (p[:, 1] - 1.155) * 1.4); on = smooth(.024, .014, e) * w; c = mix(c, rgb('ff5a34'), on); cap = (p[:, 1] < 1.09) & (np.abs(p[:, 0]) > .066); c = np.where(cap[:, None], np.tile(rgb('8a8d90'), (len(p), 1)) * (.7 + .5 * fbm(p, 40))[:, None], c); return glowing(c, on, .35)
def tanks(p):
    q = mirror(p); d = rod(q, (-.085, .66, .275), (-.085, .97, .275), .074, .030); d = np.minimum(d, rod(q, (-.085, .96, .275), (-.085, 1.015, .275), .022, .005)); d = np.minimum(d, box(p, (0, .82, .235), (.13, .022, .040), .008)); return np.minimum(d, path(p, [(-.085, 1.01, .275), (-.13, 1.08, .24), (-.17, 1.07, .10), (-.15, 1.03, -.08), (-.115, 1.01, -.24)], [.016] * 5)[0])
def tank_paint(p, n, bend): c = flat('8f9498')(p, n, bend); c = np.where((np.abs(p[:, 1] - .86) < .022)[:, None], rgb('c0392b'), c); c = np.where(((p[:, 2] < .22) | (p[:, 1] > .985))[:, None], rgb('2a2a2e'), c); return np.concatenate([mix(c, rgb('6d3c22'), .8 * smooth(.60, .70, fbm(p, 22))), np.full((len(p), 1), .45, F)], 1)

def brute():
    P.frame(.105, .034); skin = 'a56a52'; e = .070; yellow = 'd9a02c'
    def suit(p, n, c): c = np.where((np.abs(p[:, 0]) < .006)[:, None] & (p[:, 2] < 0)[:, None] & (p[:, 1] > .60)[:, None], rgb('3a3226'), c); t = np.abs(p[:, 1] - .640) < .020; return np.where(t[:, None], rgb('3a3a3e'), c)
    at = (0, .93, 0)
    return [scaled(Part('hood', gas_hood, (-.25, .86, -.24), (.25, 1.42, .25), 520, rags(yellow, skin, .15, .4, 20), rigid('head'), .9), .86, at), scaled(Part('mask', mask, (-.20, .95, -.33), (.20, 1.25, -.09), 420, mask_paint, rigid('head'), 1.2, res=.0038), .86, at),
        Part('tanks', tanks, (-.20, .63, -.28), (.20, 1.10, .37), 400, tank_paint, rigid('chest'), .7, res=.005)] \
        + body(top(.58, .335, .24, .04, e, (.74, .220), puff=.012), rags(yellow, skin, .45, .55, 18, suit), legs(0, 0, .065, pads=True), rags(yellow, skin, .4, .4, 19), skin, '2a2a2c', hand=flesh(skin, 9, True), seed=9, fat=e, tris=(640, 460), hand_size=1.35)


# 队友
def straw(p):
    r = np.hypot(p[:, 0], p[:, 2] - .01); wave = .014 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 3 + .6) - .10 * np.clip(r - .17, 0, 1)
    d = np.maximum(r - .315, np.abs(p[:, 1] - 1.262 - wave) - .008); c = np.maximum(ball(p, (0, 1.262, .01), (.188, .150, .192)), 1.255 - p[:, 1]); return join(d, -join(-c, -(p[:, 1] - 1.392), .02), .012)
def straw_paint(p, n, bend):
    r = np.hypot(p[:, 0], p[:, 2] - .01); a = np.arctan2(p[:, 0], p[:, 2]); w = np.sin(np.where(p[:, 1] > 1.285, p[:, 1], r) * 520) * np.sin(a * 46 + np.floor(np.where(p[:, 1] > 1.285, p[:, 1], r) * 83) * 1.57)
    c = np.tile(rgb('d9b466'), (len(p), 1)) * (.86 + .16 * w)[:, None]; return mix(c, rgb('a8432f') * (.85 + .3 * fbm(p, 30))[:, None], smooth(.020, .018, np.abs(p[:, 1] - 1.297)) * (r < .20))
def apron(p):
    d = np.abs(top(.60, 0, 0, collar=False)(p) - .008) - .005; d = np.maximum(d, np.maximum(p[:, 2] + .015, np.maximum(np.abs(p[:, 0]) - .085 - .08 * smooth(.72, .66, p[:, 1]), np.maximum(p[:, 1] - .86, .64 - p[:, 1]))))
    s = np.abs(np.hypot(p[:, 0] / 1.06, p[:, 2] / .90) - .122 - .05 * np.clip((.65 - p[:, 1]) / .25, 0, 1) - .004 * np.sin(p[:, 0] * 80)) - .005; s = np.maximum(s, np.maximum(p[:, 2] + .03, np.maximum(p[:, 1] - .665, .40 - p[:, 1]))); d = join(d, s, .01)
    return join(d, box(p, (0, .565, -.150), (.060, .038, .014), .010), .004)
def lin():
    skin = 'e2a981'; L = [curtain(a, e, .046, .168, -.02, 30) for a, e in ((58, 1.06), (82, 1.03), (108, 1.05), (252, 1.05), (278, 1.03), (302, 1.06))] + [lock(180, 5, 180, .06, .060, .03, 0), lock(168, -2, 175, .07, .055, .035, 0), lock(194, -2, 185, .07, .055, .035, 0)]
    face = Part('head', P.head_shape, (-.19, .90, -.21), (.19, 1.36, .20), 820, face_paint(skin, '4d3a2a', '75706c', 'lin'), rigid('head'), 1.2, res=.0035, rough=.62, focus=lambda c: 1 + 1.1 * smooth(-.02, -.10, c[:, 2]))
    ap = Part('apron', apron, (-.19, .38, -.22), (.19, .88, .02), 260, cloth('e6dabd', '8a7354'), None, .9); ts = P.torso_skin
    def ask(p): w = skirt_skin(p); k = smooth(.62, .66, p[:, 1]); t = ts(p); return {b: t.get(b, 0) * k + w.get(b, 0) * (1 - k) for b in {*t, *w}}
    ap.skin = ask; check = lambda p, n, c: mix(c, rgb('dfe0c0'), .5 * smooth(.35, .28, np.hypot((np.arctan2(p[:, 0], p[:, 2]) * 8) % 1 - .5, (p[:, 1] * 38) % 1 - .5)))
    return [face, hair_part(L, '8f8983', scalp(1.24, 1.05, 1.10, .012), 380), Part('hat', straw, (-.34, 1.20, -.34), (.34, 1.42, .35), 420, straw_paint, rigid('head'), .75), ap, Part('scarf', P.scarf_shape, (-.13, .80, -.15), (.13, .99, .13), 180, cloth('d9a441', '8a6a34'), rigid('chest'), 1.0)] \
        + body(top(.555, .19, .19, fat=.012), cloth('74934f', '4f5c38', check), legs(0, 0, .006), P.pants_paint('4c6486', '6b7f9c'), skin, '6d4b30', hand=living(skin), arms=living(skin))

def cap(p):
    d = np.maximum(ball(p, (0, 1.222, .012), (.180, .168, .186)), 1.222 - p[:, 1]); b = np.maximum(ball(p, (0, 1.232, -.175), (.122, .030, .125)), 1.226 - p[:, 1] - .10 * np.abs(p[:, 0]) * 0); return np.minimum(join(d, b, .010), ball(p, (0, 1.392, .012), (.014, .010, .014)))
def cap_paint(p, n, bend):
    c = cloth('35618f', '243b55')(p, n, bend); c = mix(c, c * .6, smooth(.003, .001, np.abs(np.sin(np.arctan2(p[:, 0], p[:, 2] - .012) * 3)) * np.hypot(p[:, 0], p[:, 2]))); badge = np.maximum(np.abs(p[:, 0]) - .050, np.abs(p[:, 1] - 1.300) - .030); c = np.where(((badge < 0) & (p[:, 2] < -.05))[:, None], rgb('e6dabd'), c)
    g = np.hypot(p[:, 0], (p[:, 1] - 1.300)); return np.where(((np.abs(g - .012) < .005) & (p[:, 2] < -.05))[:, None], rgb('c65a2c'), c)
def dungaree(p):
    d = np.abs(top(.60, 0, 0, collar=False)(p) - .008) - .006; f = np.maximum(p[:, 1] - .845, np.abs(p[:, 0]) - .088); q = mirror(p); s = np.abs(q[:, 0] + .068) - .014; d = np.maximum(d, np.minimum(np.where(p[:, 2] < 0, np.minimum(np.maximum(f, .60 - p[:, 1]), s), np.minimum(s, p[:, 1] - .72)), p[:, 1] - .655)); d = np.maximum(d, .635 - p[:, 1])
    return join(d, box(p, (0, .775, -.108), (.048, .034, .014), .008), .003)
def can():
    skin = 'e6aa80'; L = locks(12, [(6, 14, .085, 50)], .036, .016, messy=30)
    face = Part('head', P.head_shape, (-.19, .90, -.21), (.19, 1.36, .20), 820, face_paint(skin, '4f6d86', '5a3a22', 'can'), rigid('head'), 1.2, res=.0035, rough=.62, focus=lambda c: 1 + 1.1 * smooth(-.02, -.10, c[:, 2]))
    den = cloth('3d5f8c', '2c3b4d')
    def bib(p, n, bend): c = den(p, n, bend); q = mirror(p); b = smooth(.009, .007, np.hypot(q[:, 0] + .068, p[:, 1] - .830)) * (p[:, 2] < 0); return mix(c, rgb('d0b060'), b)
    return [face, hair_part(L, '6e4424', scalp(1.24, 1.05, 1.10, .010), 300), Part('hat', cap, (-.20, 1.20, -.32), (.20, 1.42, .22), 330, cap_paint, rigid('head'), .9), Part('bib', dungaree, (-.17, .62, -.16), (.17, .97, .15), 330, bib, P.torso_skin, .9, res=.0035), Part('belt', P.belt_shape, (-.16, .57, -.14), (.16, .67, .13), 170, P.belt_paint, rigid('hips'), 1.0)] \
        + body(top(.60, .15, .15), cloth('d9692f', '7a3c22'), legs(0, 0, .002, pads=True), P.pants_paint('3d5f8c', '35507a'), skin, '5a4030', hand=glove_paint('b98a45', skin), arms=living(skin))


# ---- 狼。骨头的名字和人一样多，前腿就是胳膊 ----
def wolf_frame():
    P.BONES.clear(); P.BONES.update({'hips': ['', 0, .500, .240], 'spine': ['hips', 0, .530, .070], 'chest': ['spine', 0, .530, -.120], 'head': ['chest', 0, .610, -.300]})
    for s, m in (('_L', -1), ('_R', 1)):
        for b, up, x, y, z in (('arm', 'chest', .085, .470, -.190), ('fore', 'arm', .085, .300, -.150), ('hand', 'fore', .085, .100, -.180), ('leg', 'hips', .080, .470, .270), ('shin', 'leg', .088, .310, .215), ('foot', 'shin', .088, .170, .325)): P.BONES[b + s] = [up if up in ('chest', 'hips') else up + s, x * m, y, z]

WB = {k: (-.085 if 'arm' in k or 'fore' in k or 'hand' in k else -.088, y, z) for k, y, z in (('arm', .47, -.19), ('fore', .30, -.15), ('hand', .10, -.18), ('leg', .47, .27), ('shin', .31, .215), ('foot', .17, .325))}
def fur(p, amp=.012):
    """一撮撮往后倒的毛。"""
    q = p + .02 * (noise(p, 16) - .5)[:, None]; return amp * (noise(q + 4, (46, 40, 13)) + .4 * noise(q, (90, 80, 26)))
def wolf_body(p):
    d = join(ball(p, (0, .500, -.110), (.125, .165, .190)), ball(p, (0, .505, .120), (.095, .118, .190)), .09); d = join(d, ball(p, (0, .500, .270), (.098, .125, .120)), .06); d = join(d, limb(p, (0, .560, -.200), (0, .640, -.330), .112, .092), .06)
    d = join(d, ball(p, (0, .640, -.090), (.060, .060, .170)), .05); q = mirror(p); d = join(d, ball(q, (-.070, .450, -.180), (.055, .105, .075)), .04); d = join(d, ball(q, (-.066, .440, .265), (.056, .105, .085)), .04)
    tail = path(p, [(0, .540, .360), (0, .520, .440), (0, .420, .530), (0, .310, .580), (0, .230, .590)], [.036, .050, .062, .048, .010])[0]; return join(d, tail, .04) - fur(p)
def wolf_head(p):
    q = mirror(p); d = join(ball(p, (0, .655, -.395), (.092, .088, .098)), limb(p, (0, .570 + .06, -.300), (0, .655, -.370), .096, .085), .04); d = join(d, limb(p, (0, .645, -.455), (0, .630, -.590), .050, .034, (1.05, 1)), .035) # 吻部
    d = join(d, ball(q, (-.068, .625, -.390), (.044, .052, .060)), .03) - fur(p, .007) * (p[:, 2] > -.45); jaw = limb(p, (0, .600, -.430), (0, .565, -.560), .036, .022, (1.0, 1)); d = np.minimum(join(d, jaw, .012), ball(p, (0, .650, -.622), (.018, .015, .015)))
    d = carve(d, box(p, (0, .600, -.560), (.060, .009, .075), .004, [[1, 0, 0], [0, .97, -.24], [0, .24, .97]]), .006); d = carve(d, ball(q, (-.056, .688, -.470), (.022, .016, .020)), .010)
    e = np.maximum(limb(q, (-.052, .725, -.365), (-.078, .815, -.350), .036, .006), -ball(q, (-.066, .775, -.392), (.018, .045, .016))); d = join(d, e, .010)
    for z in (-.585, -.530): d = np.minimum(d, limb(q, (-.024, .622, z), (-.024, .592, z - .004), .0065, .0015))
    return d
def wolf_legs(front):
    a, b, c = (np.array(WB[k]) for k in (('arm', 'fore', 'hand') if front else ('leg', 'shin', 'foot')))
    def f(p):
        if front: d = join(limb(p, a, b, .060, .038), limb(p, b, c, .036, .027), .02); g = c
        else: g = np.array([-.088, .070, .300]); d = join(join(limb(p, a, b, .078, .048), limb(p, b, c, .044, .026), .02), limb(p, c, g, .027, .025), .012)
        d = d - fur(p, .007); paw = ball(p, g + [0, -g[1] + .034, -.028], (.040, .034, .058)); paw = join(paw, limb(p, g, g + [0, -g[1] + .05, 0], .027, .027), .02)
        for i in (-1, 0, 1): paw = join(paw, ball(p, g + [i * .023, -g[1] + .022, -.080 + abs(i) * .008], (.014, .018, .018)), .004); paw = np.minimum(paw, limb(p, g + [i * .023, -g[1] + .024, -.092 + abs(i) * .008], g + [i * .023, -g[1] + .008, -.112 + abs(i) * .008], .005, .001))
        return np.maximum(join(d, paw, .012), .002 - p[:, 1])
    return f
def wolf_paint(p, n, bend):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = np.tile(rgb('6d665e'), (len(p), 1)); belly = smooth(.47, .36, y) * smooth(.10, .0, np.abs(z + .02) - .3); c = mix(c, rgb('a89c8a'), .8 * belly * smooth(.28, .40, y)); c = mix(c, rgb('3a3536'), .75 * smooth(.56, .66, y + .08 * noise(p, 14)) * (z > -.36)); c = mix(c, rgb('3a3536'), .7 * smooth(.16, .07, y))
    hair = noise(p + .02 * (noise(p, 25) - .5)[:, None], (90, 60, 16)); c = c * (.72 + .55 * hair)[:, None]; head_ = z < -.42; c = np.where((head_ & (y < .655))[:, None], mix(c, rgb('a89c8a') * (.8 + .4 * hair)[:, None], .6), c)
    sore = fbm(p + 11, 11); c = mix(c, rgb('7a2622') * (.6 + .9 * noise(p, 70))[:, None], smooth(.70, .73, sore) * (y > .16)); c = mix(c, c * .45, smooth(.03, .005, np.abs(sore - .695)) * (y > .16))
    mouth = (np.abs(y - .600 + (z + .56) * -.24) < .0125) & (z < -.47) & (x < .047); c = np.where(mouth[:, None], rgb('4a1014'), c); c = np.where(((z < -.606) & (y > .632))[:, None], rgb('1c181b'), c); tooth = ((np.abs(z + .585) < .008) | (np.abs(z + .532) < .008)) & (np.abs(x - .024) < .008) & (y < .619) & (y > .588); c = np.where(tooth[:, None], rgb('e6dcb8'), c); c = np.where(((y < .034) & (n[:, 2] < .2) & (np.abs(((x - .073) % .023) - .0) < .0))[:, None], rgb('2a2424'), c)
    e = np.hypot((z + .474) * .8, (y - .688 + (x - .056) * -.4) * 1.5); on = smooth(.0150, .0105, e) * (x > .028) * (x < .08); c = mix(c, c * .3, smooth(.028, .016, e) * (x > .02)); c = mix(c, rgb('ff6a3a'), on); return glowing(c, on, .85)
def wolf():
    wolf_frame()
    def trunk(p): z = p[:, 2]; a = smooth(.20, .02, z); b = smooth(.02, -.14, z); h = smooth(-.24, -.36, z) * smooth(.50, .60, p[:, 1]); return {'hips': 1 - a, 'spine': a * (1 - b), 'chest': a * b * (1 - h), 'head': a * b * h}
    def fore(p): t = smooth(.34, .26, p[:, 1]); u = smooth(.13, .08, p[:, 1]); s = smooth(.52, .44, p[:, 1]); return {'chest': 1 - s, 'arm_L': s * (1 - t), 'fore_L': s * t * (1 - u), 'hand_L': s * t * u}
    def hind(p): t = smooth(.35, .27, p[:, 1]); u = smooth(.20, .14, p[:, 1]); s = smooth(.52, .44, p[:, 1]); return {'hips': 1 - s, 'leg_L': s * (1 - t), 'shin_L': s * t * (1 - u), 'foot_L': s * t * u}
    return [Part('body', wolf_body, (-.20, .18, -.45), (.20, .78, .66), 900, wolf_paint, trunk, 1.0, res=.005), Part('head', wolf_head, (-.16, .50, -.66), (.16, .84, -.24), 900, wolf_paint, rigid('head'), 1.3, res=.0035),
        Part('front', wolf_legs(True), (-.17, -.01, -.32), (-.015, .55, -.08), 330, wolf_paint, fore, 1.0, twin=True), Part('hind', wolf_legs(False), (-.19, -.01, .10), (-.005, .57, .42), 360, wolf_paint, hind, 1.0, twin=True)]

P.TIP_LOW, P.TIP_HIGH = (-.46, .46, -.09), (-.30, .66, .06)
_frame = P.frame
def frame(wide=0.0, hips=0.0):
    _frame(wide, hips); P.TIP_LOW, P.TIP_HIGH = (-.46 - wide, .46, -.09), (-.30 - wide, .66, .06)
P.frame = frame

def undead(make):
    """死人身上的颜色都灰一层、暗一层，远远就能和活人分开。发光的地方不动。"""
    def f():
        parts = make()
        for part in parts:
            def grim(p, n, b, paint=part.paint):
                a = paint(p, n, b); c = a[:, :3]; g = c @ vec(.3, .55, .15); k = mix(c, np.repeat(g[:, None], 3, 1), .16) * vec(.80, .80, .78)
                return k if a.shape[1] == 3 else np.concatenate([mix(c, k, smooth(.05, .2, a[:, 3])), a[:, 3:]], 1)
            part.paint = grim
        return parts
    return f

ALL = {f.__name__: (f, 768) for f in (lin, can)} | {f.__name__: (undead(f), 768) for f in (zombie_hero, walker, walker_b, worker, runner, spitter, screamer, bomber, riot, fat, brute, wolf)}
if __name__ == '__main__': P.main(ALL)
