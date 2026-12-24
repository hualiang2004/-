"""主角穿的 7 件防具，照着主角的身体捏，用同一副骨架。用法：python gear.py <输出目录> [名字…]，再由 tools/bake_people.gd 转成游戏用的。
身体防具顶替背心（背包带压在外面），头盔顶替头发，底下露出来的发梢跟着头盔一起做。换下哪几块写在 actor_model.gd 的 GEAR。"""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from people import *

TAU = 2 * math.pi
def cut(d, *holes):
    for h in holes: d = -join(-d, h, .006)
    return d

def shell(p, out, low=.668, high=.955, neck=.078, arm=.072):
    """贴着衬衫的一层，out 是鼓出来多少。领口和袖窿留洞。"""
    q = mirror(p); core = shirt_core(p); d = np.maximum(core - out, -(core + .014))
    d = np.maximum(d, np.maximum(p[:, 1] - high, low - p[:, 1]))
    return cut(d, np.hypot(p[:, 0], (p[:, 1] - .965) / 1.25) - neck, np.hypot(q[:, 0] + .172, (q[:, 1] - .885) / 1.5) - arm)

def around(p): return np.arctan2(p[:, 0], -p[:, 2])
def tone(p, c, amount=.3, f=26): return np.tile(rgb(c), (len(p), 1)) * (1 - amount / 2 + amount * fbm(p, f))[:, None]
def matte(c, r): return np.concatenate([c, np.broadcast_to(np.asarray(r, F).reshape(-1, 1), (len(c), 1))], 1)
def rusty(p, c, bend, amount=.5):
    """漆皮磨掉露出铁，再锈。返回颜色和粗糙度。"""
    worn = smooth(.60, .72, fbm(p, 34) + np.clip(bend, 0, .4) * .8) * .8; c = mix(c, tone(p, '777a7e'), worn); rust = smooth(.58, .76, fbm(p + 9, 26)) * amount * .8
    r = .55 - .15 * worn; return matte(mix(c, tone(p, '7a4326'), rust), r + (.85 - r) * rust)
def bolts(p, pts, r=.006): return np.min([ball(p, at, r) for at in pts], 0)
def cap_skin(k=.6): return lambda p: {'arm_L': np.full(len(p), k, F), 'chest': np.full(len(p), 1 - k, F)}
def arm_t(q): return (q - SHO.astype(F)) @ DOWN.astype(F)


# ---- 厚布衣：碎布一圈圈缝起来，里面塞了棉花 ----

ROW = .043
def puff(u): return np.abs(np.sin(np.pi * u / ROW)) ** .6
def coat_shape(p):
    q = mirror(p); t = arm_t(q); y = p[:, 1]
    body = join(shirt_core(p) - .008, limb(p, (0, .67, .002), (0, .555, .002), .113, .136, (1.12, .93)), .03) - .008 * puff(y)
    body = np.maximum(body, .572 - y)
    arm = np.maximum(limb(q, SHO, SHO + DOWN * .36, .056, .045) - .007 * puff(t), t - .322)
    d = cut(join(body, arm, .02), np.hypot(p[:, 0], y - .985) - .070)
    d = join(d, ring(p, (0, .640, .002), .126, .0085, sq=.86), .003) # 腰上勒一根绳
    for x, y2 in ((-.020, .640), (.004, .640)): d = np.minimum(d, limb(p, (x, y2, -.122), (x * 2.4 - .01, y2 - .062, -.137), .0055, .0065))
    return d
def coat_paint(p, n, bend):
    q = mirror(p); t = arm_t(q); y = p[:, 1]; arm = smooth(.045, .055, t) * (q[:, 0] < -.15); u = np.where(arm > .5, t, y); row = np.floor(u / ROW)
    a = np.where(arm > .5, np.arctan2(q[:, 2], (q - SHO.astype(F)) @ PALM.astype(F)) * .5 + 3 * np.sign(p[:, 0]), around(p)); k = a * 1.35 + row * .37; patch = np.floor(k)
    pick = ((np.sin(row * 12.9 + patch * 78.2 + np.sign(p[:, 0]) * (arm > .5)) * 437.5) % 1 * 5.999).astype(int)
    c = np.stack([rgb(h) for h in ('46566a', '4e5f72', '46566a', '5b6470', '6f6452', '6b4a40')])[pick] * (.80 + .4 * fbm(p, (40, 70, 40)))[:, None]
    seam = np.minimum((u / ROW) % 1 * ROW, (1 - (u / ROW) % 1) * ROW); c = mix(c, c * .5, smooth(.004, .001, seam))
    edge = np.minimum(k - patch, 1 - k + patch); st = smooth(.05, .03, np.abs(edge - .06)) * (np.sin(u * 900) > 0); c = mix(c, rgb('b9ad8f'), st * .6); c = mix(c, c * .55, smooth(.025, .008, edge))
    rope = smooth(.0125, .0095, np.abs(y - .640)) * (1 - arm); tail = (np.abs(p[:, 0]) < .055) & (p[:, 2] < -.130) & (y < .632); c = mix(c, tone(p, 'c9ab72') * (.75 + .5 * (np.sin((p[:, 0] + y * 2) * 520) > 0))[:, None], np.maximum(rope, tail))
    return mix(c, c * vec(.6, .54, .5), .5 * smooth(.66, .58, y) * fbm(p, 14))
def coat_skin(p):
    w = body_skin(p); k = .45 * smooth(.63, .57, p[:, 1]); g = leg_skin(p); out = {b: v * (1 - k) for b, v in w.items()}
    for b, v in g.items(): out[b] = out.get(b, 0) + v * k
    return out
def coat(): return [Part('coat', coat_shape, (-.42, .55, -.18), (.42, .99, .18), 1100, coat_paint, coat_skin, .9)]


# ---- 轮胎皮甲：皮背心外面钉着一圈圈胎面，两肩各半只轮胎 ----

def tread(a, u):
    """胎面花纹，1 是凸起的胶块。a 沿着轮胎，u 横着。"""
    v = np.abs(((a + np.abs(u) * .55) % .034) - .017); return smooth(.0105, .0085, v) * smooth(.003, .0055, np.abs(u))
BANDS = ((.712, .023), (.768, .023), (.824, .023))
def tire_shape(p):
    d = shell(p, .008, low=.652); s = shell(p, .013, low=.652); a = around(p) * .115
    for y, h in BANDS:
        u = p[:, 1] - y - .006 * np.cos(a * 27); b = np.maximum(s - .005 * tread(a, u), np.abs(u) - h); d = np.minimum(d, b)
    return d
def tire_paint(p, n, bend):
    c = tone(p, '7a4c2c', .4); a = around(p) * .115; r = np.full(len(p), .7, F); s = shirt_core(p)
    for y, h in BANDS:
        u = p[:, 1] - y - .006 * np.cos(a * 27); on = smooth(h + .001, h - .001, np.abs(u)) * smooth(.0095, .0115, s); k = tone(p, '35343a', .4); k = mix(k * .55, k * 1.25, tread(a, u)); k = mix(k, tone(p, '6d5f4c'), .35 * smooth(.5, .7, fbm(p, 20)))
        c = mix(c, k, on)
        for x in (-1.15, 1.15): c = mix(c, rgb('9d978a'), smooth(.0065, .0050, np.hypot(a - x * .115, u)) * on)
    lace = (np.abs(p[:, 0]) < .017) & (p[:, 1] > .85) & (p[:, 2] < 0); c = np.where((lace & (np.abs(((p[:, 1] + np.abs(p[:, 0]) * .8) % .017) - .008) < .0028))[:, None], rgb('d8c49a'), c); return matte(c, r)
def half_tire(p):
    """套在肩头的一截轮胎，胎面朝外，绕着胳膊。"""
    at = SHO + np.array([-.010, .012, 0]); ax = np.array([-math.cos(.75), -math.sin(.75), 0]); v = p - at.astype(F); u = v @ ax.astype(F); w = v - u[:, None] * ax.astype(F)
    h = np.linalg.norm(w, axis=1); up = np.array([-ax[1], ax[0], 0]) * -1; up = up * np.sign(up[1]); a = np.arctan2(w[:, 2], w @ up.astype(F))
    return u - .004, h, a
def cap_shape(p):
    u, h, a = half_tire(p); r = .078 - .16 * np.maximum(np.abs(u) - .024, 0); d = np.maximum(np.abs(h - r + .010) - .010, np.abs(u) - .040) - .003; d = d - .005 * tread(a * .078, u) * (h > r - .004) * smooth(.034, .030, np.abs(u))
    return np.maximum(d, (np.abs(a) - 1.75) * .078)
def cap_paint(p, n, bend):
    u, h, a = half_tire(p); k = tone(p, '35343a', .4); c = mix(k * .6, k * 1.25, tread(a * .078, u)); c = mix(c, k * .9, smooth(.030, .034, np.abs(u))); c = mix(c, tone(p, '6d5f4c'), .35 * smooth(.5, .7, fbm(p, 20)))
    return matte(mix(c, rgb('d9d4c4'), smooth(.0022, .001, np.abs(np.abs(u) - .036)) * .55), .7)
def tire(): return [Part('vest', tire_shape, (-.18, .63, -.16), (.18, .97, .15), 760, tire_paint, body_skin, 1.0, res=.003), Part('cap', cap_shape, (-.25, .82, -.11), (-.07, 1.01, .11), 210, cap_paint, cap_skin(), 1.0, twin=True, res=.003)]


# ---- 铁皮胸甲：路牌敲弯做的前胸，后背一块车门皮 ----

def tin_plate(p):
    q = mirror(p); y = p[:, 1]; s = shell(p, .015, low=.690, high=.915, neck=.088, arm=.082); f = smooth(-.02, -.05, p[:, 2])
    d = s - .016 * smooth(.075, .0, np.abs(p[:, 0])) * f * smooth(.68, .80, y); return np.maximum(d, .030 - np.abs(p[:, 2]))
TIN_BOLTS = [(x * m, y, z) for m in (-1, 1) for x, y, z in ((-.088, .720, -.082), (-.062, .885, -.098), (-.097, .800, -.090))]
def tin_shape(p):
    d = np.minimum(shell(p, .007), tin_plate(p)); d = np.minimum(d, bolts(p, TIN_BOLTS, .008)); q = mirror(p)
    for y in (.725, .790): d = np.minimum(d, np.maximum(np.maximum(shell(p, .0135), np.abs(y - p[:, 1]) - .010), np.abs(p[:, 2]) - .06))
    for x, z, a in ((-.060, -.122, .15), (.060, -.122, -.15), (-.137, -.010, 1.45), (.137, -.010, -1.45)): # 腰下挂的几块小铁片
        c, n = math.cos(a), math.sin(a); d = np.minimum(d, box(p, (x, .592, z), (.046, .050, .0045), .004, [[c, 0, n], [0, 1, 0], [-n, 0, c]]))
    return d
def tin_paint(p, n, bend):
    y = p[:, 1]; on = smooth(.002, -.0005, tin_plate(p) - .001); strap = tone(p, '5d3b24', .4); c = tone(p, '3f6f9c', .25); x = p[:, 0]
    # 路牌：白边，中间一个往上的箭头
    f = p[:, 2] < 0; arrow = np.minimum(np.maximum(np.abs(x) - .013, np.abs(y - .765) - .045), np.maximum(np.abs(x) + (y - .855) * .9, .800 - y)); c = mix(c, tone(p, 'e8e2d2', .15), smooth(.0015, -.0015, arrow) * f)
    edge = np.minimum(np.abs(y - .699), np.abs(y - .906)); c = mix(c, tone(p, 'e8e2d2', .15), smooth(.0045, .003, edge) * f); c = np.where(f[:, None], c, tone(p, 'a9503a', .25))
    m = rusty(p, c, bend, .8); k = matte(strap, .75); out = mix(k, m, on); low = y < .655; g = rusty(p + 3, tone(p, '8b8d90'), bend, .9); out = np.where(low[:, None], g, out)
    b = smooth(.0095, .0080, bolts(p, TIN_BOLTS, 0.0)); return mix(out, matte(tone(p, 'b9b4a8'), .4), b)
def tin_skin(p):
    w = body_skin(p); low = p[:, 1] < .655; h = leg_skin(p); return {b: np.where(low, .75 * (b == 'hips') + .25 * h.get(b, np.zeros(len(p), F)), w.get(b, np.zeros(len(p), F))) for b in {*w, *h}}
def lame_shape(p):
    at = SHO + np.array([-.002, -.004, 0]); v = p - at.astype(F); d = np.full(len(p), 9, F)
    for k, (r, o) in enumerate(((.072, .0), (.076, .034))):
        a = ball(p, at + DOWN * o, (r, r, r + .004)); a = np.maximum(np.abs(a) - .005, -((v - (DOWN * o).astype(F)) @ vec(-.45, .89, 0)) - (.012 - k * .004)); d = np.minimum(d, a)
    return np.minimum(d, bolts(p, [at + [-.050, .050, z] for z in (-.034, .034)], .008))
def lame_paint(p, n, bend):
    c = tone(p, '8f9296', .3); return rusty(p + 5, c, bend, .8)
def tin(): return [Part('plate', tin_shape, (-.19, .53, -.17), (.19, .97, .15), 860, tin_paint, tin_skin, 1.0, res=.003), Part('lame', lame_shape, (-.27, .78, -.10), (-.06, 1.00, .10), 170, lame_paint, cap_skin(.62), 1.0, twin=True, res=.003)]


# ---- 防暴重甲 ----

NAVY, PAD, WEB = '39465c', '4a586f', '23262d'
def suit_shape(p):
    q = mirror(p); y = p[:, 1]; d = shell(p, .010, low=.650, high=.965, neck=.070, arm=.066); f = p[:, 2]
    s = shell(p, .017, low=.655, neck=.074, arm=.070); pec = np.maximum(np.maximum(s - .008, np.maximum(.800 - y, y - .925)), f + .03); pec = np.maximum(pec, .004 - np.abs(p[:, 0]))
    d = join(d, np.maximum(np.minimum(limb(q, SHO, ELB, .060, .049), limb(q, ELB, WRI, .049, .037)), arm_t(q) - .318), .02); d = np.minimum(d, pec)
    for k in range(3): d = np.minimum(d, np.maximum(np.maximum(s - .004 + .002 * k, np.abs(y - (.773 - .043 * k)) - .0185), f + .045))
    d = np.minimum(d, np.maximum(np.maximum(s - .004, np.abs(y - .80) - .11), .05 - f)) # 后背一块
    d = join(d, ring(p, (0, .950, .006), .086, .013, tilt=.28, tall=2.0), .008) # 护颈
    return d
def suit_paint(p, n, bend):
    y = p[:, 1]; s = shirt_core(p); hard = smooth(.0115, .0135, s); c = mix(tone(p, WEB, .4), tone(p, NAVY, .25), hard); neck = smooth(.925, .935, y); c = mix(c, tone(p, PAD, .25), neck)
    band = smooth(.0085, .007, np.abs(y - .815)) * (p[:, 2] < 0) * hard; c = mix(c, tone(p, 'd8dcd2', .15), band); c = mix(c, tone(p, 'e0b23c', .15), smooth(.0085, .007, np.abs(y - .730)) * hard * (np.abs(p[:, 0]) < .055) * (p[:, 2] < 0))
    scar = smooth(.0014, .0004, np.abs((p[:, 0] * .8 + y * .6) % .061 - .03)) * smooth(.6, .7, fbm(p, 24)) * hard; c = mix(c, rgb('9aa3ad'), scar * .8); c = mix(c, tone(p, '6d5f4c'), .28 * smooth(.52, .72, fbm(p, 16)))
    return matte(c, mix(.8, .42, hard))
def pauldron(p):
    at = SHO + np.array([-.006, -.002, 0]); v = p - at.astype(F); a = ball(p, at, (.082, .074, .084)); d = np.maximum(np.abs(a) - .007, -(v @ vec(-.55, .83, 0)) - .020); t = arm_t(p)
    s = np.maximum(np.maximum(limb(p, SHO, ELB, .068, .062), np.abs(t - .098) - .036), -(v @ vec(-.78, .62, 0)) - .012); s = np.maximum(s, -limb(p, SHO, ELB, .052, .046))
    return np.minimum(d, s)
def guard_paint(p, n, bend):
    c = tone(p, NAVY, .25); t = arm_t(p); c = mix(c, tone(p, 'd8dcd2', .15), smooth(.0065, .005, np.abs(t - .100)) * (p[:, 1] > .7)); c = mix(c, tone(p, '6d5f4c'), .28 * smooth(.52, .72, fbm(p, 16))); c = mix(c, rgb('8d96a1'), smooth(.12, .3, bend) * .6)
    return matte(c, .42)
def bracer(p):
    t = arm_t(p); d = np.maximum(limb(p, ELB, WRI, .051, .043), np.maximum(.196 - t, t - .322)); d = np.minimum(d, ball(p, ELB + FWD * -.010 + PALM * -.012, (.052, .050, .052))); return np.maximum(d, -limb(p, ELB, WRI, .030, .024))
def leg_guard(p):
    d = np.maximum(limb(p, HIP, KNE, .093, .073), np.maximum(.362 - p[:, 1], p[:, 1] - .530)); d = np.maximum(d, p[:, 2] - .012 + .4 * (p[:, 0] - HIP[0])) # 大腿前面
    d = np.minimum(d, join(ball(p, KNE + [0, .004, -.036], (.054, .056, .044)), box(p, KNE + [0, .004, -.076], (.026, .034, .010), .008), .008))
    s = np.maximum(limb(p, KNE, ANK + [0, .05, 0], .072, .066), np.maximum(.150 - p[:, 1], p[:, 1] - .256)); s = np.maximum(s, p[:, 2] - .006); s = s - .008 * smooth(.022, .010, np.abs(p[:, 0] - KNE[0])) * (p[:, 2] < 0)
    return np.minimum(d, s)
def leg_paint(p, n, bend):
    c = tone(p, NAVY, .25); c = mix(c, tone(p, WEB, .3), smooth(.024, .021, np.abs(p[:, 0] - KNE[0])) * smooth(.033, .030, np.abs(p[:, 1] - KNE[1] - .004)) * (p[:, 2] < -.076)); c = mix(c, tone(p, 'd8dcd2', .15), smooth(.0065, .005, np.abs(p[:, 1] - .505)))
    return matte(mix(c, tone(p, '7a6a52'), .4 * smooth(.34, .15, p[:, 1] + .1 * fbm(p, 14))), .45)
def riot_suit(): return [Part('suit', suit_shape, (-.41, .58, -.17), (.41, 1.02, .16), 950, suit_paint, body_skin, 1.0, res=.003), Part('pauldron', pauldron, (-.30, .72, -.11), (-.06, 1.01, .11), 170, guard_paint, lambda p: {k + '_L' if k != 'chest' else k: v for k, v in (('arm', smooth(-.03, .07, arm_t(p)) * .45 + .55), ('chest', .45 - smooth(-.03, .07, arm_t(p)) * .45))}, .95, twin=True, res=.003),
    Part('bracer', bracer, (-.40, .58, -.08), (-.18, .84, .08), 120, guard_paint, arm_skin, .85, twin=True, res=.003), Part('leg', leg_guard, (-.19, .13, -.13), (.0, .56, .06), 230, leg_paint, leg_skin, .85, twin=True)]


# ---- 头上的 ----

def hair_under(rim, keep):
    """帽子底下露出来的头发。"""
    part = hair_part([l for i, l in enumerate(hero_locks()) if i in keep], '38261f', hair_mass, 420); whole = part.shape
    part.shape = lambda p: np.maximum(whole(p), rim(p)); return part

def pot_tilt(p):
    q = p - vec(0, 1.225, .012); a = .10; return np.stack([q[:, 0], q[:, 1] * math.cos(a) - q[:, 2] * math.sin(a), q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)], 1)
def pot_shape(p):
    q = pot_tilt(p); h = np.hypot(q[:, 0], q[:, 2]); y = q[:, 1]; r = .206 - .050 * smooth(.02, .165, y) # 倒扣的炒锅，锅底朝天
    dome = np.hypot(np.maximum(h - r + .055, 0), np.maximum(y - .085, 0)) - .055; dome = np.maximum(dome, -y); d = np.maximum(dome, y - .152)
    d = join(d, np.hypot(h - .205, y - .004) - .0085, .004) # 卷起的锅沿
    a, b = np.array([.115, .050, .150]), np.array([.190, .080, .255]); d = np.minimum(d, path(q, [a, (a + b) / 2, b], [.017, .013, .018], .5, (.15, -1, .2))[0]); return np.minimum(d, bolts(q, [(.128, .066, .150), (.106, .068, .166)], .008))
def pot_paint(p, n, bend):
    q = pot_tilt(p); h = np.hypot(q[:, 0], q[:, 2]); y = q[:, 1]; c = tone(p, '3a3b40', .35); c = mix(c, tone(p, '54555a'), smooth(.5, .7, fbm(p, (12, 30, 12)))); grip = (q[:, 2] > .165) & (h > .200) & (y > .035); hold = smooth(.225, .235, h) * (y > .03)
    dent = smooth(.024, .016, np.hypot(q[:, 0] + .09, q[:, 2] + .08)) * (y > .13); c = mix(c, c * .6, dent); m = rusty(p, c, bend, .7); m = mix(m, matte(tone(p, '6e4526', .4), .75), hold); return mix(m, matte(tone(p, 'a89c86'), .5), smooth(.012, .008, np.abs(y - .004)) * smooth(.198, .204, h) * .5)
def strap_shape(p):
    q = mirror(p); return path(q, [(-.186, 1.225, -.020), (-.172, 1.130, -.040), (-.110, 1.030, -.052), (-.040, .994, -.062), (0, .990, -.064)], [.012] * 5, .30, (0, 1.12, 0))[0]
def strap_paint(p, n, bend): return tone(p, '6a4326', .4)
def pot():
    rim = lambda p: pot_tilt(p)[:, 1] - .03
    return [Part('pot', pot_shape, (-.24, 1.16, -.24), (.27, 1.42, .32), 420, pot_paint, rigid('head'), 1.0), Part('strap', strap_shape, (-.23, .96, -.22), (.23, 1.27, .24), 200, strap_paint, rigid('head'), .9, res=.0035), hair_under(rim, range(7, 19))]

def mask_shell(p): return ball(p, (0, 1.145, .020), (.196, .235, .232)) - .012 * smooth(.10, .0, np.abs(p[:, 0]))
def mask_shape(p):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; s = mask_shell(p); side = z + .035 + .25 * np.maximum(1.10 - y, 0); d = np.maximum(np.abs(s) - .006, np.maximum(side, np.maximum(y - 1.275, 1.000 - y + .35 * np.maximum(x - .06, 0))))
    w = np.maximum(x - .072, np.abs(y - 1.143) - .036); d = np.minimum(d, np.maximum(np.maximum(np.abs(s - .006) - .010, w - .012), side)); d = np.maximum(d, -np.maximum(np.abs(s - .016) - .010, w)) # 镜框
    b = ring(p, (0, 1.232, .012), .190, .0085, tilt=-.12, tall=1.9); d = np.minimum(d, b)
    return np.minimum(d, np.min([rod(p, (m * .186, 1.215, -.018), (m * .216, 1.215, -.018), .026, .006) for m in (-1, 1)], 0))
def mask_paint(p, n, bend):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; s = mask_shell(p); c = tone(p, '4f6a4a', .3); w = np.maximum(x - .072, np.abs(y - 1.143) - .036); front = smooth(.02, .01, np.abs(s)) * (z < -.03)
    # 下半截画了一排牙
    k = x % .030; tooth = np.maximum(np.abs(k - .015) * 1.6 + np.abs(y - 1.055) - .024, 0); teeth = smooth(.002, .0, tooth) * (x < .105) * front; c = mix(c, tone(p, '7f2f26', .25), smooth(.034, .031, np.abs(y - 1.055)) * smooth(.112, .108, x) * front); c = mix(c, tone(p, 'e8e0c8', .15), teeth); c = mix(c, c * .4, smooth(.0016, .0006, np.abs(y - 1.055)) * (x < .108) * front)
    m = rusty(p, c, bend, .5); frame = smooth(.0125, .0115, w) * front; m = mix(m, matte(tone(p, '2c2d31'), .5), frame); g = tone(p, '16241f', .2); g = mix(g, np.tile(rgb('3f7a5c'), (len(p), 1)), smooth(.010, .002, np.abs((p[:, 0] * .7 + y) % .075 - .03)) * .7); m = mix(m, matte(g, .12), smooth(.001, -.001, w) * front)
    band = (np.abs(s) > .022) | (z > -.03); return np.where(band[:, None], matte(tone(p, '3a3029', .4), .8), m)
def mask(): return [Part('mask', mask_shape, (-.24, .97, -.26), (.24, 1.31, .23), 560, mask_paint, rigid('head'), 1.0, res=.0035)]

def helm_core(p): return join(ball(p, (0, 1.198, .018), (.194, .196, .204)), ball(p, (0, 1.110, .050), (.172, .110, .150)), .05)
def helm_face(p): return np.maximum(np.maximum(np.abs(p[:, 0]) - .122 + .15 * np.maximum(1.08 - p[:, 1], 0), p[:, 1] - 1.208), p[:, 2] + .035)
def helm_shape(p):
    d = helm_core(p); d = np.maximum(d, 1.030 - p[:, 1]); d = -join(-d, np.maximum(helm_face(p), -(head_shape(p) + .008)), .008); q = mirror(p)
    d = np.minimum(d, np.maximum(np.maximum(np.abs(helm_core(p) - .003) - .006, np.abs(p[:, 0]) - .016), 1.24 - p[:, 1])) # 顶上一道棱
    return np.minimum(d, rod(q, (-.180, 1.195, -.030), (-.214, 1.195, -.030), .028, .007))
def helm_paint(p, n, bend):
    y = p[:, 1]; h = helm_core(p); c = tone(p, NAVY, .25); liner = smooth(-.004, -.012, h); c = mix(c, tone(p, 'd8dcd2', .15), smooth(.010, .008, np.abs(y - 1.252)) * (1 - liner)); c = mix(c, tone(p, 'e0b23c', .15), smooth(.0032, .002, np.abs(y - 1.266)) * (1 - liner))
    c = mix(c, rgb('97a0ab'), smooth(.0014, .0004, np.abs((p[:, 0] + y * .7 + p[:, 2] * .4) % .07 - .03)) * smooth(.58, .7, fbm(p, 20)) * .8); c = mix(c, tone(p, WEB, .3), liner); return matte(c, mix(.38, .85, liner))
def visor_shape(p):
    """掀上去的面罩。"""
    a = 1.02; q = p - vec(0, 1.195, -.030); r = np.stack([q[:, 0], q[:, 1] * math.cos(a) + q[:, 2] * math.sin(a), -q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)], 1); s = ball(r, (0, 0, .045), (.212, .235, .238)); d = np.maximum(np.abs(s) - .0045, np.maximum(r[:, 2] - .002, np.maximum(r[:, 1] - .030, -.135 - r[:, 1])))
    return d
def visor_paint(p, n, bend):
    a = 1.02; q = p - vec(0, 1.195, -.030); y = q[:, 1] * math.cos(a) + q[:, 2] * math.sin(a); c = tone(p, '7fa3b5', .12); c = mix(c, np.tile(rgb('d5ecf2'), (len(p), 1)), smooth(.020, .006, np.abs((p[:, 0] * .8 + y) % .16 - .06)) * .55); rim = np.maximum(smooth(.018, .021, y), smooth(-.124, -.127, y)); return matte(mix(c, tone(p, '23262d'), rim), mix(.14, .6, rim))
def helm(): return [Part('helm', helm_shape, (-.24, 1.00, -.23), (.24, 1.43, .25), 640, helm_paint, rigid('head'), 1.0, res=.0035), Part('visor', visor_shape, (-.24, 1.10, -.33), (.24, 1.50, .06), 200, visor_paint, rigid('head'), .9, res=.003)]

# 名字: (怎么捏, 换下主角的哪几块)
GEAR = {'cloth_coat': (coat, 'shirt fore vest pad belt'), 'tire_vest': (tire, 'vest pad'), 'tin_plate': (tin, 'vest pad'), 'riot_suit': (riot_suit, 'shirt fore vest pad scarf'),
    'pot_helmet': (pot, 'hair'), 'weld_mask': (mask, ''), 'riot_helmet': (helm, 'hair')}
if __name__ == '__main__':
    for name, (make, off) in GEAR.items():
        if ONLY and name not in ONLY: continue
        frame(); loose_bones(); build(make(), 512, OUT + 'gear_' + name, BONES, [q for q in hero() if q.name not in off.split()])
