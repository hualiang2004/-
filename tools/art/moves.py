"""动作。把 KayKit 角色包（CC0，Kay Lousberg，github.com/KayKit-Game-Assets）的动作搬到 people.py 的骨骼上：
python moves.py <Skeleton_Minion.glb> <输出目录>，得到 moves.json，再由 tools/bake_people.gd 转成 assets/people/moves.res。
每个动作每秒 30 格，每格 16 块骨头的转动（相对上一级，四元数）和胯的位移。"""
import json, struct, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0]); GLB, OUT = sys.argv[1], sys.argv[2] + '/'; sys.argv = ['people', OUT, '-']
import numpy as np
from people import A, ANK, BONES, DOWN, HIP, KNE

# 名字：[原来的动作, 循环吗, 打中的时刻（秒）]
CLIPS = {'idle': ['Idle', True], 'run': ['Running_A', True],
    'chop': ['1H_Melee_Attack_Chop', False, 0.64], 'slash': ['1H_Melee_Attack_Slice_Diagonal', False, 0.42], 'sweep': ['1H_Melee_Attack_Slice_Horizontal', False, 0.27],
    'heavy': ['2H_Melee_Attack_Chop', False, 0.82], 'reap': ['2H_Melee_Attack_Slice', False, 0.42], 'stab': ['2H_Melee_Attack_Stab', False, 0.44], 'punch': ['Unarmed_Melee_Attack_Punch_A', False, 0.45], 'claw': ['Dualwield_Melee_Attack_Slice', False, 0.57],
    'hit': ['Hit_A', False], 'hit_b': ['Hit_B', False], 'aim': ['2H_Ranged_Aiming', True], 'sit': ['Sit_Chair_Idle', True], 'lie': ['Lie_Idle', True],
    'die': ['Death_A', False], 'die_b': ['Death_B', False], 'two': ['2H_Melee_Idle', True],
    'leap': ['Jump_Start', False], 'air': ['Jump_Idle', True], 'land': ['Jump_Land', False],
    'guard': ['Blocking', True], 'bash': ['Block_Attack', False, 0.45], 'throw': ['Throw', False, 0.72], 'whirl': ['2H_Melee_Attack_Spin', False, 0.74], 'raise': ['Spellcast_Raise', False, 0.6],
    'crash': ['1H_Melee_Attack_Jump_Chop', False, 0.79], 'rage': ['Taunt_Longer', False, 1.0], 'cast': ['Spellcast_Shoot', False, 0.4], 'spew': ['Spellcasting', True]}
MAP = {'hips': 'hips', 'spine': 'spine', 'chest': 'chest', 'head': 'head', 'arm': 'upperarm', 'fore': 'lowerarm', 'hand': 'hand', 'leg': 'upperleg', 'shin': 'lowerleg', 'foot': 'foot'}

b = open(GLB, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; G = json.loads(b[20:20 + n]); B = b[28 + n:]; ND = G['nodes']
def read(i):
    a = G['accessors'][i]; v = G['bufferViews'][a['bufferView']]; k = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]
    return np.frombuffer(B, '<f4', a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
def mul(a, b):
    x1, y1, z1, w1 = np.moveaxis(np.asarray(a, float), -1, 0); x2, y2, z2, w2 = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], -1)
def inv(q): return np.asarray(q, float) * [-1, -1, -1, 1]
def turn(q, v): return mul(mul(q, np.concatenate([np.broadcast_to(v, np.shape(q)[:-1] + (3,)), np.zeros(np.shape(q)[:-1] + (1,))], -1)), inv(q))[..., :3]
up = {c: i for i, x in enumerate(ND) for c in x.get('children', [])}; ID = {x.get('name'): i for i, x in enumerate(ND)}

def world(clip, name, T):
    """这块骨头在每一格的世界转动和位置。"""
    i = ID[name]; ch = clip.get(i, {}); x = ND[i]
    def at(p, rest):
        if p not in ch: return np.broadcast_to(np.array(rest, float), (len(T), len(rest)))
        t, v = ch[p]; v = v.astype(float).copy()
        if p == 'rotation':
            for k in range(1, len(v)): v[k] *= 1 if v[k] @ v[k - 1] >= 0 else -1
        r = np.stack([np.interp(T, t, v[:, k]) for k in range(v.shape[1])], 1); return r / np.linalg.norm(r, axis=1, keepdims=True) if p == 'rotation' else r
    q, p = at('rotation', x.get('rotation', [0, 0, 0, 1])), at('translation', x.get('translation', [0, 0, 0]))
    if i in up and 'name' in ND[up[i]] and ND[up[i]]['name'] != 'Rig': Q, P = world(clip, ND[up[i]]['name'], T); return mul(Q, q), P + turn(Q, p)
    return q, p

HALF = np.array([0, 1, 0, 0.]) # 原来的模型朝 +Z，转半圈
names = list(BONES); rest = {k: np.array(v[1:]) for k, v in BONES.items()}
scale = (HIP[1] - ANK[1]) / .376
out = {}
for title, (src, loop, *land) in CLIPS.items():
    an = next((a for a in G['animations'] if a['name'] == src), None)
    if an is None: print('没有', src); continue
    clip = {}
    for c in an['channels']:
        s = an['samplers'][c['sampler']]; clip.setdefault(c['target']['node'], {})[c['target']['path']] = (read(s['input'])[:, 0], read(s['output']))
    end = max(t[-1] for c in clip.values() for t, _ in c.values()); N = max(2, round(end * 30) + 1); T = np.linspace(0, end, N); M = {}
    for k in names:
        base, side = (k[:-2], k[-1]) if k[-2:] in ('_L', '_R') else (k, ''); s = MAP[base] + ('.' + side.lower() if side else '')
        q, p = world(clip, s, T); r, p0 = world({}, s, T[:1]); d = mul(mul(HALF, mul(q, inv(r[0]))), inv(HALF))
        if base in ('arm', 'fore', 'hand'): a = -A / 2 * (-1 if side == 'L' else 1); d = mul(d, inv([0, 0, np.sin(a), np.cos(a)]))
        M[k] = d
        if k == 'hips': move = (p - p0) * [-1, 1, -1] * scale
    L = {k: mul(inv(M[BONES[k][0]]), M[k]) if BONES[k][0] else M[k] for k in names}
    for v in L.values():
        for i in range(1, N): v[i] *= 1 if v[i] @ v[i - 1] >= 0 else -1
    # 正着算一遍，量脚步和出手
    W, X = {}, {}
    for k in names:
        u = BONES[k][0]
        if u: W[k] = mul(W[u], L[k]); X[k] = X[u] + turn(W[u], rest[k] - rest[u])
        else: W[k] = L[k]; X[k] = rest[k] + move
    if loop and title in ('walk', 'run', 'back', 'shamble'): # 都从左脚最靠前开始，走和跑才能平顺地混
        k = int(np.argmin(X['foot_L'][:-1, 2])); roll = lambda a: np.concatenate([np.roll(a[:-1], -k, 0), a[k:k + 1]])
        L = {b: roll(v) for b, v in L.items()}; move = roll(move); X = {b: roll(v) for b, v in X.items()}
    f = X['foot_L']; low = f[:, 1].min(); down = f[:, 1] < low + .02; v = np.gradient(f[:, 2], T); pace = float(np.median(v[down])) if down.any() else 0
    h = X['hand_R']; hv = np.linalg.norm(np.gradient(h, T, axis=0), axis=1); tip = h + turn(W['hand_R'], np.array([0, 0, -.6])); tv = np.linalg.norm(np.gradient(tip, T, axis=0), axis=1)
    print(f"{title:8} {end:.2f}s 格{N:3} 脚最低{low - ANK[1]:+.3f} 步速{pace:+.2f} 手最快{T[np.argmax(hv)]:.2f} 武器尖最快{T[np.argmax(tv)]:.2f} 尖最前{T[np.argmin(tip[:, 2])]:.2f}({tip[:, 2].min():.2f}) 尖最低{T[np.argmin(tip[:, 1])]:.2f}")
    out[title] = {'seconds': round(float(end), 4), 'loop': loop, 'frames': N, 'pace': round(pace, 3), 'land': round(land[0] / float(end), 3) if land else 0.0,
        'turns': np.round(np.stack([L[k] for k in names], 1).reshape(-1), 4).tolist(), 'hips': np.round(move, 4).reshape(-1).tolist()}

# 工头右手拿着工字钢，扔砖用左手，把动作左右翻过来
def flipped(title, new):
    c = out[title]; q = np.array(c['turns']).reshape(c['frames'], -1, 4); q = q[:, [names.index(other_side(k)) for k in names]] * [1, -1, -1, 1]; h = np.array(c['hips']).reshape(-1, 3) * [-1, 1, 1]; out[new] = {**c, 'turns': np.round(q, 4).reshape(-1).tolist(), 'hips': h.reshape(-1).tolist()}
other_side = lambda b: b[:-1] + {'L': 'R', 'R': 'L'}[b[-1]] if b[-2:] in ('_L', '_R') else b
flipped('throw', 'toss'); del out['throw']

# ---- 走路。素材里的走都是高抬腿，这几个照真人的步态写：脚跟先着地，脚贴着地往前带，胳膊垂着轻轻摆 ----

def curve(keys, t):
    """一圈里的关键角度（时刻 0 到 1，度），首尾相接地平滑连起来。"""
    from scipy.interpolate import CubicSpline
    k = sorted(keys.items()); x = [a for a, _ in k] + [1 + k[0][0]]; y = [b for _, b in k] + [k[0][1]]
    return np.radians(CubicSpline(x, y, bc_type='periodic')(np.mod(t - x[0], 1) + x[0]))

def spin(axis, a): axis = np.array(axis, float) / np.linalg.norm(axis); return np.concatenate([np.sin(a / 2)[:, None] * axis, np.cos(a / 2)[:, None]], 1)

# 迈步时大腿、膝盖、脚踝的角度。0 是脚跟着地，0.6 离地。
STEP = {'leg': {0: 25, .12: 21, .30: 4, .50: -14, .60: -8, .72: 14, .85: 27}, 'shin': {0: -4, .13: -15, .38: -4, .52: -14, .62: -36, .73: -54, .87: -20}, 'foot': {0: 8, .08: -3, .3: 5, .47: 11, .60: -14, .74: -2, .9: 6}}
# 拖着的那条腿：膝盖不怎么弯，脚尖耷拉着蹭地。
DRAG = {'leg': {0: 14, .30: 0, .55: -20, .75: -8, .9: 10}, 'shin': {0: -8, .30: -12, .55: -20, .72: -30, .88: -14}, 'foot': {0: -4, .30: 6, .55: 4, .70: -14, .88: -10}}

def gait(title, seconds, left, right, big=1.0, crouch=0, swing=16, elbow=16, lean=3, roll=2, sway=.010, twist=5, hang=16, wide=0):
    """big 是步子大小，crouch 是一直弯着多少，roll 和 sway 是身子左右晃，wide 是两腿撇开多少。角度都是度。"""
    N = round(seconds * 30) + 1; t = np.linspace(0, 1, N); L = {k: np.tile([0, 0, 0, 1.], (N, 1)) for k in names}; c = lambda a, ph=0: np.cos(2 * np.pi * (t - ph)) * np.radians(a)
    X, Y, Z = [1, 0, 0], [0, 1, 0], [0, 0, 1]; one = np.ones(N)
    L['hips'] = mul(spin(Y, c(-twist)), spin(Z, np.sin(2 * np.pi * (t + .02)) * np.radians(roll)))
    L['spine'] = mul(spin(X, one * np.radians(-lean)), spin(Y, c(twist))); L['chest'] = mul(spin(Y, c(twist * .9)), spin(Z, -np.sin(2 * np.pi * (t + .02)) * np.radians(roll * 1.2)))
    L['head'] = mul(spin(Y, c(-twist * .9)), spin(X, np.radians(lean * .6) + np.cos(4 * np.pi * t) * .012))
    for s, m, ph, step in (('_L', 1, 0, left), ('_R', -1, .5, right)):
        u = t - ph; k = {b: curve(v, u) for b, v in step.items()}; bend = np.radians(crouch)
        L['leg' + s] = mul(spin(Z, -one * m * np.radians(wide) - np.sin(2 * np.pi * (t + .02)) * np.radians(roll)), spin(X, k['leg'] * big + bend)); L['shin' + s] = spin(X, k['shin'] * (.4 + .6 * big) - bend * 1.9); L['foot' + s] = mul(spin(X, k['foot'] + bend * .9), spin(Z, one * m * np.radians(wide)))
        # 胳膊和对侧的腿一起往前，往后摆的时候肘子伸直
        a = -c(swing, ph) + np.radians(2); L['arm' + s] = mul(spin(X, a), spin(Z, one * m * np.radians(hang)))
        L['fore' + s] = spin(np.cross(DOWN * [m, 1, 1], [0, 0, -1]), np.radians(elbow) + np.clip(-c(1, ph - .06) * 57.3, -1, 1) * np.radians(elbow * .5)); L['hand' + s] = spin(X, a * .3)
    # 胯的高低由踩着地的那只脚定
    move = np.zeros((N, 3)); move[:, 0] = -np.sin(2 * np.pi * (t + .02)) * sway; W, P = {}, {}
    for k in names:
        u = BONES[k][0]; W[k] = mul(W[u], L[k]) if u else L[k]; P[k] = P[u] + turn(W[u], rest[k] - rest[u]) if u else rest[k] + move
    sole = lambda s: np.min([(P['foot' + s] + turn(W['foot' + s], np.array(o)))[:, 1] for o in ([0, -.085, .055], [0, -.085, -.085], [0, -.078, -.14])], 0)
    low = np.minimum(sole('_L'), sole('_R')); k = np.array([.25, .5, .25]); f = np.concatenate([low[-2:-1], low, low[1:2]]); move[:, 1] = -np.convolve(f, k, 'valid') + .001
    f = P['foot_L'][:, 2]; g = P['foot_R'][:, 2]; pace = float(((f[:-1].max() - f.min()) + (g.max() - g.min())) / (1.16 * seconds))
    print(f'{title:8} {seconds}s 步速 {pace:.2f} 胯 {move[:, 1].min():+.3f} 到 {move[:, 1].max():+.3f}')
    out[title] = {'seconds': seconds, 'loop': True, 'frames': N, 'pace': round(pace, 3), 'land': 0.0, 'turns': np.round(np.stack([L[k] for k in names], 1).reshape(-1), 4).tolist(), 'hips': np.round(move, 4).reshape(-1).tolist()}

gait('walk', .9, STEP, STEP)
gait('shamble', 1.5, STEP, DRAG, .75, crouch=8, swing=5, elbow=14, lean=10, roll=6, sway=.030, twist=8, hang=12)
gait('lurch', .9, STEP, DRAG, 1.35, crouch=10, swing=10, elbow=20, lean=14, roll=7, sway=.030, twist=11, hang=10)
gait('stomp', 1.0, STEP, STEP, .95, crouch=6, swing=14, elbow=30, lean=5, roll=9, sway=.045, twist=11, hang=-4, wide=7)

# ---- 狼。骨头见 crowd.py 的 wolf_frame，前腿就是胳膊。动作照真狼小跑和飞奔的步序写 ----
import crowd
crowd.wolf_frame(); rest = {k: np.array(v[1:]) for k, v in BONES.items()}
FRONT = {'arm': {0: 26, .30: 2, .52: -26, .70: -4, .88: 28}, 'fore': {0: 0, .30: 0, .52: 6, .68: 62, .86: 20}, 'hand': {0: 0, .3: 6, .52: 30, .68: -60, .88: -8}}
BACK = {'leg': {0: 22, .30: 0, .52: -24, .70: 0, .88: 26}, 'shin': {0: -6, .30: -4, .52: 6, .70: -46, .88: -22}, 'foot': {0: 0, .30: 4, .52: -16, .70: 40, .88: 14}}

def beast(title, seconds, make, loop=False, ground=True):
    """make(t, L) 往 L 里填每块骨头的转动，返回胯的位移。ground 为真时让最低的脚踩着地。"""
    N = round(seconds * 30) + 1; t = np.linspace(0, 1, N); L = {k: np.tile([0, 0, 0, 1.], (N, 1)) for k in names}; move = make(t, L); W, P = {}, {}
    for k in names:
        u = BONES[k][0]; W[k] = mul(W[u], L[k]) if u else L[k]; P[k] = P[u] + turn(W[u], rest[k] - rest[u]) if u else rest[k] + move
    if ground:
        low = np.min([(P[b] + turn(W[b], np.array(o)))[:, 1] for b, o in (('hand_L', [0, -.10, -.03]), ('hand_R', [0, -.10, -.03]), ('foot_L', [0, -.17, -.05]), ('foot_R', [0, -.17, -.05]))], 0); f = np.concatenate([low[-2:-1] if loop else low[:1], low, low[1:2] if loop else low[-1:]]); move[:, 1] -= np.convolve(f, [.25, .5, .25], 'valid')
    f = P['hand_L'][:, 2]; pace = float((f.max() - f.min()) / (.5 * seconds)) if loop else 0
    print(f'{title:10} {seconds}s 步速 {pace:.2f}')
    out[title] = {'seconds': seconds, 'loop': loop, 'frames': N, 'pace': round(pace, 3), 'land': .45, 'turns': np.round(np.stack([L[k] for k in names], 1).reshape(-1), 4).tolist(), 'hips': np.round(move, 4).reshape(-1).tolist()}

X, Y, Z = [1, 0, 0], [0, 1, 0], [0, 0, 1]
def keys(k, t): # 不循环的关键角度
    from scipy.interpolate import PchipInterpolator
    return np.radians(PchipInterpolator(list(k), list(k.values()))(t))
def stride(L, t, phase, big, reach=1.0):
    for s in ('_L', '_R'):
        for step, ph in ((FRONT, phase['f' + s]), (BACK, phase['b' + s])):
            for i, (b, v) in enumerate(step.items()): L[b + s] = spin(X, curve(v, t - ph) * (big * (reach if i == 0 else 1)))

def trot(t, L):
    stride(L, t, {'f_L': 0, 'b_R': .02, 'f_R': .5, 'b_L': .52}, .85); w = 2 * np.pi * t
    L['hips'] = spin(Y, np.cos(w) * .05); L['spine'] = spin(Y, -np.cos(w) * .07); L['chest'] = spin(X, np.cos(2 * w) * .02 - .05); L['head'] = spin(X, -.10 + np.cos(2 * w + .6) * .04); return np.zeros((len(t), 3))
def gallop(t, L):
    stride(L, t, {'b_L': 0, 'b_R': .10, 'f_L': .42, 'f_R': .54}, 1.0, 1.55); w = 2 * np.pi * t; arch = np.cos(w - .3) # 收腿时弓背，蹬出去时伸直
    L['hips'] = spin(X, -arch * .20 + .02); L['spine'] = spin(X, arch * .22); L['chest'] = spin(X, arch * .12 - .06); L['head'] = spin(X, -arch * .14 - .05); m = np.zeros((len(t), 3)); m[:, 1] = .03 + .035 * np.cos(w - 5.6); return m
def stand(t, L):
    b = np.sin(2 * np.pi * t); L['chest'] = spin(X, -.10 + b * .012); L['head'] = mul(spin(X, -.16 + b * .02), spin(Y, np.sin(2 * np.pi * t + 1) * .10)); L['spine'] = spin(X, b * .012 + .0)
    for s in ('_L', '_R'): L['arm' + s] = spin(X, .16 - b * .01); L['fore' + s] = spin(X, np.full(len(t), -.06)); L['leg' + s] = spin(X, np.full(len(t), .06))
    return np.zeros((len(t), 3))
def bite(t, L): # 往后一坐，再扑上去合嘴甩头
    c = lambda a, b, d: keys({0: 0, .28: a, .45: b, .62: d, 1: 0}, t); L['hips'] = spin(X, c(-6, 8, 6)); L['spine'] = spin(X, c(-4, 8, 6)); L['chest'] = spin(X, c(-8, 14, 8)); L['head'] = mul(spin(X, c(22, -34, -14)), mul(spin(Y, keys({0: 0, .45: 0, .58: 16, .72: -14, .85: 6, 1: 0}, t)), spin(Z, keys({0: 0, .45: 0, .58: 14, .72: -12, 1: 0}, t))))
    for s, k in (('_L', 1), ('_R', .8)): L['arm' + s] = spin(X, c(18, 26, 14) * k); L['fore' + s] = spin(X, c(-10, 4, 0)); L['leg' + s] = spin(X, c(20, -26, -14)); L['shin' + s] = spin(X, c(-30, 18, 8)); L['foot' + s] = spin(X, c(16, -14, -6))
    m = np.zeros((len(t), 3)); m[:, 2] = keys({0: 0, .28: .08, .45: -.26, .62: -.18, 1: 0}, t) * 180 / np.pi; return m
def flinch(t, L):
    c = lambda a: keys({0: 0, .25: a, .55: a * .5, 1: 0}, t); L['chest'] = mul(spin(X, c(-8)), spin(Z, c(12))); L['head'] = mul(spin(X, c(18)), spin(Y, c(-26))); L['spine'] = spin(Y, c(10)); L['hips'] = spin(X, c(-5)); return np.zeros((len(t), 3))
def fall(t, L): # 腿一软，侧着倒下
    c = lambda a, at=.75: keys({0: 0, at * .4: a * .25, at: a, 1: a}, t); L['hips'] = mul(spin(Z, c(86, .7)), spin(X, c(4))); L['head'] = mul(spin(X, c(20)), spin(Y, c(14, .9))); L['chest'] = spin(X, c(-8))
    for s, k in (('_L', 1), ('_R', .7)): L['arm' + s] = spin(X, c(34) * k); L['fore' + s] = spin(X, c(30) * k); L['hand' + s] = spin(X, c(-40) * k); L['leg' + s] = spin(X, c(-22) * k); L['shin' + s] = spin(X, c(-20) * k); L['foot' + s] = spin(X, c(26) * k)
    m = np.zeros((len(t), 3)); m[:, 1] = keys({0: 0, .25: -.06, .7: -.385, .8: -.365, .88: -.385, 1: -.385}, t) * 180 / np.pi; m[:, 0] = keys({0: 0, .7: .12, 1: .12}, t) * 180 / np.pi; return m
beast('wolf_idle', 3.0, stand, True); beast('wolf_walk', .62, trot, True); beast('wolf_run', .46, gallop, True, False)
beast('wolf_bite', .8, bite); beast('wolf_hit', .5, flinch); beast('wolf_die', .9, fall, ground=False)
# ---- 狼王的大招 ----
def pounce(t, L): # 压低身子蓄力，屁股翘着，猛地蹬出去；中间一段人在空中伸展开，最后前脚先落地
    c = lambda low, up, air, down: keys({0: 0, .22: low, .37: low * 1.12, .45: up, .60: air, .76: down, 1: 0}, t); L['hips'] = spin(X, c(-13, 14, 2, -10)); L['spine'] = spin(X, c(-2, 6, 4, 4)); L['chest'] = spin(X, c(-8, 8, 6, -6)); L['head'] = spin(X, c(20, -20, -24, 8))
    for s, k in (('_L', 1), ('_R', .86)): L['arm' + s] = spin(X, c(52, 56, 72, 30) * k); L['fore' + s] = spin(X, c(-78, 8, -14, -22)); L['hand' + s] = spin(X, c(34, -24, -26, 6)); L['leg' + s] = spin(X, c(34, -46, -52, 26) * k); L['shin' + s] = spin(X, c(-52, 30, 16, -34)); L['foot' + s] = spin(X, c(34, -26, -10, 18))
    m = np.zeros((len(t), 3)); m[:, 2] = keys({0: 0, .22: .10, .37: .14, .45: -.10, .60: -.16, .8: -.06, 1: 0}, t) * 180 / np.pi; return m
def howl(t, L): # 坐下，仰头长嚎，嚎的时候脖子微微发颤
    c = lambda a, b: keys({0: 0, .20: b, .42: a, .84: a, 1: 0}, t); shake = np.sin(t * 2 * np.pi * 14) * keys({0: 0, .45: 1, .8: 1, .9: 0, 1: 0}, t)
    L['hips'] = spin(X, c(26, 8)); L['spine'] = spin(X, c(10, -4)); L['chest'] = spin(X, c(12, -8)); L['head'] = mul(spin(X, c(46, -24) + shake), spin(Y, c(8, 0)))
    for s, k in (('_L', 1), ('_R', .9)): L['arm' + s] = spin(X, c(-40, 6)); L['fore' + s] = spin(X, c(-8, -4)); L['leg' + s] = spin(X, c(38, 6) * k); L['shin' + s] = spin(X, c(-66, -10) * k); L['foot' + s] = spin(X, c(4, 4))
    return np.zeros((len(t), 3))
def dazed(t, L): # 撞晕了，四条腿撇着打晃，头耷拉着转
    a = 2 * np.pi * t; one = np.ones(len(t)); L['hips'] = mul(spin(Z, np.sin(a) * .10), spin(Y, np.cos(a) * .06)); L['spine'] = spin(Z, np.sin(a + .5) * .06); L['chest'] = mul(spin(Z, -np.sin(a) * .14), spin(X, -.16 + np.sin(2 * a) * .03)); L['head'] = mul(spin(X, -.50 + np.cos(a) * .16), mul(spin(Y, np.sin(a) * .42), spin(Z, np.cos(a) * .22)))
    for s, m in (('_L', -1), ('_R', 1)): L['arm' + s] = mul(spin(Z, one * .22 * m - np.sin(a) * .02), spin(X, one * .24)); L['fore' + s] = spin(X, one * -.42); L['leg' + s] = mul(spin(Z, one * .18 * m), spin(X, one * .20)); L['shin' + s] = spin(X, one * -.34)
    return np.zeros((len(t), 3))
beast('wolf_pounce', 1.4, pounce); beast('wolf_howl', 2.6, howl); beast('wolf_dazed', 1.7, dazed, True)
json.dump(out, open(OUT + 'moves.json', 'w'))
