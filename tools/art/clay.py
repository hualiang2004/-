"""捏人用的工具：形状写成距离场，自动减面、铺贴图、画笔触、算法线和骨骼权重。

坐标直接用游戏里的：Y 朝上，正面朝 -Z，人的左边是 -X，单位米。
一个人由几块“泥”（Part）组成，每块有自己的形状、颜色和骨骼。细节都画进贴图和法线图，模型本身面数很少。
需要 numpy、scipy、scikit-image 和 bpy。
"""
import json, math
import numpy as np
from scipy import ndimage
from skimage import measure

F = np.float32


# ---- 形状。p 是 N×3 的点，返回每个点离表面多远，里面是负的 ----

def vec(*v): return np.array(v, F)

def ball(p, c, r):
    """r 可以是一个数，也可以是三个方向的半径。"""
    q = p - vec(*c); r = np.broadcast_to(np.asarray(r, F), 3)
    if r[0] == r[1] == r[2]: return np.linalg.norm(q, axis=1) - r[0]
    k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)

def limb(p, a, b, ra, rb, squash=None):
    """两头粗细不同的胶囊。squash 是 x、z 方向压扁的倍数。"""
    a, b = vec(*a), vec(*b); q = p - a; d = b - a
    t = np.clip(q @ d / (d @ d), 0, 1); w = q - t[:, None] * d
    if squash is not None: w = w / vec(squash[0], 1, squash[1])
    return np.linalg.norm(w, axis=1) - (ra + (rb - ra) * t)

def box(p, c, half, r=.01, turn=None):
    q = p - vec(*c)
    if turn is not None: q = q @ np.asarray(turn, F)
    q = np.abs(q) - (vec(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r

def rod(p, a, b, r, bevel=.004):
    """平头圆柱。"""
    a, b = vec(*a), vec(*b); d = b - a; L = np.linalg.norm(d); d = d / L
    t = (p - a) @ d; w = np.linalg.norm(p - a - t[:, None] * d, axis=1)
    x = w - r + bevel; y = np.abs(t - L / 2) - L / 2 + bevel
    return np.hypot(np.maximum(x, 0), np.maximum(y, 0)) + np.minimum(np.maximum(x, y), 0) - bevel

def path(p, pts, radii, flat=1.0, out=(0, 0, 0)):
    """沿折线走的带子，朝着 out（带子绕着的中心）压扁 flat 倍。返回 (距离, 横向位置 -1 到 1, 沿线位置 0 到 1)。"""
    pts = np.asarray(pts, F); radii = np.asarray(radii, F); n = len(pts) - 1; aim = np.gradient(pts, axis=0)
    best = np.full(len(p), 9, F); side = np.zeros(len(p), F); along = np.zeros(len(p), F)
    for i in range(n):
        a = pts[i]; d = pts[i + 1] - a; q = p - a; t = np.clip(q @ d / max(d @ d, 1e-9), 0, 1); at = a + t[:, None] * d; w = p - at
        # 截面的方向沿线慢慢转，接头处才不会有棱
        u = aim[i] + t[:, None] * (aim[i + 1] - aim[i]); u = u / np.linalg.norm(u, axis=1, keepdims=True); o = at - vec(*out); o = o - (o * u).sum(1)[:, None] * u; o /= np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-6)
        wo = (w * o).sum(1); wc = (w * np.cross(u, o)).sum(1); wu = (w * u).sum(1); r = radii[i] + (radii[i + 1] - radii[i]) * t
        e = np.sqrt(wc ** 2 + (wo / flat) ** 2 + wu ** 2) - r; e = np.where(e > 0, e, e * flat)
        m = e < best; best = np.where(m, e, best); side = np.where(m, wc / np.maximum(r, 1e-4), side); along = np.where(m, (i + t) / n, along)
    return best, side, along

def ring(p, c, r, thick, tilt=0.0, sq=1.0, tall=1.0):
    """套在竖直方向上的圈，sq 是前后比左右扁多少，tall 是圈的截面高度倍数。"""
    q = p - vec(*c); y = q[:, 1] - q[:, 2] * tilt; h = np.hypot(q[:, 0], q[:, 2] / sq)
    return np.hypot(h - r, y / tall) - thick

def join(a, b, k=.02):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)

def carve(a, b, k=.01): return -join(-a, b, k)

def mirror(p):
    q = p.copy(); q[:, 0] = -np.abs(q[:, 0]); return q

_G = np.random.default_rng(7).random((64, 64, 64)).astype(F)
def noise(p, f):
    """0 到 1 的平滑噪声，f 可以三个方向不一样。"""
    q = p * np.asarray(f, F); i = np.floor(q); q = q - i; q = i + q * q * (3 - 2 * q)
    return ndimage.map_coordinates(_G, (q % 64).T, order=1, mode='grid-wrap')

def fbm(p, f): return noise(p, f) * .55 + noise(p + 3.1, np.asarray(f) * 2.1) * .3 + noise(p + 7.7, np.asarray(f) * 4.3) * .15

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], F)

def mix(a, b, t): return a + (b - a) * (t[:, None] if np.ndim(t) else t)


# ---- 一块泥 ----

class Part:
    """shape(p) 是形状；paint(p, n, bump) 返回颜色 N×3；tris 是最多多少面；skin(p) 返回 {骨头名: 权重}；
    texel 越大分到的贴图越多；twin 为真时只捏人的左边一只，右边照着翻过去，共用贴图；
    loose 是会被防具换下来的，被它挡住的地方照样留着面。"""
    def __init__(s, name, shape, low, high, tris, paint, skin, texel=1.0, twin=False, res=.004, rough=.8, focus=None, edge=1.0, loose=False):
        s.name, s.shape, s.low, s.high, s.tris, s.paint, s.skin = name, shape, np.array(low, F), np.array(high, F), tris, paint, skin
        s.texel, s.twin, s.res, s.rough, s.focus, s.edge, s.loose = texel, twin, res, rough, focus, edge, loose

    def near(s, p, far=.12):
        """离得远的点不细算。"""
        out = np.full(len(p), far, F); q = p
        if s.twin: q = p.copy(); q[:, 0] = -np.abs(q[:, 0])
        m = ((q > s.low - far) & (q < s.high + far)).all(1)
        if m.any(): out[m] = np.minimum(s.shape(q[m]), far)
        return out

def _grid(part):
    ax = [np.arange(part.low[i], part.high[i] + part.res, part.res, dtype=F) for i in range(3)]
    X = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    d = np.concatenate([part.shape(c) for c in np.array_split(X, max(1, len(X) // 400000))]).reshape([len(a) for a in ax])
    v, f, _, _ = measure.marching_cubes(d, 0, spacing=(part.res,) * 3, gradient_direction='ascent')
    return v + part.low, f[:, ::-1]

def _reduce(part):
    import bpy
    v, f = _grid(part); me = bpy.data.meshes.new(part.name); me.from_pydata(v.tolist(), [], f.tolist())
    o = bpy.data.objects.new(part.name, me); bpy.context.collection.objects.link(o)
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, part.tris / len(f)); m.use_collapse_triangulate = True
    new = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    new.name = part.name; o = bpy.data.objects.new(part.name, new); bpy.context.collection.objects.link(o)
    # 顶点拉回到真正的表面上
    c = np.array([x.co for x in new.vertices], F)
    for _ in range(3): d, n = part.shape(c), slope(part.shape, c); c -= (d * .9)[:, None] * n
    for x, y in zip(new.vertices, c): x.co = y.tolist()
    new.update(); return o

def _area(a, b): return a[0] * b[1] - a[1] * b[0]

def slope(f, p, e=.0025):
    g = np.stack([f(p + vec(*d)) - f(p - vec(*d)) for d in ((e, 0, 0), (0, e, 0), (0, 0, e))], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)


def _drop_hidden(o, part, others):
    import bmesh
    me = o.data; c = np.array([v.co for v in me.vertices], F); n = np.array([v.normal for v in me.vertices], F)
    def hidden(p):
        # 一边一只的，两边都看不见才算
        d = np.min([q.near(p) for q in others], 0)
        return (np.maximum(d, np.min([q.near(p * vec(-1, 1, 1)) for q in others], 0)) if part.twin else d) < -.005
    deep = hidden(c + n * .003)
    # 长条的面光看角不够，中间和三条边上也要看
    fn = np.array([f.normal for f in me.polygons], F); t = c[np.array([list(f.vertices) for f in me.polygons])]
    mid = np.all([hidden(np.einsum('i,nij->nj', vec(*w), t) + fn * .003) for w in ((1/3, 1/3, 1/3), (.5, .5, 0), (.5, 0, .5), (0, .5, .5), (.25, .75, 0), (.75, .25, 0), (.25, 0, .75), (.75, 0, .25), (0, .25, .75), (0, .75, .25))], 0)
    gone = [f.index for f in me.polygons if mid[f.index] and all(deep[v] for v in f.vertices)]
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in gone], context='FACES'); bm.to_mesh(me); bm.free()

def _zoom(me, uv, focus):
    """按 focus(面中心) 的平均值放大每一片展开的贴图。"""
    root = {}
    def find(x):
        while root.setdefault(x, x) != x: root[x] = root[root[x]]; x = root[x]
        return x
    keys = [[(me.loops[l].vertex_index, *np.round(uv[l], 4)) for l in f.loop_indices] for f in me.polygons]
    for k in keys: root[find(k[1])] = find(k[0]); root[find(k[2])] = find(k[0])
    group = {}
    for f, k in zip(me.polygons, keys): group.setdefault(find(k[0]), []).append(f)
    for fs in group.values():
        w = np.array([f.area for f in fs]); z = float((focus(np.array([f.center for f in fs], F)) * w).sum() / w.sum())
        for f in fs: uv[list(f.loop_indices)] *= z


# ---- 整个人 ----

def build(parts, size, out, bones, around=()):
    """捏好、铺贴图、画，写出 <out>.json、<out>.png、<out>_n.png。around 是穿着它的身体，只用来挡住和压暗，不输出。"""
    import bpy
    from PIL import Image
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = [_reduce(p) for p in parts]
    for i, o in enumerate(objs): _drop_hidden(o, parts[i], [q for j, q in enumerate(parts) if j != i and not q.loose] + list(around))
    for o in objs: assert o.data.polygons, o.name + " 整块都看不见"
    for o, part in zip(objs, parts):
        bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons)); o.data.uv_layers.new(name='UV')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.35, island_margin=0.0, area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
        uv = np.zeros(len(o.data.loops) * 2, F); o.data.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
        # 贴图大小按真实面积分，要紧的地方多给一点
        me = o.data; area = sum(p.area for p in me.polygons); a = 0
        for p in me.polygons: q = uv[list(p.loop_indices)]; a += abs(_area(q[1] - q[0], q[2] - q[0])) / 2
        uv *= math.sqrt(area / a) * part.texel
        if part.focus is not None: _zoom(me, uv, part.focus)
        me.uv_layers[0].data.foreach_set('uv', uv.ravel())
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    counts = [len(o.data.polygons) for o in objs]
    ids = [i for i, n in enumerate(counts) for _ in range(n)]
    bpy.ops.object.join(); o = bpy.context.object; me = o.data
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=3.0 / size, shape_method="CONCAVE"); bpy.ops.object.mode_set(mode='OBJECT')
    me.calc_tangents(uvmap=me.uv_layers[0].name)
    n = len(me.loops); co = np.array([v.co for v in me.vertices], F); lv = np.array([l.vertex_index for l in me.loops])
    P = co[lv]; N = np.array([l.normal for l in me.loops], F); T = np.array([l.tangent for l in me.loops], F); S = np.array([l.bitangent_sign for l in me.loops], F)
    UV = np.zeros(n * 2, F); me.uv_layers[0].data.foreach_get('uv', UV); UV = UV.reshape(-1, 2)
    tri = np.array([list(p.loop_indices) for p in me.polygons]); ids = np.array(ids)
    col, nor = _bake(parts, size, P, N, T, S, UV, tri, ids, around)
    Image.fromarray((np.clip(col, 0, 1) * 255 + .5).astype('uint8')).save(out + '.png')
    Image.fromarray((np.clip(nor * .5 + .5, 0, 1) * 255 + .5).astype('uint8')).save(out + '_n.png')
    # 相同的角合成一个顶点；一边一只的翻一份到右边
    V = {k: [] for k in ('p', 'n', 't', 'uv', 'b', 'w')}; idx = []; known = {}; names = list(bones)
    W = {}
    for i, part in enumerate(parts):
        ls = np.unique(tri[ids == i]); sk = part.skin(P[ls]); M = np.stack([np.broadcast_to(np.asarray(sk.get(b, 0), F), len(ls)) for b in names], 1)
        for l, row in zip(ls, M):
            top = np.argsort(-row)[:4]; w = row[top] / row[top].sum(); W[int(l)] = (top.tolist(), w.tolist())
    def corner(l, flip):
        key = (tuple(np.round(P[l], 5)), tuple(np.round(N[l], 2)), tuple(np.round(UV[l], 5)), float(S[l]), flip)
        if key not in known:
            known[key] = len(V['p']); m = np.array([-1, 1, 1], F) if flip else np.ones(3, F); b, w = W[int(l)]
            if flip: b = [names.index(_other(names[x])) for x in b]
            V['p'].append((P[l] * m).round(5).tolist()); V['n'].append((N[l] * m).round(4).tolist())
            V['t'].append((T[l] * m).round(4).tolist() + [float(-S[l] if flip else S[l])]); V['uv'].append([round(float(UV[l][0]), 5), round(1 - float(UV[l][1]), 5)])
            V['b'].append(b); V['w'].append([round(float(x), 4) for x in w])
        return known[key]
    lumps = {}
    for t, i in zip(tri, ids):
        start = len(idx); idx += [corner(int(l), False) for l in t][::-1]
        if parts[i].twin: idx += [corner(int(l), True) for l in t]
        lumps.setdefault(parts[i].name, []).extend(idx[start:])
    json.dump({**V, 'i': idx, 'parts': lumps, 'bones': [[b, *bones[b]] for b in names]}, open(out + '.json', 'w'))
    print('PERSON', out, len(idx) // 3, '面', len(V['p']), '顶点', {p.name: c * (2 if p.twin else 1) for p, c in zip(parts, counts)})

def _other(b): return b[:-1] + {'L': 'R', 'R': 'L'}[b[-1]] if b[-2:] in ('_L', '_R') else b

def _bake(parts, size, P, N, T, S, UV, tri, ids, around=()):
    H = np.full((size, size), -1); pos = np.zeros((size, size, 3), F); nn = pos.copy(); tt = pos.copy(); ss = np.zeros((size, size), F)
    for k, t in enumerate(tri):
        q = UV[t] * size - .5; lo = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 2, size)
        if (hi <= lo).any(): continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); d = _area(q[1] - q[0], q[2] - q[0])
        if abs(d) < 1e-9: continue
        g = np.stack([x, y], -1) - q[0]; b = (g[..., 0] * (q[2] - q[0])[1] - g[..., 1] * (q[2] - q[0])[0]) / d; c = (-(g[..., 0] * (q[1] - q[0])[1]) + g[..., 1] * (q[1] - q[0])[0]) / d
        a = 1 - b - c; m = (a > -.02) & (b > -.02) & (c > -.02); X, Y = x[m], y[m]; w = np.stack([a[m], b[m], c[m]], 1).astype(F)
        H[Y, X] = ids[k]; pos[Y, X] = w @ P[t]; nn[Y, X] = w @ N[t]; tt[Y, X] = w @ T[t]; ss[Y, X] = S[t[0]]
    col = np.zeros((size, size, 4), F); nor = np.zeros((size, size, 3), F); nor[..., 2] = 1
    whole = lambda p: np.min([q.near(p) for q in [*parts, *around]], 0)
    for i, part in enumerate(parts):
        yy, xx = np.nonzero(H == i)
        for c in np.array_split(np.arange(len(yy)), max(1, len(yy) // 60000)):
            Y, X = yy[c], xx[c]; p = pos[Y, X]; n = nn[Y, X]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
            q = p.copy()
            for _ in range(5): q -= np.clip(part.shape(q), -.012, .012)[:, None] * n * .8
            g = slope(part.shape, q, .0018); g = g + n * np.maximum(0, .5 - (g * n).sum(1))[:, None] * 1.4; g /= np.linalg.norm(g, axis=1, keepdims=True)
            e = .007; bend = sum(part.shape(q + s * e * vec(*a)) for s in (-1, 1) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1))) / 6 / e - part.shape(q) / e; bend = bend * part.edge
            ao = np.zeros(len(q), F)
            for h, w in ((.008, .9), (.02, .65), (.045, .4), (.09, .22)): ao += np.clip(1 - whole(q + g * h) / h, 0, 1.3) * w
            open_ = np.clip(1 - ao * .62, 0, 1); a = part.paint(q, g, bend)
            rough = np.full(len(q), part.rough, F)
            if a.shape[1] == 4: rough, a = a[:, 3], a[:, :3]
            # 手绘的感觉：大笔触深浅、棱上提亮偏暖、凹处偏冷变深、朝上的面亮一点
            a = a * (.86 + .28 * fbm(q, (22, 34, 22)))[:, None]
            a = a * (1 + .20 * (fbm(q + 5, (70, 45, 70)) - .5))[:, None]
            a = a * (1 + .13 * g[:, 1])[:, None]
            a = mix(a, a * 1.35 + .03, np.clip(bend * 1.5 - .12, 0, .75)); a = mix(a, a * vec(.55, .50, .62), np.clip(-bend * 1.9 - .05, 0, .85))
            a = mix(a * vec(.42, .38, .46), a, open_ ** .9)
            t = tt[Y, X]; t = t - (t * n).sum(1)[:, None] * n; t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6); b = np.cross(n, t) * ss[Y, X][:, None]
            col[Y, X, :3] = a; col[Y, X, 3] = rough; nor[Y, X] = np.stack([(g * t).sum(1), (g * b).sum(1), (g * n).sum(1)], 1)
    idx = ndimage.distance_transform_edt(H < 0, return_distances=False, return_indices=True)
    return col[idx[0], idx[1]][::-1], nor[idx[0], idx[1]][::-1]
