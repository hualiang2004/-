"""六个区域首领。身子都从 crowd.py 的丧尸和狼来，这里加上各自的特征和三档破损。
用法：python bosses.py <输出目录> [名字…]，再交给 tools/bake_people.gd。
名字后面带 _0、_1、_2 的块按破损换着显示，哪一档藏哪几块写在 actor_model.gd 的 LOOKS。"""
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
import crowd as C
from crowd import *

def tone(p, c, amount=.3, f=26): return np.tile(rgb(c), (len(p), 1)) * (1 - amount / 2 + amount * fbm(p, f))[:, None]
def trim(parts, **tris):
    """给新加的东西腾出面数。"""
    for q in parts: q.tris = tris.get(q.name, q.tris)
    return parts


# ---- 晶体 ----

def shard(p, a, b, r):
    """六棱的尖晶，a 是根，b 是尖。"""
    a, b = vec(*a), vec(*b); d = b - a; L = float(np.linalg.norm(d)); d = d / L; u = np.cross(d, vec(.3, .2, 1)); u /= np.linalg.norm(u); v = np.cross(d, u)
    q = p - a; t = q @ d; x, y = q @ u, q @ v; side = np.max([np.abs(x), np.abs(x * .5 + y * .866), np.abs(x * .5 - y * .866)], 0)
    slim = r * np.clip((L - t) / (L * .42), 0, 1) * (.86 + .14 * np.clip(t / L, 0, 1)); return np.maximum((side - slim) * .88, -t - .03)
def stub(p, a, b, r):
    """断掉的晶，只剩一截参差的茬。"""
    a, b = np.array(a, float), np.array(b, float); return np.maximum(shard(p, a, b, r), (p - vec(*(a + (b - a) * .30))) @ vec(*((b - a) / np.linalg.norm(b - a))) + .02 * (noise(p, 55) - .5))
def crystal_paint(cold, hot):
    def f(p, n, bend):
        c = tone(p, cold, .5, 30); face = noise(np.round(n * 3) + 5, 1.7); c = mix(c, rgb(hot), .25 + .6 * face); c = mix(c, vec(1, 1, 1), smooth(.10, .35, bend) * .7); return glowing(c, .72 + .28 * face, .3)
    return f
def grown(name, spikes, skin, make, paint, tris, **more):
    """一丛晶体合成一块，每根整根跟着根部的骨头走，不会被扯歪。"""
    pts = np.array([[*a, *b] for a, b, _ in spikes], F); lo = np.minimum(pts[:, :3], pts[:, 3:]).min(0) - .05; hi = np.maximum(pts[:, :3], pts[:, 3:]).max(0) + .05
    def hold(p): near = np.argmin([np.linalg.norm(np.cross(p - a, (b - a) / np.linalg.norm(b - a)), axis=1) for a, b in ((x[:3], x[3:]) for x in pts)], 0); return skin(pts[near, :3])
    return Part(name, lambda p: np.min([make(p, *s) for s in spikes], 0), lo, hi, tris, paint, hold, .8, res=.004, loose=True, **more)


# ---- 狼王：鬃毛炸开，肩背上长出一排白晶 ----

def alpha():
    parts = trim(wolf(), body=880, head=820); body, head_ = parts[0], parts[1]; core = body.shape; coat = body.paint; trunk = body.skin
    def ruff(p): # 脖子到肩一圈往后炸的长毛
        d = join(ball(p, (0, .600, -.215), (.158, .175, .120)), ball(p, (0, .590, -.080), (.128, .150, .150)), .07); q = p + .03 * (noise(p, 13) - .5)[:, None]
        return d - .040 * np.maximum(noise(q + 2, (30, 30, 8)) - .25, 0) * smooth(-.36, -.20, p[:, 2])
    body.shape = lambda p: join(core(p), ruff(p), .035); body.high = np.array((.24, .84, .66), F); body.low = np.array((-.24, .18, -.45), F)
    def paint(p, n, bend):
        a = coat(p, n, bend); c = a[:, :3]; mane = smooth(.10, -.10, p[:, 2]) * smooth(.46, .62, p[:, 1]); hair = noise(p + .02 * (noise(p, 25) - .5)[:, None], (80, 60, 14)); c = mix(c, rgb('c9c6c0') * (.55 + .75 * hair)[:, None], mane * .85)
        frost = smooth(.11, .03, np.min([np.linalg.norm(p - vec(*s[0]), axis=1) for s in A + B], 0)); return np.concatenate([mix(c, rgb('9fc6d6'), frost * .7), a[:, 3:]], 1)
    grey = head_.paint
    def face(p, n, bend): a = grey(p, n, bend); c = a[:, :3]; top_ = smooth(.70, .76, p[:, 1]) * smooth(-.46, -.38, p[:, 2]); return np.concatenate([mix(c, rgb('b9b5ae') * (.6 + .6 * noise(p, 60))[:, None], top_ * .7), a[:, 3:]], 1)
    A = [((0, .72, -.13), (.03, 1.00, .02), .046), ((-.09, .66, -.20), (-.21, .86, -.10), .033), ((.075, .64, .02), (.17, .80, .13), .028), ((0, .60, .20), (-.02, .78, .33), .032), ((.05, .75, -.24), (.11, .92, -.20), .024)]
    B = [((-.05, .70, -.04), (-.10, .92, .09), .036), ((.095, .67, -.16), (.23, .82, -.05), .034), ((.015, .62, .10), (.05, .84, .24), .036), ((-.07, .60, .10), (-.15, .74, .21), .025), ((-.045, .76, -.25), (-.10, .90, -.24), .021)]
    body.paint, head_.paint = paint, face; ice = crystal_paint('5f9fc0', 'e4fbff')
    return parts + [grown('spikes_a', A, trunk, shard, ice, 230), grown('spikes_b', B, trunk, shard, ice, 230), grown('stubs_a', A, trunk, stub, ice, 130), grown('stubs_b', B, trunk, stub, ice, 130)]


# ---- 防暴队长：一面裂了的防爆盾 ----

SHIELD = (0, .70, -.42) # 盾是单独一根骨头，跟着左手走，游戏里再摆正
def plate(p):
    q = p - vec(*SHIELD); d2 = np.hypot(np.maximum(np.abs(q[:, 0]) - .195, 0), np.maximum(np.abs(q[:, 1]) - .350, 0)) - .060; bow = q[:, 2] - 1.1 * q[:, 0] ** 2
    d = np.maximum(d2, np.abs(bow) - .009); return np.minimum(d, np.maximum(np.maximum(d2, -.020 - d2), np.abs(bow) - .017))
def grip(p): x, y, z = SHIELD; return np.minimum(path(p, [(x, y - .02, z + .010), (x, y - .04, z + .055), (x, y - .20, z + .055), (x, y - .22, z + .010)], [.013] * 4)[0], box(p, (x, y - .12, z + .012), (.060, .125, .010), .006))
def torn_edge(p, k): # 碎掉的上沿，k 是第几档
    q = p - vec(*SHIELD); j = .11 * (np.abs((q[:, 0] * 9 + .3) % 2 - 1) - .5) + .05 * (noise(np.stack([q[:, 0] * 26, q[:, 0] * 0, q[:, 0] * 0], 1), 1.0) - .5)
    return q[:, 1] - (.16 + j - 1.3 * np.clip(q[:, 0], 0, 1)) if k == 1 else q[:, 1] - (.0 + j + .5 * q[:, 0])
def plate_paint(k):
    def f(p, n, bend):
        q = p - vec(*SHIELD); x, y = q[:, 0], q[:, 1]; c = tone(p, '2b313c', .3, 22); rough = np.full(len(p), .45, F); w = (np.abs(x) < .195) & (y > .02) & (y < .33)
        g = mix(np.tile(rgb('54717f'), (len(p), 1)), np.tile(rgb('b9d3da'), (len(p), 1)), smooth(.04, .0, np.abs((x * .9 + y) % .22 - .09)) * .8 + .15); c = np.where(w[:, None], g, c); rough = np.where(w, .2, rough)
        band = np.abs(y + .10) < .055; c = np.where(band[:, None], tone(p, 'd8d2bf', .25), c); c = np.where((np.abs(np.abs(y + .10) - .066) < .008)[:, None], rgb('b8362c'), c)
        for cx, cy, big in (((.07, .15, .20), (-.10, -.18, .13)), ((.02, .02, .30), (-.09, -.2, .2)), ((-.05, -.10, .32), (.09, -.25, .2)))[k]:
            a = np.arctan2(y - cy, x - cx); r = np.hypot(y - cy, x - cx); ray = np.abs(np.sin(a * 4.5 + 1.2 * noise(p, 26))) * r; ring = np.abs((r + .02 * noise(p, 30)) % .055 - .027)
            line = np.maximum(smooth(.006, .002, ray), smooth(.0035, .001, ring) * .7) * smooth(big, big * .55, r); c = mix(c, rgb('eef3f0'), line)
        c = mix(c, tone(p, '6b665e'), smooth(.62, .74, fbm(p, 28) + np.clip(bend, 0, .3)) * .7); c = mix(c, BLOOD, .85 * smooth(.60, .68, fbm(p + 5, (10, 6, 10)))); return np.concatenate([c, rough[:, None]], 1)
    return f
def captain():
    parts = riot(); P.BONES['shield'] = ['', *SHIELD]; x, y, z = SHIELD; lo, hi = (x - .28, y - .44, z - .03), (x + .28, y + .44, z + .11)
    stripe = next(q for q in parts if q.name == 'helmet'); under = stripe.paint # 头盔上一道白杠和两颗星，是队长的
    def rank(p, n, bend): a = under(p, n, bend); on = (np.abs(p[:, 1] - 1.262) < .010) | ((np.hypot(np.abs(p[:, 0]) - .030, p[:, 1] - 1.300) < .013) & (p[:, 2] < 0)); return np.concatenate([np.where(on[:, None], rgb('d8b04a'), a[:, :3]), a[:, 3:]], 1)
    stripe.paint = rank
    next(q for q in parts if q.name == 'visor').loose = True
    out = [Part('grip', grip, (x - .08, y - .27, z - .01), (x + .08, y + .02, z + .10), 110, flat('1d1e22', .7), rigid('shield'), .6)]
    for k in range(3): out.append(Part(f'shield_{k}', (lambda p, k=k: plate(p) if k == 0 else np.maximum(plate(p), torn_edge(p, k))), lo, hi, (260, 260, 220)[k], plate_paint(k), rigid('shield'), 1.0, res=.0045, loose=True))
    return parts + out


# ---- 鼓喉：喉咙鼓成发亮的大囊，肩上头上挂着水草 ----

def croaker():
    P.frame(.030, .010); parts = [q for q in spitter() if q.name != 'goo']; P.BONES['sac'] = ['chest', 0, .930, -.050]; skin = '8a9a4c'
    veins = lambda p: smooth(.90, .97, 1 - np.abs(noise(p + 2, 22) * 2 - 1))
    def full(p): return join(join(ball(p, (0, .900, -.165), (.158, .140, .130)), ball(mirror(p), (-.088, .925, -.120), (.085, .080, .085)), .05), ball(p, (0, .985, -.095), (.090, .070, .080)), .05) + .006 * noise(p, 34) - .005 * veins(p)
    def burst(p): d = join(ball(p, (0, .845, -.125), (.115, .125, .075)), ball(p, (0, .955, -.085), (.085, .075, .070)), .05) + .012 * noise(p, 26); return -join(-d, ball(p, (.030, .865, -.210), (.052, .070, .055)), .012)
    def sac_paint(on_, k):
        def f(p, n, bend):
            c = np.tile(rgb(skin), (len(p), 1)) * (.7 + .5 * noise(p, 40))[:, None]; f_ = -n[:, 2] * .75 + .25 * (.5 - np.abs(p[:, 1] - .90) * 3); on = smooth(.15, .75, f_ + .35 * (noise(p, 28) - .5)) * on_; c = mix(c, rgb('b9ea4e'), on); c = mix(c, rgb('eaff9a'), on * smooth(.7, 1.0, f_)); v = veins(p); c = mix(c, rgb('5d5a2a'), v * .8)
            if k: h = smooth(.075, .055, np.linalg.norm((p - vec(.030, .865, -.195)) / vec(1, 1.3, 1), axis=1)); c = mix(c, rgb('5a1512'), h); on = on * (1 - h)
            return glowing(c, on * (1 - v * .9), .3)
        return f
    hold = lambda p: (lambda k: {'sac': k, 'chest': 1 - k})(smooth(-.045, -.085, p[:, 2]))
    strips = [((-.12, .965, -.05), (-.17, .86, -.115), (-.165, .70, -.13), (-.175, .57, -.12)), ((-.06, .955, .07), (-.075, .86, .135), (-.06, .68, .14), (-.075, .50, .13)), ((.05, .955, .07), (.045, .84, .135), (.07, .70, .14), (.055, .56, .135)), ((.125, .965, -.03), (.180, .87, -.10), (.170, .74, -.125), (.19, .62, -.11)), ((.15, .955, .03), (.185, .86, .06), (.19, .74, .06), (.20, .64, .05))]
    mop = [curtain(a, e, .034, .186, .012, 58, .010) for a, e in ((58, 1.02), (84, .92), (112, .96), (138, .88), (166, .93), (194, .87), (222, .95), (248, .90), (276, .96), (302, 1.04))]; cap = hair_part(mop, '4f6a2c', scalp(1.27, 1.06, 1.10, .014), 420); cap.name, cap.skin, cap.loose = 'cap', hang_skin, True
    def weed(L): return lambda p: np.min([path(p, s, [.024, .030, .024, .008], .22, (0, s[1][1], 0))[0] for s in L], 0) + .008 * (noise(p, (40, 14, 40)) - .4)
    green = lambda p, n, b: mix(tone(p, '4f6a2c', .7, (50, 9, 50)), rgb('2c3418'), smooth(.55, .7, fbm(p, 30))[:, None][:, 0])
    lo, hi = (-.27, .72, -.32), (.27, 1.08, .02)
    return parts + [Part('sac_0', full, lo, hi, 420, sac_paint(1, 0), hold, 1.0, loose=True), Part('sac_2', burst, lo, hi, 300, sac_paint(.55, 1), hold, .9, loose=True),
        Part('weed', weed(strips), (-.25, .46, -.18), (.25, 1.0, .19), 330, green, rigid('chest'), .7, loose=True), cap]


# ---- 火油尸：从头到脚淋着黑油，背上焊着半个油桶 ----

def oiler():
    parts = bomber(); boils = next(q for q in parts if q.name == 'boils'); boils.tris = 560
    def oily(paint):
        def f(p, n, bend):
            a = paint(p, n, bend); c = a[:, :3]; r = a[:, 3] if a.shape[1] == 4 else np.full(len(p), .8, F); run = noise(np.stack([p[:, 0] * 34, p[:, 1] * 4, p[:, 2] * 34], 1), 1.0); k = smooth(.40, .47, .55 * run + .45 * fbm(p + 3, 9) + .22 * smooth(.8, 1.3, p[:, 1]) + .12 * np.clip(n[:, 1], 0, 1)) * smooth(.10, .16, r)
            sheen = noise(p + 7, 16); oil = np.tile(rgb('15110f'), (len(p), 1)); oil = mix(oil, rgb('4a3a5a'), smooth(.62, .75, sheen) * .5); oil = mix(oil, rgb('5a4a22'), smooth(.38, .25, sheen) * .4); return np.concatenate([mix(c, oil, k), (r + (.18 - r) * k)[:, None]], 1)
        return f
    for q in parts:
        if q.name != 'boils': q.paint = oily(q.paint)
    def drum(p): # 半截油桶，鼓两道箍，盖子豁开
        a, b = (0, .640, .205), (0, 1.010, .235); d = rod(p, a, b, .118, .010)
        for y in (.735, .865): d = join(d, rod(p, (0, y - .008, .213 + (y - .64) * .08), (0, y + .008, .213 + (y - .64) * .08), .126, .006), .006)
        return np.minimum(-join(-d, ball(p, (.05, 1.03, .24), (.050, .045, .045)), .008), path(p, [(-.045, 1.01, .235), (-.10, 1.08, .19), (-.165, 1.03, .06), (-.150, .93, -.10), (-.08, .84, -.165)], [.017] * 5)[0])
    def drum_paint(p, n, bend):
        c = tone(p, '9b2f22', .4); y = p[:, 1]; c = np.where((np.abs(y - .80) < .032)[:, None], tone(p, 'd9c23a', .3), c); c = mix(c, tone(p, '6a3a20'), .9 * smooth(.56, .68, fbm(p, 22) + np.clip(bend, 0, .3))); c = np.where((p[:, 2] < .095)[:, None], tone(p, '26231f'), c); on = smooth(.055, .035, np.linalg.norm(p - vec(.05, 1.015, .24), axis=1)); return glowing(mix(c, rgb('ff8a2a'), on), on, .5)
    return parts + [Part('drum', drum, (-.20, .62, -.20), (.20, 1.11, .37), 420, oily(drum_paint), rigid('chest'), .8, res=.0045, loose=True)]


# ---- 工头：身上糊着水泥，插着钢筋，拖一根工字钢 ----

BEAM = (.30, .62, 0) # 工字钢握住的地方，往前（-Z）伸出去，单独一根骨头，跟着右手走
def girder(p):
    q = p - vec(*BEAM); x, y, z = q[:, 0], q[:, 1], q[:, 2]; long_ = np.maximum(z - .16, -1.10 - z); web = np.maximum(np.abs(x) - .011, np.abs(y) - .070); d = np.minimum(web, np.maximum(np.abs(x) - .052, np.abs(np.abs(y) - .070) - .011))
    return np.maximum(d, long_ + .03 * (noise(np.stack([x * 30, y * 30, x * 0], 1), 1.0) - .5) * (z < -.5))
def girder_paint(p, n, bend):
    c = tone(p, '8e3b26', .5, 18); c = mix(c, tone(p, '6d6f73', .4), .8 * smooth(.55, .66, fbm(p + 3, 20) + np.clip(bend, 0, .3))); q = p - vec(*BEAM); c = mix(c, tone(p, 'a49e92', .4), smooth(-.86, -.98, q[:, 2] + .08 * noise(p, 20))); return np.concatenate([mix(c, BLOOD, .8 * smooth(-.6, -.9, q[:, 2]) * smooth(.52, .62, fbm(p, 15))), np.full((len(p), 1), .55, F)], 1)
def foreman():
    P.frame(.045, .014); parts = worker(); P.BONES['beam'] = ['', *BEAM]
    def dusty(paint):
        def f(p, n, bend):
            a = paint(p, n, bend); c = a[:, :3]; k = smooth(.50, .58, fbm(p + 21, 9) + .20 * smooth(.02, .16, p[:, 0]) + .10 * np.clip(n[:, 1], 0, 1) - .06); g = tone(p, 'a7a198', .45, 34); g = mix(g, g * .5, smooth(.95, .99, 1 - np.abs(noise(p, 24) * 2 - 1))); c = mix(c, g, k * .92); return np.concatenate([c, a[:, 3:]], 1) if a.shape[1] == 4 else c
        return f
    for q in parts:
        if q.name not in ('head', 'hat'): q.paint = dusty(q.paint)
        if q.name == 'hat': q.loose = True
    slab = lambda p: join(ball(p, (.135, .930, .055), (.115, .075, .105)), ball(p, (.065, .850, .125), (.100, .130, .060)), .04) - .016 * noise(p, 26)
    bars = [((.09, .80, .10), (.20, 1.26, .23)), ((.04, .82, .11), (.06, 1.18, .31)), ((.15, .84, .08), (.33, 1.13, .16))]
    def rods(p): return np.min([rod(p, a, b, .0125, .002) + .0016 * np.sin((p @ vec(*(np.array(b) - np.array(a)))) * 420) for a, b in bars], 0)
    return parts + [Part('slab', slab, (.0, .70, -.08), (.28, 1.03, .22), 260, lambda p, n, b: tone(p, 'a7a198', .5, 30), lambda p: {'chest': np.full(len(p), .8, F), 'arm_R': np.full(len(p), .2, F)}, .7), Part('rods', rods, (.0, .78, .06), (.37, 1.30, .34), 150, lambda p, n, b: tone(p, '7a4527', .5, 40), rigid('chest'), .7, loose=True),
        Part('beam', girder, (.23, .52, -1.14), (.37, .72, .19), 330, girder_paint, rigid('beam'), .55, res=.006, loose=True)]


# ---- 零号：背上多两个裂开的气罐，血到一半撕掉防护服 ----

def zero():
    parts = trim(brute(), hood=430, tanks=330); by = {q.name: q for q in parts}; e = .070; skin = '9a6a5c'
    for k in ('shirt', 'hood', 'mask'): by[k].loose = True
    raw = flesh(skin, 9, None); sick = rgb('a8ff6a')
    def number(paint):
        def f(p, n, bend): # 胸口一个 0
            a = paint(p, n, bend); c = a[:, :3]; o = np.abs(np.hypot((p[:, 0] - .085) / .72, p[:, 1] - .845) - .036) - .010; return np.concatenate([mix(c, rgb('26231f'), smooth(.002, -.002, o) * (p[:, 2] < 0)), a[:, 3:]], 1)
        return f
    by['shirt'].paint = number(by['shirt'].paint)
    def veined(p, n, bend):
        c = raw(p, n, bend); v = np.abs(noise(p + .03 * noise(p, 14)[:, None] + 5, 13) * 2 - 1); reach = smooth(.50, .62, fbm(p + 2, 7) + .18 * (p[:, 1] > .8)); on = smooth(.085, .035, v) * reach; c = mix(c, c * .5, smooth(.20, .08, v) * reach); return glowing(mix(c, sick, on), on, .5)
    trunk = lambda p: top(.60, 0, 0, 0, e, (.74, .220), collar=False)(p) - .012 * noise(p, 18) + .010 * smooth(.012, .0, np.abs(p[:, 0])) * (p[:, 1] > .7)
    by['arm'].paint = veined
    skull = head(dead_head(1.0, 1.9, 1.2), dead_face(skin, 'b8ff7a', jaw=1.9, seed=12, char=True), 460); skull.name = 'skull'; skull.loose = True
    big = lambda p: (lambda q: np.minimum(rod(q, (-.215, .700, .235), (-.245, 1.080, .300), .066, .028), path(q, [(-.245, 1.09, .30), (-.20, 1.14, .24), (-.12, 1.05, .16)], [.015] * 3)[0]))(mirror(p))
    rip = lambda p: np.abs(np.abs(p[:, 0]) - .225 - .020 * np.sin(p[:, 1] * 70) - .018 * (noise(p, 30) - .5)) # 罐身上一道竖着的裂口
    def tank(open_):
        def f(p, n, bend):
            c = tone(p, 'b5a23a', .35); c = np.where((np.abs(p[:, 1] - .955) < .022)[:, None], rgb('26231f'), c); c = mix(c, tone(p, '6d3c22'), .8 * smooth(.56, .68, fbm(p + 1, 20) + np.clip(bend, 0, .3))); on = smooth(open_, open_ * .4, rip(p)) * (n[:, 2] > .1) * smooth(.72, .76, p[:, 1]) * smooth(1.05, 1.0, p[:, 1]); c = mix(c, rgb('201a14'), smooth(open_ * 1.8, open_, rip(p)) * (n[:, 2] > .1)); return glowing(mix(c, sick, on), on, .4)
        return f
    husk = lambda p: np.maximum(-join(-big(p), ball(mirror(p), (-.245, 1.02, .345), (.058, .130, .070)), .010), -9)
    lo, hi = (-.34, .66, .10), (.34, 1.17, .38)
    return parts + [Part('bare', trunk, (-.34, .50, -.33), (.34, 1.0, .26), 520, veined, P.torso_skin, .8, res=.005, loose=True), skull,
        Part('jugs_0', big, lo, hi, 300, tank(.011), rigid('chest'), .7, res=.005, loose=True), Part('jugs_1', husk, lo, hi, 300, tank(.020), rigid('chest'), .7, res=.005, loose=True)]


ALL = {f.__name__: (undead(f), 768) for f in (captain, croaker, alpha, oiler, foreman, zero)}
if __name__ == '__main__': P.main(ALL)
