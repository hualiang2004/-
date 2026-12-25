"""丧尸的动作，由 moves.py 引进来。站、慢走和挨打搬自 Quaternius 的 Universal Animation Library 一和二（CC0，quaternius.com），
追人的跛跑、狂奔、大块头的挪步，还有抓、咬、扑、吐和尖叫，用 moves.py 的 acted() 写。左右不对称才像坏掉的身体，走和抓另外各做一份左右相反的，几只站一起不会整齐划一。"""
import json, struct
import numpy as np
from __main__ import BONES, HALF, DOWN, acted, between, d2, inv, mul, names, once, other_side, out, planted, rest, step, turn, wave

# ---- 搬素材。它的 T 字站姿和我们的不一样，按每段骨头指的方向对齐 ----
CLIPS = {'z_idle': ['Zombie_Idle_Loop', True], 'z_walk': ['Zombie_Walk_Fwd_Loop', True],
    'z_hit': ['Hit_Chest', False], 'z_hit_b': ['Hit_Head', False], 'chop_tree': ['TreeChopping_Loop', True]}
MAP = {'hips': 'pelvis', 'spine': 'spine_01', 'chest': 'spine_03', 'head': 'Head', 'arm': 'upperarm', 'fore': 'lowerarm', 'hand': 'hand', 'leg': 'thigh', 'shin': 'calf', 'foot': 'foot'}
NEXT = {'upperarm': 'lowerarm', 'lowerarm': 'hand', 'thigh': 'calf', 'calf': 'foot'}
SOLE = ([0, -.085, .055], [0, -.085, -.085], [0, -.078, -.14])

def solve(L, move):
    W, X = {}, {}
    for k in names:
        u = BONES[k][0]; W[k] = mul(W[u], L[k]) if u else L[k]; X[k] = X[u] + turn(W[u], rest[k] - rest[u]) if u else rest[k] + move
    return W, X

def borrow(glb):
    b = open(glb, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; G = json.loads(b[20:20 + n]); B = b[28 + n:]; ND = G['nodes']
    up = {c: i for i, x in enumerate(ND) for c in x.get('children', [])}; ID = {x.get('name'): i for i, x in enumerate(ND)}
    def read(i):
        a = G['accessors'][i]; v = G['bufferViews'][a['bufferView']]; k = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(B, '<f4', a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    def world(clip, i, T):
        def at(p, still):
            if p not in clip.get(i, {}): return np.broadcast_to(np.array(still, float), (len(T), len(still)))
            t, v = clip[i][p]; v = v.astype(float).copy()
            if p == 'rotation':
                for k in range(1, len(v)): v[k] *= 1 if v[k] @ v[k - 1] >= 0 else -1
            r = np.stack([np.interp(T, t, v[:, k]) for k in range(v.shape[1])], 1); return r / np.linalg.norm(r, axis=1, keepdims=True) if p == 'rotation' else r
        q, p = at('rotation', ND[i].get('rotation', [0, 0, 0, 1])), at('translation', ND[i].get('translation', [0, 0, 0]))
        if i in up: Q, P = world(clip, up[i], T); return mul(Q, q), P + turn(Q, p)
        return q, p
    one = np.zeros(1); still = lambda s: world({}, ID[s], one); scale = (rest['leg_L'][1] - rest['foot_L'][1]) / (still('thigh_l')[1][0, 1] - still('foot_l')[1][0, 1])
    for title, (src, loop) in CLIPS.items():
        an = next((a for a in G['animations'] if a['name'] == src), None); clip = {}
        if an is None: continue
        for c in an['channels']:
            s = an['samplers'][c['sampler']]; clip.setdefault(c['target']['node'], {})[c['target']['path']] = (read(s['input'])[:, 0], read(s['output']))
        end = max(t[-1] for c in clip.values() for t, _ in c.values()); N = round(end * 30) + 1; T = np.linspace(0, end, N); M = {}
        for k in names:
            base, side = (k[:-2], '_' + k[-1].lower()) if k[-2:] in ('_L', '_R') else (k, ''); s = MAP[base] + side
            q, p = world(clip, ID[s], T); r, p0 = still(s); d = mul(mul(HALF, mul(q, inv(r[0]))), inv(HALF))
            if MAP[base] in NEXT: # 两边站着时这段骨头指的方向不同，先转到它的方向
                theirs = (still(NEXT[MAP[base]] + side)[1] - p0)[0] * [-1, 1, -1]; after = {'arm': 'fore', 'fore': 'hand', 'leg': 'shin', 'shin': 'foot'}[base] + k[-2:]
                d = mul(d, between(rest[after] - rest[k], theirs[None])[0])
            elif base == 'hand': d = mul(d, between(DOWN * [1 if side == '_l' else -1, 1, 1], np.array([[-1. if side == '_l' else 1., 0, 0]]))[0])
            if k == 'head' and loop and title[0] == 'z': d = mul(np.array([np.sin(d2(12)), 0, 0, np.cos(d2(12))]), d) # 头大头发长，照搬就只看得见头顶，抬起来一点
            M[k] = d
            if k == 'hips': move = (p - p0) * [-1, 1, -1] * scale
        L = {k: mul(inv(M[BONES[k][0]]), M[k]) if BONES[k][0] else M[k] for k in names}; move[:, [0, 2]] -= move[:, [0, 2]].mean(0) if loop else move[:1, [0, 2]]
        settle(title, L, move, float(end), loop)

def settle(title, L, move, seconds, loop, land=0.0):
    """让最低的脚踩着地，再从左脚最靠前的那一格开始。"""
    N = len(move); W, X = solve(L, move); low = np.min([(X[f] + turn(W[f], np.array(o)))[:, 1] for f in ('foot_L', 'foot_R') for o in SOLE], 0); f = np.concatenate([low[-2:-1] if loop else low[:1], low, low[1:2] if loop else low[-1:]]); move[:, 1] -= np.convolve(f, [.25, .5, .25], 'valid')
    pace = 0.0
    if loop:
        k = int(np.argmin(X['foot_L'][:-1, 2])); roll = lambda a: np.concatenate([np.roll(a[:-1], -k, 0), a[k:k + 1]]); L = {b: roll(v) for b, v in L.items()}; move = roll(move)
        z = X['foot_L'][:-1, 2], X['foot_R'][:-1, 2]; pace = float(sum(np.ptp(a) for a in z) / (1.16 * seconds))
    for v in L.values():
        for i in range(1, N): v[i] *= 1 if v[i] @ v[i - 1] >= 0 else -1
    h = X['hand_R'][:, 2], X['hand_L'][:, 2]; print(f"{title:9} {seconds:.2f}s 步速 {pace:.2f} 胯 {np.round(move.min(0), 2)} 到 {np.round(move.max(0), 2)} 右手最前 {np.argmin(h[0]) / (N - 1):.2f} 左手最前 {np.argmin(h[1]) / (N - 1):.2f}")
    out[title] = {'seconds': round(seconds, 4), 'loop': loop, 'frames': N, 'pace': round(pace, 3), 'land': land, 'turns': np.round(np.stack([L[k] for k in names], 1).reshape(-1), 4).tolist(), 'hips': np.round(move, 4).reshape(-1).tolist()}

def mirror(title, new):
    """左右相反的一份。循环的往后错半圈，照样从左脚最靠前开始。"""
    c = out[title]; q = np.array(c['turns']).reshape(c['frames'], -1, 4)[:, [names.index(other_side(k)) for k in names]] * [1, -1, -1, 1]; h = np.array(c['hips']).reshape(-1, 3) * [-1, 1, 1]
    if c['loop']: k = (c['frames'] - 1) // 2; roll = lambda a: np.concatenate([np.roll(a[:-1], -k, 0), a[k:k + 1]]); q = roll(q); h = roll(h)
    for i in range(1, len(q)): q[i] *= np.where((q[i] * q[i - 1]).sum(-1, keepdims=True) >= 0, 1, -1)
    out[new] = {**c, 'turns': np.round(q, 4).reshape(-1).tolist(), 'hips': np.round(h, 4).reshape(-1).tolist()}

# ---- 追人 ----
def feet(t, duty, front, back, touch, off, good, bad, apart, splay):
    L_, a = step(t, duty, front, back, touch, off, good); R_, b = step(t - .5, duty, front, back, touch * .3, off * .8, bad); L_[:, 0] += apart; R_[:, 0] -= apart; return {'foot_L': (L_, a, 8), 'foot_R': (R_, b, splay)}
def chase(t): # 跛着往前赶：左腿蹬，右脚撇着拖过来，踩上去身子就往右一塌；两手乱抓，一高一低
    good = {.53: (.32, .10, 54), .65: (.17, .16, 52), .79: (-.07, .12, 14), .91: (-.25, .055, -8)}; bad = {.53: (.34, .030, 42), .67: (.22, .040, 34), .81: (-.01, .050, 26), .92: (-.21, .035, 8)}
    fall = np.clip(wave(t, .70), 0, 1) ** 2 # 重心压在坏腿上
    return {'hip': np.stack([.018 - .045 * wave(t, .17), -.060 - .026 * wave(t, .24, 2) - .040 * fall, -.01 * wave(t, .1, 2)], 1), 'lean': 15 + 5 * wave(t, .22, 2) + 6 * fall, 'yaw': -10 * wave(t, -.03), 'roll': -7 * wave(t, .15) - 5 * fall, 'bend': 14 + 5 * wave(t, .32, 2), 'twist': 20 * wave(t, -.06) + 5, 'tip': 15 * wave(t, .20) - 6,
        'look': 2 + 9 * wave(t, .42, 2), 'turn': 8 * wave(t, .1) - 4, 'cant': 11 + 11 * wave(t, .30), **feet(t, .42, -.27, .30, -8, 44, good, bad, .015, 30),
        'arm_L': (66 + 20 * wave(t, .52) + 6 * wave(t, .3, 2), 12 + 6 * wave(t, .2), 38 + 16 * wave(t, .62), 14), 'arm_R': (30 + 24 * wave(t, .08), 14 + 6 * wave(t, .3), 46 + 18 * wave(t, .20), 6)}
def sprint(t): # 狂奔：几乎要栽下去，头往前探，胳膊甩得没有章法
    air = {.35: (.36, .16, 76), .46: (.33, .27, 86), .58: (.20, .30, 76), .70: (.03, .24, 46), .82: (-.15, .15, 12), .93: (-.27, .06, -10)}; low = {k: (a, b * .82, c) for k, (a, b, c) in air.items()}
    return {'hip': np.stack([-.030 * wave(t, .13), -.070 - .042 * wave(t, .20, 2), -.02 + .015 * wave(t, .02, 2)], 1), 'lean': 26 + 5 * wave(t, .16, 2), 'yaw': -13 * wave(t, -.04), 'roll': -9 * wave(t, .14), 'bend': 18 + 6 * wave(t, .28, 2), 'twist': 38 * wave(t, -.07), 'tip': 17 * wave(t, .17) + 4 * wave(t, .4, 3),
        'look': 4 + 8 * wave(t, .36, 2), 'turn': 9 * wave(t, .05), 'cant': 12 * wave(t, .28) - 6, **feet(t, .24, -.245, .285, -10, 56, air, low, .022, 14),
        'arm_L': (52 - 46 * wave(t, -.08), 20 + 9 * wave(t, .1), 42 - 26 * wave(t, .10), 4), 'arm_R': (18 - 58 * wave(t, .44), 24 + 10 * wave(t, .6), 52 - 30 * wave(t, .62), 0)}
def heavy(duty, front, back, high, lean): # 大块头：两脚撇开，重心整个压到一边才抬得动另一只脚，肚子和肩膀慢半拍跟过来
    air = {duty + (1 - duty) * a: v for a, v in {.22: (back * 1.02, high * .55, 34), .50: (.06, high, 22), .78: (front * .85, high * .75, -8)}.items()}
    def make(t):
        thud = wave(t, .10, 2)
        return {'hip': np.stack([-.075 * wave(t, .26), -.050 - .024 * thud, t * 0], 1), 'lean': lean + 3 * thud, 'yaw': -12 * wave(t, .02), 'roll': -9 * wave(t, .24), 'bend': 5 + 5 * wave(t, .20, 2), 'twist': 21 * wave(t, .03), 'tip': 19 * wave(t, .31),
            'look': 3 + 5 * wave(t, .27, 2), 'turn': 5 * wave(t, .1), 'cant': 8 * wave(t, .38), **feet(t, duty, front, back, -10, 34, air, air, -.045, 18),
            'arm_L': (14 - 26 * wave(t, .03), 40 + 6 * wave(t, .3), 42 - 10 * wave(t, .10), 24), 'arm_R': (14 + 26 * wave(t, .03), 40 - 6 * wave(t, .3), 42 + 10 * wave(t, .10), 24)}
    return make

# ---- 出手。打中都在 .45 ----
K = (0, .24, .45, .62, 1)
def key(t, *v): return once(dict(zip(K, v)), t)
def stance(t, front, side=1): # 左脚往前跨一步，右脚蹬着
    lift = once({0: 0, .24: .02, .36: .09, .45: 0, .85: .03, 1: 0}, t)
    return {'foot_L': (np.stack([t * 0 - .02, lift, key(t, -.03, .02, -front, -front, -.03)], 1), key(t, 0, 10, 0, 0, 0), 8), 'foot_R': (np.stack([t * 0 + .03, key(t, 0, 0, .035, .02, 0), key(t, .04, .04, .10, .09, .04)], 1), key(t, 0, 0, 34, 24, 0), 18)}
def grab(t): # 两手张开往后一仰，整个人砸过去抱住，咬住了甩头撕扯
    tear = np.sin((t - .45) * 2 * np.pi * 5.2) * np.clip((t - .45) / .06, 0, 1) * np.clip((.86 - t) / .2, 0, 1)
    return {'hip': np.stack([t * 0, key(t, -.03, -.07, -.10, -.09, -.03), key(t, 0, .07, -.20, -.17, 0)], 1), 'lean': key(t, 10, -8, 32, 26, 10), 'yaw': 5 * tear, 'bend': key(t, 10, -14, 26, 22, 10), 'twist': 13 * tear, 'tip': 6 * tear, 'look': key(t, 4, -30, 14, 10, 4), 'turn': 24 * tear, 'cant': key(t, 8, 14, -6, 0, 8) + 12 * tear, **stance(t, .30),
        'arm_L': (key(t, 34, 92, 82, 74, 34), key(t, 14, 58, 12, 10, 14), key(t, 36, 62, 34, 62, 36), key(t, 8, -8, 44, 52, 8)), 'arm_R': (key(t, 26, 84, 88, 78, 26), key(t, 14, 62, 10, 10, 14), key(t, 40, 70, 30, 66, 40), key(t, 8, -8, 40, 52, 8))}
def swipe(t): # 右手从头顶斜着抡下来，身子跟着拧过去
    return {'hip': np.stack([key(t, 0, .03, -.03, -.02, 0), key(t, -.03, -.05, -.10, -.09, -.03), key(t, 0, .05, -.15, -.13, 0)], 1), 'lean': key(t, 10, -4, 26, 28, 10), 'yaw': key(t, 0, -16, 18, 22, 0), 'bend': key(t, 10, -8, 20, 24, 10), 'twist': key(t, 0, -44, 46, 58, 0), 'tip': key(t, 0, 12, -12, -14, 0), 'look': key(t, 4, -12, 10, 14, 4), 'turn': key(t, 0, 10, -6, -12, 0), 'cant': key(t, 8, -14, 14, 16, 8), **stance(t, .26),
        'arm_L': (key(t, 34, 44, -18, -30, 34), key(t, 14, 24, 30, 28, 14), key(t, 36, 50, 52, 46, 36), 8), 'arm_R': (key(t, 26, 150, 74, 22, 26), key(t, 14, 36, 16, 6, 14), key(t, 40, 78, 22, 26, 40), key(t, 8, 0, 20, 40, 8))}
def pounce(t): # 蹲成一团，蹬出去时整个人拉直，手在最前面；最后手脚并用落地
    k = lambda *v: once(dict(zip((0, .20, .35, .52, .68, .86, 1), v)), t); arm = lambda n: (k(30, -34, -46, 118, 128, 70, 30), k(14, 26, 30, 22, 16, 18, 14), k(38, 60, 66, 18, 14, 50, 38), 8 + n)
    return {'hip': np.stack([t * 0, k(-.03, -.15, -.17, -.02, .0, -.15, -.03), k(0, .06, .09, -.10, -.06, 0, 0)], 1), 'lean': k(10, 34, 42, 46, 56, 34, 10), 'bend': k(10, 24, 26, -6, -4, 24, 10), 'look': k(4, -4, -8, -14, -10, 8, 4), 'cant': k(8, 0, -6, 6, 0, 8, 8),
        'foot_L': (np.stack([t * 0, k(0, 0, .01, .13, .24, .03, 0), k(-.03, -.03, 0, .20, .24, -.08, -.03)], 1), k(0, 6, 22, 60, 74, 0, 0), 8), 'foot_R': (np.stack([t * 0, k(0, 0, .01, .09, .17, .02, 0), k(.04, .04, .05, .26, .30, .08, .04)], 1), k(0, 10, 28, 66, 80, 12, 0), 16), 'arm_L': arm(0), 'arm_R': arm(4)}

def spit(t): # 仰头憋一口，猛地往前一甩
    return {'hip': np.stack([t * 0, key(t, -.03, -.06, -.08, -.07, -.03), key(t, 0, .07, -.12, -.10, 0)], 1), 'lean': key(t, 10, -10, 26, 22, 10), 'bend': key(t, 10, -24, 32, 28, 10), 'look': key(t, 4, -46, 2, 12, 4), 'cant': key(t, 8, -10, 6, 6, 8), **stance(t, .22),
        'arm_L': (key(t, 34, -30, -44, -36, 34), key(t, 14, 26, 32, 28, 14), key(t, 36, 50, 30, 30, 36), 6), 'arm_R': (key(t, 26, -34, -48, -40, 26), key(t, 14, 26, 34, 30, 14), key(t, 40, 54, 28, 30, 40), 6)}
def scream(t): # 缩一下，挺胸仰头，两手往后撑开，整个人都在抖
    shake = np.sin(t * 2 * np.pi * 13) * np.clip((t - .38) / .08, 0, 1) * np.clip((.90 - t) / .15, 0, 1); k = lambda *v: once(dict(zip((0, .24, .45, .82, 1), v)), t)
    return {'hip': np.stack([shake * .004, k(-.03, -.12, -.03, -.03, -.03), k(0, .04, -.05, -.05, 0)], 1), 'lean': k(10, 24, -4, -4, 10), 'bend': k(10, 30, -26, -24, 10) + shake, 'twist': 2.5 * shake, 'look': k(4, 30, -44, -40, 4) + 2 * shake, 'turn': 5 * shake, 'cant': k(8, 0, -8, 10, 8),
        'foot_L': (np.stack([t * 0 - .03, t * 0, t * 0 - .06], 1), 0, 12), 'foot_R': (np.stack([t * 0 + .03, t * 0, t * 0 + .07], 1), 0, 18), 'arm_L': (k(34, 60, -34, -30, 34) + 2 * shake, k(14, 8, 44, 42, 14), k(36, 100, 40, 44, 36), k(8, 30, -10, -10, 8)), 'arm_R': (k(26, 56, -38, -34, 26) - 2 * shake, k(14, 8, 46, 44, 14), k(40, 104, 36, 40, 40), k(8, 30, -10, -10, 8))}
def reel(t): # 挨了重的：上身被打得往后折，踉跄着倒两步才站住
    k = lambda *v: once(dict(zip((0, .16, .36, .58, .80, 1), v)), t)
    return {'hip': np.stack([k(0, .02, .04, -.03, -.01, 0), k(-.03, -.05, -.09, -.08, -.05, -.03), k(0, .06, .10, .07, .02, 0)], 1), 'lean': k(10, -14, -20, -6, 12, 10), 'yaw': k(0, 12, 16, -8, -4, 0), 'bend': k(10, -22, -20, 2, 18, 10), 'twist': k(0, 20, 26, -14, -6, 0), 'tip': k(0, 6, 10, -8, -2, 0), 'look': k(4, -30, 6, 16, 10, 4), 'cant': k(8, -16, -20, 14, 12, 8),
        'foot_L': (np.stack([t * 0 - .03, k(0, .02, 0, .07, 0, 0), k(-.03, -.05, -.14, .10, .16, -.03)], 1), k(0, -14, -10, 16, 6, 0), 10), 'foot_R': (np.stack([t * 0 + .04, k(0, .08, 0, 0, .04, 0), k(.04, .10, .24, .16, .06, .04)], 1), k(0, 14, 10, 0, 8, 0), 22),
        'arm_L': (k(34, 74, 58, 10, 30, 34), k(14, 48, 56, 34, 18, 14), k(36, 24, 34, 50, 40, 36), 6), 'arm_R': (k(26, 60, 66, 20, 20, 26), k(14, 54, 50, 30, 18, 14), k(40, 28, 24, 46, 44, 40), 6)}

def add(packs):
    for glb in packs: borrow(glb)
    acted('z_chase', .80, chase, True, .57 / (.42 * .80)); acted('z_sprint', .56, sprint, True, .53 / (.24 * .56), 60)
    acted('z_plod', 1.10, heavy(.58, -.24, .25, .085, 6), True, .49 / (.58 * 1.10)); acted('z_charge', .84, heavy(.46, -.28, .29, .12, 14), True, .57 / (.46 * .84))
    for title, make, seconds in (('z_grab', grab, .8), ('z_swipe', swipe, .8), ('z_pounce', pounce, .9), ('z_spit', spit, .9), ('z_scream', scream, 1.4), ('z_reel', reel, .62)): acted(title, seconds, make, fps=60); out[title]['land'] = .45
    for title in ('z_idle', 'z_walk', 'z_chase', 'z_sprint', 'z_plod', 'z_charge', 'z_swipe', 'z_reel'): mirror(title, title + '_m')
