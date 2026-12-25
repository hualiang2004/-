"""动作。把 KayKit 角色包（CC0，Kay Lousberg，github.com/KayKit-Game-Assets）的动作搬到 people.py 的骨骼上：
python moves.py <Skeleton_Minion.glb> <输出目录> <UAL1_Standard.glb> <UAL2_Standard.glb>，得到 moves.json，再由 tools/bake_people.gd 转成 assets/people/moves.res。
每个动作每秒 30 格，每格 16 块骨头的转动（相对上一级，四元数）和胯的位移。"""
import json, struct, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0]); GLB, OUT, UAL = sys.argv[1], sys.argv[2] + '/', sys.argv[3:]; sys.argv = ['people', OUT, '-']
import numpy as np
import people as P
from people import A, ANK, BONES, DOWN, HIP, KNE

# 名字：[原来的动作, 循环吗, 打中的时刻（秒）]
CLIPS = {'idle': ['Idle', True], 'run': ['Running_A', True],
    'chop': ['1H_Melee_Attack_Chop', False, 0.64], 'slash': ['1H_Melee_Attack_Slice_Diagonal', False, 0.42], 'sweep': ['1H_Melee_Attack_Slice_Horizontal', False, 0.27],
    'heavy': ['2H_Melee_Attack_Chop', False, 0.82], 'reap': ['2H_Melee_Attack_Slice', False, 0.42], 'stab': ['2H_Melee_Attack_Stab', False, 0.44], 'punch': ['Unarmed_Melee_Attack_Punch_A', False, 0.45], 'claw': ['Dualwield_Melee_Attack_Slice', False, 0.57],
    'hit': ['Hit_A', False], 'hit_b': ['Hit_B', False], 'aim': ['2H_Ranged_Aiming', True], 'sit': ['Sit_Chair_Idle', True], 'lie': ['Lie_Idle', True],
    'die': ['Death_A', False], 'die_b': ['Death_B', False], 'two': ['2H_Melee_Idle', True],
    'guard': ['Blocking', True], 'bash': ['Block_Attack', False, 0.45], 'throw': ['Throw', False, 0.72], 'whirl': ['2H_Melee_Attack_Spin', False, 0.74], 'raise': ['Spellcast_Raise', False, 0.6],
    'crash': ['1H_Melee_Attack_Jump_Chop', False, 0.79]}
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
gait('stomp', 1.0, STEP, STEP, .95, crouch=6, swing=14, elbow=30, lean=5, roll=9, sway=.045, twist=11, hang=-4, wide=7)

# ---- 主角的站、走、跑、急停、跳。素材里的胳膊是给宽肩膀的大块头做的，一直往两边张着，这几个重新写：
# 先定脚踩在哪、胯怎么走，再反推腿；胳膊以肩为轴前后摆，肘子弯着，不往外张 ----
P.frame(); rest = {k: np.array(v[1:]) for k, v in BONES.items()}
SIDE = (('_L', -1), ('_R', 1)); THIGH = np.array(KNE) - HIP; CALF = np.array(ANK) - KNE; BALL = np.array([0, -.078, -.085]) # 脚掌着地的那一点，相对脚踝
d2 = np.radians
def loop_(k, t):
    """一圈里的关键数值，首尾相接。"""
    from scipy.interpolate import CubicSpline
    x = sorted(k); return CubicSpline(x + [1 + x[0]], [k[a] for a in x] + [k[x[0]]], bc_type='periodic')(np.mod(t - x[0], 1) + x[0])
def once(k, t):
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(list(k), list(k.values()))(t)
def unit(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)
def between(a, b): # 从 a 转到 b
    a, b = unit(np.broadcast_to(a, b.shape)), unit(b); return unit(np.concatenate([np.cross(a, b), 1 + (a * b).sum(1, keepdims=True)], 1))

def acted(title, seconds, make, loop=False, pace=0.0, fps=30):
    """make(t) 返回一个字典，角度都是度：hip 胯的位移，lean、yaw、roll 是胯的前倾、左右扭、左右斜；
    bend、twist、tip 是上身比胯多出来的；look 是头最后低多少，turn、cant 是头最后左右转、左右歪多少；foot_L、foot_R 是 (脚踝比站着时挪了多少, 脚尖往下压多少, 脚尖往外撇多少)；
    arm_L、arm_R 是 (上臂往前摆, 往外张, 肘弯, 小臂往里收)；wrist 是右手腕再往上翘多少。"""
    N = round(seconds * fps) + 1; t = np.linspace(0, 1, N); m = make(t); one = np.ones(N); g = lambda k: np.broadcast_to(np.asarray(m.get(k, 0), float), N); L = {}
    L['hips'] = mul(spin([0, 1, 0], d2(g('yaw'))), mul(spin([0, 0, 1], d2(g('roll'))), spin([1, 0, 0], -d2(g('lean')))))
    for b, k in (('spine', .45), ('chest', .55)): L[b] = mul(spin([0, 1, 0], d2(g('twist') * k)), mul(spin([0, 0, 1], d2(g('tip') * k)), spin([1, 0, 0], -d2(g('bend') * k))))
    up = mul(mul(L['hips'], L['spine']), L['chest']); L['head'] = mul(inv(up), mul(spin([0, 1, 0], d2(g('turn'))), mul(spin([0, 0, 1], d2(g('cant'))), spin([1, 0, 0], -d2(g('look'))))))
    move = np.broadcast_to(np.asarray(m['hip'], float), (N, 3)).copy(); hip = rest['hips'] + move; far = 0
    for s, k in SIDE:
        at, dip, out_ = m['foot' + s]; ankle = np.array(ANK) * [-k, 1, 1] + at; side = np.array([-k, 1, 1]); th, ca = THIGH * side, CALF * side
        a = hip + turn(L['hips'], np.array(HIP) * side - rest['hips']); to = ankle - a; D_ = np.linalg.norm(to, axis=1); A_, B_ = np.linalg.norm(th), np.linalg.norm(ca); far = max(far, float(D_.max() / (A_ + B_))); D = np.clip(D_, 0, (A_ + B_) * .9985); n = unit(to)
        along = (A_ ** 2 - B_ ** 2 + D ** 2) / (2 * D); fwd = turn(L['hips'], np.array([.12 * k, 0, -1.])); fwd = unit(fwd - (fwd * n).sum(1, keepdims=True) * n); knee = a + n * along[:, None] + fwd * np.sqrt(np.maximum(A_ ** 2 - along ** 2, 0))[:, None]
        # 先朝前立好再对准，腿才不会自己拧
        W = mul(between(turn(L['hips'], th), knee - a), L['hips']); L['leg' + s] = mul(inv(L['hips']), W); V = mul(between(turn(W, ca), a + n * D[:, None] - knee), W); L['shin' + s] = mul(inv(W), V)
        L['foot' + s] = mul(inv(V), mul(spin([0, 1, 0], -k * d2(np.broadcast_to(np.asarray(out_, float), N))), spin([1, 0, 0], -d2(np.broadcast_to(np.asarray(dip, float), N)))))
        sw, wide, elbow, inn = (np.broadcast_to(np.asarray(v, float), N) for v in m['arm' + s]); down = np.array([.6157 * k, -.7880, 0])
        # 上臂先放到贴身垂着，再绕肩膀前后摆；肘子的弯朝前，再往里收一点
        L['arm' + s] = mul(mul(spin([1, 0, 0], d2(sw)), spin([0, 0, 1], -k * d2(38 - wide))), spin(down, -k * d2(inn))); L['fore' + s] = spin(np.cross(down, [0, 0, -1]), d2(elbow)); L['hand' + s] = spin(np.cross(down, [0, 0, -1]), one * d2(8 + (g('wrist') if s == '_R' else 0)))
    print(f'{title:8} {seconds}s 腿伸到 {far:.3f} 步速 {pace:.2f}')
    for v in L.values():
        for i in range(1, N): v[i] *= 1 if v[i] @ v[i - 1] >= 0 else -1
    out[title] = {'seconds': seconds, 'loop': loop, 'frames': N, 'pace': round(pace, 3), 'land': 0.0, 'turns': np.round(np.stack([L[k] for k in names], 1).reshape(-1), 4).tolist(), 'hips': np.round(move, 4).reshape(-1).tolist()}

def planted(z, dip): # 脚掌踩在 z 处、脚跟抬起 dip 度时脚踝在哪
    a = d2(dip); y_, z_ = -BALL[1], -BALL[2]; return np.stack([z * 0, y_ * np.cos(a) + z_ * np.sin(a) - y_, z + z_ * np.cos(a) - y_ * np.sin(a) - z_], 1)
def step(u, duty, front, back, touch, off, air):
    """一条腿走一圈。u=0 着地，到 duty 离地，脚掌在地上匀速往后；air 是腾空时的 {时刻: (前后, 高, 脚尖下压)}。"""
    u = np.mod(u, 1); s = np.linspace(0, duty, 7); dip = np.interp(s / duty, [0, .22, .5, .72, 1], [touch, 0, 0, off * .35, off]); foot = planted(front + (back - front) * s / duty, np.maximum(dip, 0)); foot[:, 1] += np.maximum(-dip, 0) * .0012
    K = [{**{a: b for a, b in zip(s, foot[:, i])}, **{a: v[j] for a, v in air.items()}} for i, j in ((2, 0), (1, 1))]; ang = {**dict(zip(s, dip)), **{a: v[2] for a, v in air.items()}}
    y = loop_(K[1], u); return np.stack([u * 0, np.maximum(y, 0), loop_(K[0], u)], 1), loop_(ang, u)
wave = lambda t, ph=0.0, n=1: np.cos(2 * np.pi * (n * t - ph))

def jog(t):
    """节奏和全身配合的先后照真人跑步动捕量出来：CMU 动捕库（mocap.cs.cmu.edu，随便用）的 09_01、16_35、35_17。
    脚着地时身子还在往下沉，蹬地时最低，腾空时最高；对侧的肩先到，胯慢一点；撑着的那条腿一侧胯顶住、另一侧往下掉，胸往回斜。
    人小头大，从背后又隔着背包看，照原样的幅度看不出来，所以放大到两倍左右。"""
    duty = .19; air = {.30: (.325, .150, 74), .40: (.320, .260, 84), .52: (.215, .290, 78), .64: (.065, .235, 50), .76: (-.105, .155, 14), .89: (-.262, .078, -14)}
    L_, a = step(t, duty, -.225, .285, -10, 54, air); R_, b = step(t - .5, duty, -.225, .285, -10, 54, air); L_[:, 0] += .030; R_[:, 0] -= .030 # 两脚落点往中间靠
    arm = lambda ph: (-13 - 45 * wave(t, ph) + 5 * wave(t, 2 * ph + .10, 2), 11 + 7 * wave(t, ph + .04), 99 - 17 * wave(t, ph + .07) + 5 * wave(t, 2 * ph, 2), 17 - 11 * wave(t, ph + .03))
    return {'hip': np.stack([-.040 * wave(t, .13), -.052 - .050 * wave(t, .19, 2), -.012 + .012 * wave(t, .02, 2)], 1), 'lean': 10 + 3 * wave(t, .16, 2), 'yaw': -11 * wave(t, -.06), 'roll': -10 * wave(t, .13) - 2 * wave(t, .05, 3), 'bend': 8 + 4 * wave(t, .26, 2), 'twist': 34 * wave(t, -.09), 'tip': 21 * wave(t, .16),
        'look': 4 + 3.5 * wave(t, .34, 2), 'turn': 7 * wave(t, -.02), 'cant': 9 * wave(t, .22), 'foot_L': (L_, a, 4), 'foot_R': (R_, b, 4), 'arm_L': arm(-.11), 'arm_R': arm(.39)}
def tote(t): # 手里拿着东西跑：右胳膊也跟着肩膀甩，只是肘子伸开些，家伙朝前下方，不会甩到脸上
    return {**jog(t), 'arm_R': (-27 - 27 * wave(t, .39), 14 + 4 * wave(t, .43), 18 - 6 * wave(t, .47), 0)}
def stroll(t):
    duty = .60; air = {.68: (.215, .085, 42), .78: (.02, .080, 22), .90: (-.20, .045, -10)}
    L_, a = step(t, duty, -.205, .225, -14, 34, air); R_, b = step(t - .5, duty, -.205, .225, -14, 34, air); L_[:, 0] += .012; R_[:, 0] -= .012
    arm = lambda ph: (2 - 21 * wave(t, ph), 7, 24 - 9 * wave(t, ph + .05), 12 - 4 * wave(t, ph))
    return {'hip': np.stack([-.014 * wave(t, .28), -.022 - .010 * wave(t, .06, 2), t * 0], 1), 'lean': 2.5, 'yaw': -6 * wave(t), 'roll': -3 * wave(t, .24), 'bend': 2.5, 'twist': 12 * wave(t), 'tip': 3.5 * wave(t, .24), 'look': 2 + .8 * wave(t, .2, 2),
        'foot_L': (L_, a, 5), 'foot_R': (R_, b, 5), 'arm_L': arm(-.04), 'arm_R': arm(.46)}
still = lambda t, x, z: np.stack([t * 0 + x, t * 0, t * 0 + z], 1)
def breathe(t): # 重心慢慢从一条腿换到另一条，胸口起伏，胳膊松松地垂着
    s = np.sin(2 * np.pi * t); b = np.sin(4 * np.pi * t); return {'hip': np.stack([s * .013, -.014 + b * .0015, t * 0], 1), 'lean': 1 + .3 * b, 'roll': -1.6 * s, 'yaw': 2 * s, 'bend': 3 - 1.2 * b, 'twist': -3 * s, 'tip': 1.8 * s, 'look': 1 - .6 * b, 'turn': 5 * np.sin(2 * np.pi * t + .8),
        'foot_L': (still(t, -.012, -.022), 0, 9), 'foot_R': (still(t, .012, .026), 0, 11), 'arm_L': (3 + 1.5 * b, 9 + .8 * b, 19 + 2 * b, 16), 'arm_R': (0 + 1.5 * b, 9 + .8 * b, 22 + 2 * b, 16)}
def halt(t): # 急停：左脚往前蹬住，上身冲过去一点再收回来，右脚跟上
    k = lambda *v: once(dict(zip((0, .16, .34, .62, 1), v)), t); L_ = np.stack([k(0, 0, 0, -.005, -.012), k(.05, 0, 0, .012, 0), k(-.20, -.215, -.205, -.10, -.022)], 1); R_ = np.stack([k(0, 0, 0, .006, .012), k(.10, .045, .030, .030, 0), k(.24, .20, .15, .06, .026)], 1)
    return {'hip': np.stack([t * 0, k(-.03, -.085, -.075, -.03, -.014), k(.0, .035, .02, .0, 0)], 1), 'lean': k(4, -7, 5, 3, 1), 'yaw': k(-7, -8, -5, -1, 0), 'bend': k(5, 2, 13, 6, 3), 'twist': k(14, 9, -3, -2, 0), 'look': k(2, -2, 4, 2, 1),
        'foot_L': (L_, k(-12, 0, 0, 6, 0), 6), 'foot_R': (R_, k(40, 32, 26, 20, 0), 6), 'arm_L': (k(-46, -22, 20, 10, 3), k(8, 9, 9, 9, 9), k(84, 66, 52, 32, 19), 24), 'arm_R': (k(28, 34, 24, 8, 0), k(6, 9, 9, 9, 9), k(100, 80, 58, 34, 22), 26)}
def leap(t): # 蹲、蹬直、收腿。前 0.4 是蹲，之后离地
    k = lambda *v: once(dict(zip((0, .22, .42, .66, 1), v)), t); F_ = lambda dz, up, z: np.stack([t * 0, k(0, 0, .055, up * .5, up), k(dz, dz, dz + .02, dz + .07, z)], 1)
    return {'hip': np.stack([t * 0, k(-.014, -.150, .03, .035, .0), k(0, .035, -.02, 0, 0)], 1), 'lean': k(1, 22, 3, 2, 5), 'bend': k(3, 14, -4, -2, 5), 'look': k(1, 6, -6, -4, 4),
        'foot_L': (F_(-.022, .185, -.10), k(0, 0, 48, 50, 22), 5), 'foot_R': (F_(.026, .110, .16), k(0, 0, 48, 58, 46), 5), 'arm_L': (k(3, -48, 52, 58, 26), k(9, 12, 12, 15, 17), k(19, 38, 62, 74, 66), 20), 'arm_R': (k(0, -48, 48, 44, -14), k(9, 12, 12, 15, 18), k(22, 38, 62, 74, 62), 20)}
def aloft(t): # 腾空：一条腿在前一条在后，都收着，胳膊弯着保持平衡
    s = np.sin(2 * np.pi * t); return {'hip': still(t, 0, 0) + np.stack([t * 0, s * .003, t * 0], 1), 'lean': 5 + s, 'bend': 5, 'look': 4, 'foot_L': (np.stack([t * 0, .185 + .012 * s, t * 0 - .10], 1), 22 - 3 * s, 5), 'foot_R': (np.stack([t * 0, .110 - .012 * s, t * 0 + .16], 1), 46 + 3 * s, 5), 'arm_L': (26 + 4 * s, 17 + 2 * s, 66, 20), 'arm_R': (-14 - 4 * s, 18 + 2 * s, 62, 20)}
def settle(t): # 落地：脚先够到地，蹲下去卸力，胳膊往下一压再站起来
    k = lambda *v: once(dict(zip((0, .20, .40, .72, 1), v)), t)
    return {'hip': np.stack([t * 0, k(-.02, -.165, -.120, -.035, -.014), k(0, .04, .03, .008, 0)], 1), 'lean': k(6, 24, 17, 5, 1), 'bend': k(6, 15, 11, 5, 3), 'look': k(6, 12, 6, 2, 1), 'foot_L': (still(t, -.012, -.022) + np.stack([t * 0, k(.02, 0, 0, 0, 0), k(-.06, -.03, -.02, 0, 0)], 1), k(14, 0, 0, 0, 0), 9), 'foot_R': (still(t, .012, .026) + np.stack([t * 0, k(.03, 0, 0, 0, 0), k(.05, .02, .01, 0, 0)], 1), k(26, 6, 0, 0, 0), 11),
        'arm_L': (k(20, -26, -14, 6, 3), k(17, 17, 14, 10, 9), k(60, 42, 40, 26, 19), 18), 'arm_R': (k(4, -30, -16, 4, 0), k(18, 17, 14, 10, 9), k(60, 42, 40, 28, 22), 18)}
acted('breathe', 4.0, breathe, True); acted('stroll', .80, stroll, True, .43 / (.60 * .80)); acted('jog', .60, jog, True, .51 / (.19 * .60), 60); acted('tote', .60, tote, True, .51 / (.19 * .60), 60); acted('halt', .55, halt)
def rend(t): # 零号撕防护服：弓着背两手揪住胸口，猛地往两边扯开，仰头吼，再慢慢收回来
    k = lambda *v: once(dict(zip((0, .20, .44, .53, .74, 1), v)), t); arm = lambda x: (k(3, 34, 40, 22, 14, 3), k(10, 6, 10, 74, 66, 10), k(20, 122, 130, 46, 58, 20), k(12, 58, 62, -8, -4, 12))
    return {'hip': np.stack([t * 0, k(-.014, -.05, -.075, -.03, -.03, -.014), k(0, .02, .03, -.02, -.01, 0)], 1), 'lean': k(2, 10, 14, -6, -3, 2), 'bend': k(3, 18, 26, -22, -16, 3), 'look': k(2, 14, 24, -30, -24, 2), 'twist': k(0, 3, -3, 0, 0, 0) + 4 * np.sin(t * 60) * np.clip((t - .2) / .2, 0, 1) * (t < .46),
        'foot_L': (still(t, -.05, -.05), 0, 12), 'foot_R': (still(t, .05, .05), 0, 14), 'arm_L': arm(0), 'arm_R': arm(0)}
acted('rend', 2.4, rend); out['rend']['land'] = .5
acted('leap', .50, leap); acted('air', 1.2, aloft, True); acted('land', .60, settle)

import undead # 丧尸的动作
undead.add(UAL)

# ---- 拿工具干活。一下的头尾是同一个姿势，连着干时接得上；左手在游戏里再扶到工具上（actor_model.gd 的 _reach_tool）----
def begin(title, frame, hit): # 砍树搬自 Universal Animation Library 二，从收完斧子那一格起头，第 hit 格砍中
    c = out[title]; n = c['frames'] - 1; q = np.array(c['turns']).reshape(c['frames'], -1, 4); h = np.array(c['hips']).reshape(-1, 3); roll = lambda a: np.concatenate([np.roll(a[:-1], -frame, 0), a[frame:frame + 1]]); q, h = roll(q), roll(h)
    for i in range(1, len(q)): q[i] *= np.where((q[i] * q[i - 1]).sum(-1, keepdims=True) >= 0, 1, -1)
    c.update(turns=np.round(q, 4).reshape(-1).tolist(), hips=np.round(h, 4).reshape(-1).tolist(), loop=False, land=round(((hit - frame) % n) / n, 3))
begin('chop_tree', 12, 5)
def level(title, shaft, edge): # 原来的手腕把斧子竖着递出去，拧一拧：砍中时柄朝 shaft、刃朝 edge，抡起来时少拧一些
    c = out[title]; n = c['frames']; q = np.array(c['turns']).reshape(n, -1, 4); hit = round(c['land'] * (n - 1)); up = [0, 0, 0, 1.]
    for k in ('hips', 'spine', 'chest', 'arm_R', 'fore_R'): up = mul(up, q[hit, names.index(k)])
    z = unit(np.array(shaft, float)); e = np.array(edge, float); y = -unit(e - z * (e @ z)); want = np.stack([np.cross(y, z), y, z], 1)
    down = np.array([.6157, -.7880, 0]); zz = np.array([0, 0, -1.]); held = np.stack([np.cross(-down, zz), -down, zz], 1); from scipy.spatial.transform import Rotation as R
    wrist = R.from_quat(inv(up)) * R.from_matrix(want @ held.T); was = R.from_quat(q[:, names.index('hand_R')]); more = was[hit].inv() * wrist; t = np.linspace(0, 1, n); a = c['land']
    k = once({0: .85, a * .5: .45, a - .12: .6, a: 1, 1: .85}, t); new = (was * R.from_rotvec(more.as_rotvec()[None] * k[:, None])).as_quat(); print(title, '手腕拧了', round(np.degrees(more.magnitude())), '度')
    for i in range(1, n): new[i] *= 1 if new[i] @ new[i - 1] >= 0 else -1
    q[:, names.index('hand_R')] = new; c['turns'] = np.round(q, 4).reshape(-1).tolist()
level('chop_tree', (-.45, .05, -1), (-1, -.35, .3))
FEET = lambda t, wide=.05, long=.09: {'foot_L': (still(t, -wide, -long), 0, 10), 'foot_R': (still(t, wide, long), 0, 16)}
def mine(t): # 刨石头：抡过头顶，身子先往后仰，再连腰带膝盖一起砸下去，镐尖啃在石头上停一下，撬起来
    k = lambda *v: once(dict(zip((0, .22, .40, .56, .68, .84, 1), v + v[:1])), t)
    return {'hip': np.stack([t * 0, k(-.05, -.03, -.015, -.105, -.115, -.07), k(0, .02, .03, -.03, -.03, -.01)], 1), 'lean': k(8, -2, -7, 24, 25, 14), 'bend': k(10, -4, -14, 30, 32, 18), 'twist': k(4, 12, 14, -6, -7, 0), 'look': k(10, 2, -4, 22, 24, 16), **FEET(t),
        'arm_R': (k(46, 112, 158, 62, 54, 48), k(10, 14, 16, 8, 8, 9), k(62, 84, 92, 24, 26, 46), k(30, 24, 20, 32, 32, 30)), 'arm_L': (k(40, 100, 146, 60, 52, 44), k(10, 14, 16, 8, 8, 9), k(66, 88, 96, 24, 26, 48), 22)}
def pry(t): # 撬：先捅进缝里，再整个人往后坐着往下压，咔地一下松开
    k = lambda *v: once(dict(zip((0, .18, .34, .56, .70, 1), v + v[:1])), t)
    return {'hip': np.stack([t * 0, k(-.05, -.06, -.075, -.125, -.09), k(0, -.035, -.04, .05, .03)], 1), 'lean': k(12, 18, 20, 8, 8), 'bend': k(12, 18, 18, 8, 10), 'twist': k(8, -8, -10, 12, 10), 'tip': k(0, 0, 0, -5, -3), 'look': k(14, 18, 18, 14, 14), 'wrist': k(-22, -40, -40, -14, -18), **FEET(t, .055, .11),
        'arm_R': (k(18, 52, 56, 18, 16), k(6, 5, 5, 8, 7), k(52, 32, 30, 48, 52), 38), 'arm_L': (k(24, 58, 60, 24, 22), k(10, 9, 9, 14, 12), k(46, 24, 22, 40, 44), 20)}
def grind(t): # 端着机器抵上去：整个人往前压，手一直在抖，每一下往里送一截
    k = lambda *v: once(dict(zip((0, .5, 1), v + v[:1])), t); j = np.sin(2 * np.pi * t * 9); h = np.cos(2 * np.pi * t * 7)
    return {'hip': np.stack([.003 * j, -.075 + .003 * h, k(-.01, -.05)], 1), 'lean': k(13, 19) + .5 * j, 'bend': k(13, 17) + .8 * h, 'twist': k(15, 7), 'look': k(20, 23) + 1.2 * j, 'wrist': -14, **FEET(t, .06, .11),
        'arm_R': (k(-22, -4) + 1.4 * j, 15 + h, k(52, 44) + 2.0 * h, 8), 'arm_L': (k(30, 40), 14, 50, 24)}
acted('mine', 1.1, mine); acted('pry', 1.0, pry); acted('grind', .8, grind)
for a, b in (('mine', .56), ('pry', .56), ('grind', .5)): out[a]['land'] = b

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
