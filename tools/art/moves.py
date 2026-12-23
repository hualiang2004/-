"""动作。把 KayKit 角色包（CC0，Kay Lousberg，github.com/KayKit-Game-Assets）的动作搬到 people.py 的骨骼上：
python moves.py <Skeleton_Minion.glb> <输出目录>，得到 moves.json，再由 tools/bake_people.gd 转成 assets/people/moves.res。
每个动作每秒 30 格，每格 16 块骨头的转动（相对上一级，四元数）和胯的位移。"""
import json, struct, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0]); GLB, OUT = sys.argv[1], sys.argv[2] + '/'; sys.argv = ['people', OUT, '-']
import numpy as np
from people import A, ANK, BONES, HIP, KNE

# 名字：[原来的动作, 循环吗, 打中的时刻（秒）]
CLIPS = {'idle': ['Idle', True], 'walk': ['Walking_A', True], 'run': ['Running_A', True], 'back': ['Walking_Backwards', True],
    'chop': ['1H_Melee_Attack_Chop', False, 0.64], 'slash': ['1H_Melee_Attack_Slice_Diagonal', False, 0.42], 'sweep': ['1H_Melee_Attack_Slice_Horizontal', False, 0.27],
    'heavy': ['2H_Melee_Attack_Chop', False, 0.82], 'reap': ['2H_Melee_Attack_Slice', False, 0.42], 'stab': ['2H_Melee_Attack_Stab', False, 0.44], 'punch': ['Unarmed_Melee_Attack_Punch_A', False, 0.45],
    'hit': ['Hit_A', False], 'hit_b': ['Hit_B', False], 'aim': ['2H_Ranged_Aiming', True], 'sit': ['Sit_Chair_Idle', True], 'lie': ['Lie_Idle', True],
    'die': ['Death_A', False], 'die_b': ['Death_B', False], 'shamble': ['Walking_D_Skeletons', True], 'two': ['2H_Melee_Idle', True]}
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
json.dump(out, open(OUT + 'moves.json', 'w'))
