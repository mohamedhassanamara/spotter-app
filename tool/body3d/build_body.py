"""Builds the app's 3D body from the MakeHuman base mesh (CC0; see LICENSES.md).

  python tool/body3d/build_body.py <makehuman-data-dir> <out.bin> [preview.png]

What it does, in order: applies a lean, trained shape; skins the mesh to a small skeleton; lowers the arms; paints the
app's 20 muscles on it (limb coordinates on arms and legs, seed lines on the torso); cuts triangles exactly where two muscles meet
so every triangle belongs to one muscle; swells each muscle and carves the groove between neighbours; replaces the face with a plain
mannequin head and thins out hands and feet. The file format is described in lib/core/three/mesh.dart.
"""
import json, math, struct, sys
import numpy as np
import fast_simplification

D, OUT = sys.argv[1], sys.argv[2]
MUSCLES = ['biceps', 'triceps', 'forearms', 'quadriceps', 'hamstrings', 'glutes', 'calves', 'adductors', 'abductors', 'abdominals',
           'obliques', 'front_delt', 'middle_delt', 'rear_delt', 'upper_chest', 'lower_chest', 'lats', 'upper_back', 'traps', 'lower_back']
NEUTRAL, STRUCT = 20, 21
ID = {m: i for i, m in enumerate(MUSCLES)}

# ---- mesh and shape ----
V, F, g = [], [], None
for l in open(D + '/base.obj'):
    if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
    elif l.startswith('g '): g = l.split()[1]
    elif l.startswith('f ') and g == 'body': F.append([int(x.split('/')[0]) - 1 for x in l.split()[1:]])
V = np.array(V)
def target(name, w):
    for l in open(f'{D}/{name}.target'):
        if l.startswith('#') or not l.strip(): continue
        p = l.split(); V[int(p[0])] += w * np.array([float(x) for x in p[1:4]])
for r in ('caucasian', 'african', 'asian'): target(r + '-male-young', 1 / 3)
# Lean and athletic: a trained person, not a bodybuilder.
target('universal-male-young-maxmuscle-averageweight', 0.18)
target('universal-male-young-maxmuscle-minweight', 0.52)
target('male-young-maxmuscle-averageweight-idealproportions', 1.0)

# ---- skeleton: a dozen and a half bones ----
sk = json.load(open(D + '/default.mhskel'))
J = {k: V[v].mean(0) for k, v in sk['joints'].items()}
def head(b): return J[sk['bones'][b]['head']]
def tail(b): return J[sk['bones'][b]['tail']]
BONES = ['pelvis', 'spine', 'chest', 'neck', 'head'] + [f'{n}.{s}' for s in 'LR' for n in ('clavicle', 'upperarm', 'forearm', 'hand', 'thigh', 'shin', 'foot')]
PARENT = {'pelvis': None, 'spine': 'pelvis', 'chest': 'spine', 'neck': 'chest', 'head': 'neck'}
JOINT = {'pelvis': head('root') * [0, 1, 0] + [0, 0.1, -0.1], 'spine': head('spine04'), 'chest': head('spine02'), 'neck': head('neck01'), 'head': head('head')}
for s in 'LR':
    PARENT.update({f'clavicle.{s}': 'chest', f'upperarm.{s}': f'clavicle.{s}', f'forearm.{s}': f'upperarm.{s}', f'hand.{s}': f'forearm.{s}',
                   f'thigh.{s}': 'pelvis', f'shin.{s}': f'thigh.{s}', f'foot.{s}': f'shin.{s}'})
    JOINT.update({f'clavicle.{s}': head(f'clavicle.{s}'), f'upperarm.{s}': head(f'upperarm01.{s}'), f'forearm.{s}': head(f'lowerarm01.{s}'),
                  f'hand.{s}': head(f'wrist.{s}'), f'thigh.{s}': head(f'upperleg01.{s}'), f'shin.{s}': head(f'lowerleg01.{s}'), f'foot.{s}': head(f'foot.{s}')})
def reduced(b):
    s = b[-1] if b[-2:] in ('.L', '.R') else ''
    n = b.split('.')[0]
    if n in ('root', 'spine05', 'pelvis'): return 'pelvis'
    if n in ('spine04', 'spine03'): return 'spine'
    if n in ('spine02', 'spine01', 'breast'): return 'chest'
    if n.startswith('neck'): return 'neck'
    if n in ('clavicle', 'shoulder01'): return f'clavicle.{s}'
    for a, c in (('upperarm', 'upperarm'), ('lowerarm', 'forearm'), ('wrist', 'hand'), ('metacarpal', 'hand'), ('finger', 'hand'),
                 ('upperleg', 'thigh'), ('lowerleg', 'shin'), ('foot', 'foot'), ('toe', 'foot')):
        if n.startswith(a): return f'{c}.{s}'
    return 'head'
BI = {b: i for i, b in enumerate(BONES)}
RAW = json.load(open(D + '/default_weights.mhw'))['weights']
W = np.zeros((len(V), len(BONES)))
for b, rows in RAW.items():
    for i, w in rows: W[i, BI[reduced(b)]] += w
W[W.sum(1) == 0, BI['pelvis']] = 1
W /= W.sum(1, keepdims=True)

# ---- the hands close round a bar ----
def turn(axis, deg):
    a = np.asarray(axis, float); a = a / np.linalg.norm(a); t = math.radians(deg)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + math.sin(t) * K + (1 - math.cos(t)) * K @ K
unit = lambda a: a / np.linalg.norm(a)
GRIP = {}   # per side: the middle of the bar in the hand, the way it runs (to the thumb), the way the palm looks
V0 = V.copy()
for s, sg in (('L', 1), ('R', -1)):
    k = lambda f, j: head(f'finger{f}-{j}.{s}')
    fdir = unit(np.mean([tail(f'finger{f}-3.{s}') - k(f, 1) for f in (2, 3, 4, 5)], 0))
    across = unit(k(2, 1) - k(5, 1)); across = unit(across - fdir * (across @ fdir))
    palm = unit(np.cross(across, fdir)); palm = palm if palm[0] * sg < 0 else -palm
    hinge = unit(np.cross(fdir, palm))
    chains = []
    for f in (2, 3, 4, 5): chains.append((f, [turn(hinge, a) for a in (62, 88, 55)]))
    # The thumb comes round from the other side and lies on the fingers.
    d1, d2, d3 = (unit(tail(f'finger1-{j}.{s}') - k(1, j)) for j in (1, 2, 3))
    def to(a, b):
        c = np.cross(a, b); n = np.linalg.norm(c); return turn(c, math.degrees(math.atan2(n, a @ b)))
    t1, t2, t3 = unit(palm * .52 + fdir * .80 + across * .12), unit(palm * .34 + fdir * .92 - across * .22), unit(-palm * .10 + fdir * .92 - across * .38)
    r1 = to(d1, t1); r2 = to(r1 @ d2, t2) @ r1; r3 = to(r2 @ d3, t3) @ r2
    chains.append((1, None))
    for f, rs in chains:
        if rs is None: G = [r1, r2, r3]
        else: G = [rs[0], rs[1] @ rs[0], rs[2] @ rs[1] @ rs[0]]
        at = k(f, 1)
        for j in (1, 2, 3):
            b = f'finger{f}-{j}.{s}'; o = k(f, j)
            for i, w in RAW[b]: V[i] += w * (G[j - 1] @ (V0[i] - o) + at - V0[i])
            at = at + G[j - 1] @ (tail(b) - o)
    GRIP[s] = (np.mean([k(f, 1) for f in (2, 3, 4, 5)], 0) + palm * .24 + fdir * .10, across, palm)

# ---- used vertices, triangles ----
T = np.array([t for f in F for t in ([f[:3], [f[0], f[2], f[3]]] if len(f) == 4 else [f])])
def compact(V, W, T):
    u, inv = np.unique(T, return_inverse=True)
    return V[u], W[u], inv.reshape(-1, 3)
V, W, T = compact(V, W, T)

def rot(axis, deg):
    a = np.asarray(axis, float); a /= np.linalg.norm(a); t = math.radians(deg)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + math.sin(t) * K + (1 - math.cos(t)) * K @ K
def between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); s = np.linalg.norm(c)
    return np.eye(3) if s < 1e-9 else rot(c, math.degrees(math.atan2(s, a @ b)))

def smooth(V, T, ids, it, lam=0.5):
    """Laplacian smoothing of [ids]."""
    n = len(V); e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]])
    deg = np.bincount(e[:, 0], minlength=n)[:, None]
    m = np.zeros(n, bool); m[ids] = True
    for _ in range(it):
        s = np.zeros_like(V); np.add.at(s, e[:, 0], V[e[:, 1]]); V = np.where(m[:, None], V + lam * (s / np.maximum(deg, 1) - V), V)
    return V

# ---- muscle painting, in the bind pose ----
def limb(P, a, b, front=np.array([0, 0, 1.0]), side=1):
    """Along the bone (0 to 1) and the angle round it: 0 front, 90 outside, 180 back, -90 inside."""
    d = b - a; L = np.linalg.norm(d); d = d / L
    f = front - d * (front @ d); f /= np.linalg.norm(f); o = np.cross(f, d) * side
    if o @ np.array([side, 0.35, 0]) < 0: o = -o
    q = P - a
    return q @ d / L, np.degrees(np.arctan2(q @ o, q @ f)), np.linalg.norm(q - np.outer(q @ d, d), axis=1)
def seg(P, a, b):
    a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((P - a) @ d) / max(d @ d, 1e-9), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1)
FRONT = [('upper_chest', (0.2, 5.75), (1.35, 5.62), 0.08), ('lower_chest', (0.35, 4.78), (1.55, 5.02), 0.18), ('abdominals', (0.05, 1.2), (0.05, 3.9), 0.42),
         ('abdominals', (0.40, 1.9), (0.42, 3.95), 0.14), ('obliques', (1.35, 1.75), (1.5, 3.5), 0.16), ('obliques', (1.75, 3.9), (1.85, 4.2), -0.05),
         ('traps', (0.95, 6.32), (1.4, 6.22), 0.02), ('neutral', (0, 6.75), (0.6, 6.7), 0.2), ('neutral', (0, 6.2), (0.25, 6.15), 0.0), ('abductors', (1.62, 1.35), (1.75, 0.75), 0.05),
         ('neutral', (0.0, 0.5), (0.75, 1.0), 0.12)]
BACK = [('traps', (0, 6.5), (0, 4.1), 0.18), ('traps', (0.2, 6.1), (1.55, 6.12), 0.10), ('traps', (0.25, 5.5), (0.5, 5.6), 0.1), ('upper_back', (0.85, 5.0), (1.75, 5.05), 0.16),
        ('upper_back', (0.75, 4.55), (0.9, 5.3), 0.02), ('lats', (1.75, 4.25), (1.15, 2.9), 0.28), ('lats', (0.75, 3.7), (0.8, 3.0), 0.02), ('lower_back', (0.3, 3.1), (0.33, 1.75), 0.16),
        ('glutes', (0.75, 0.55), (0.95, 0.85), 0.38), ('abductors', (1.45, 1.5), (1.75, 1.15), 0.12), ('neutral', (0, 7.2), (0.5, 7.0), 0.2)]
def torso_label(P, back):
    q = np.stack([np.abs(P[:, 0]), P[:, 1]], 1); S = BACK if back else FRONT
    dist = np.stack([seg(q, a, b) - r for _, a, b, r in S], 1)
    return np.array([ID.get(n, NEUTRAL) for n, *_ in S])[dist.argmin(1)]
spine_z = lambda y: np.interp(y, [0, 1.2, 2.6, 4.6, 6.2, 7.2], [0.05, 0.0, 0.1, 0.05, -0.02, 0.1])
def label(P, w):
    out = np.where(P[:, 2] > spine_z(P[:, 1]), torso_label(P, False), torso_label(P, True))
    for s, sg in (('L', 1), ('R', -1)):
        arm = w[:, BI[f'upperarm.{s}']] + w[:, BI[f'forearm.{s}']] + w[:, BI[f'hand.{s}']]
        a, e, h = JOINT[f'upperarm.{s}'], JOINT[f'forearm.{s}'], JOINT[f'hand.{s}']
        t, ph, _ = limb(P, a, e, side=sg)
        delt_end = 0.50 - 0.13 * np.abs(np.abs((ph - 78) / 100)) ** 1.5
        dl = np.where(ph < -100, ID['rear_delt'], np.where(ph < 40, ID['front_delt'], np.where(ph < 118, ID['middle_delt'], ID['rear_delt'])))
        up = np.where(t < delt_end, dl, np.where((ph > -78) & (ph < 72), ID['biceps'], ID['triceps']))
        reach = (P[:, 0] * sg > 1.62 + 0.10 * np.sin((P[:, 1] - 4.6) * 2)) & (P[:, 1] > 4.72 + np.maximum(0, 1.9 - P[:, 0] * sg) * 0.5) & (P[:, 1] < 6.15)
        isarm = (arm > 0.52) | reach
        t2, _, _ = limb(P, e, h, side=sg)
        up = np.where(t2 > 0.02 + 0.05 * np.cos(np.radians(ph)), ID['forearms'], up)
        up = np.where((t2 > 0.93), STRUCT, up)
        out = np.where(isarm, up, out)
        leg = w[:, BI[f'thigh.{s}']] + w[:, BI[f'shin.{s}']] + w[:, BI[f'foot.{s}']]
        hip, kn, an = JOINT[f'thigh.{s}'], JOINT[f'shin.{s}'], JOINT[f'foot.{s}']
        t, ph, _ = limb(P, hip, kn, side=sg)
        inner = -38 - 34 * np.clip(t, 0, 1)
        th = np.where((ph > inner) & (ph < 98), ID['quadriceps'], np.where((ph <= inner) & (ph > -128 + 40 * np.clip(t - .1, 0, 1)) & (t < 0.72), ID['adductors'], ID['hamstrings']))
        th = np.where((ph <= inner) & (ph > -88) & (t >= 0.72), ID['quadriceps'], th)
        th = np.where((t < 0.20 - 0.10 * np.cos(np.radians(ph - 90))) & (np.abs(ph) > 98), ID['glutes'], th)
        th = np.where((t < 0.13) & (ph > 35) & (ph <= 98), ID['abductors'], th)
        th = np.where((t > 0.91) & (np.abs(ph) < 75), STRUCT, th)
        t3, ph3, _ = limb(P, kn, an, side=sg)
        cf = (np.abs(ph3) > 62) & (t3 > 0.03) & (t3 < 0.62 + 0.06 * np.cos(np.radians(ph3 + 90)))
        sh = np.where(cf, ID['calves'], np.where(t3 > 0.9, STRUCT, NEUTRAL))
        low = (t3 > 0.0) & (P[:, 1] < kn[1])
        th = np.where(low, np.where((t3 < 0.07) & (np.abs(ph3) < 75), STRUCT, sh), th)
        line = 0.25 + 1.0 * np.clip((P[:, 0] * sg - 0.12) / 1.5, 0, 1)
        isleg = ((leg > 0.5) & (P[:, 1] < line)) | (P[:, 1] < 0.0)
        out = np.where(isleg & (P[:, 0] * sg > 0), th, out)
    out = np.where(w[:, BI['head']] > 0.45, STRUCT, out)
    return out

# ---- the face goes: a plain mannequin head ----
hm = W[:, BI['head']] > 0.98
hs = V[(W[:, BI['head']] > 0.5) & (np.abs(V[:, 0]) < 0.72)]
keep = ~(hm[T].all(1)); body_T = T[keep]
c = np.array([0, 8.25, 0.42]); from scipy.spatial import ConvexHull
hull = ConvexHull(hs); eq = hull.equations
NU, NV = 28, 20; hv, ht = [], []
for j in range(NV + 1):
    for i in range(NU):
        th, al = math.pi * j / NV, 2 * math.pi * i / NU
        d = np.array([math.sin(th) * math.sin(al), math.cos(th), math.sin(th) * math.cos(al)])
        den = eq[:, :3] @ d; r = np.min(np.where(den > 1e-6, -(eq[:, :3] @ c + eq[:, 3]) / np.maximum(den, 1e-6), 1e9)); hv.append(c + d * r)
for j in range(NV):
    for i in range(NU):
        a, b = j * NU + i, j * NU + (i + 1) % NU; ht += [[a, a + NU, b], [b, a + NU, b + NU]]
hv = smooth(np.array(hv), np.array(ht), np.arange(len(hv)), 6, 0.5); hv = c + (hv - c) * 1.03
hv[:NU] = hv[:NU].mean(0); hv[-NU:] = hv[-NU:].mean(0)   # the crown and the chin are one point each, or they leave a hole
HV, HT = hv, np.array(ht)
# The neck ends in a clean tilted cut under the jaw; its rim is then drawn up into the head, so no scrap of face or jaw is left.
print('neck', JOINT['neck'], 'head', JOINT['head'], 'egg', HV.min(0), HV.max(0))
cut = lambda P: P[..., 1] - (NECK_Y - NECK_TILT * P[..., 2])
NECK_Y, NECK_TILT = 7.02, 0.42
ct = V[body_T].mean(1); body_T = body_T[~((cut(ct) > 0) & (np.abs(ct[:, 0]) < 1.1) & (W[body_T][:, :, BI['upperarm.L']].max(1) < .1) & (W[body_T][:, :, BI['upperarm.R']].max(1) < .1))]
ed = {}
for t in body_T:
    for i in range(3): ed[(t[i], t[(i + 1) % 3])] = 1
rim = [(u, v) for (u, v) in ed if (v, u) not in ed and abs(cut(V[u])) < .6 and abs(V[u][0]) < 1.1 and V[u][1] > 6.3]
ids = sorted({i for e in rim for i in e}); V = V.copy(); V[ids, 1] -= cut(V[ids]); top = {}
axis = V[ids].mean(0); nv, nw = [], []
for k, i in enumerate(ids):
    for lv, (up, sh) in enumerate(((.35, .90), (.95, .74))): nv.append([axis[0] + (V[i][0] - axis[0]) * sh, V[i][1] + up, axis[2] + (V[i][2] - axis[2]) * sh + up * .16]); nw.append(W[i])
    top[i] = len(V) + 2 * k
V, W = np.vstack([V, nv]), np.vstack([W, nw])
body_T = np.vstack([body_T] + [[[v, u, top[u]], [v, top[u], top[v]], [top[v], top[u], top[u] + 1], [top[v], top[u] + 1, top[v] + 1]] for u, v in rim])
V, W, T = compact(V, W, body_T)
# Hands and feet: fewer triangles, softer toes.
foot = np.where((W[:, BI['foot.L']] + W[:, BI['foot.R']] > 0.6))[0]; V = smooth(V, T, foot, 5, 0.5)

def thin(V, W, T, ids, reduction):
    m = np.zeros(len(V), bool); m[ids] = True; part = m[T].all(1)
    pv, pt = compact(V, W, T[part])[0], compact(V, W, T[part])[2]
    nv, nt = fast_simplification.simplify(pv.astype(np.float32), pt.astype(np.int32), reduction)
    from scipy.spatial import cKDTree
    kd = cKDTree(V); _, near = kd.query(nv)
    keepT = T[~part]
    # The rim the two parts share: the kept part's rim is laid exactly on the thinned part's, so no gap shows.
    def rim(tris):
        e = np.sort(np.vstack([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]]), 1); u, n = np.unique(e, axis=0, return_counts=True); return u[n == 1]
    shared = np.intersect1d(np.unique(T[part]), np.unique(keepT)); re = rim(nt); V = V.copy()
    for i in shared:
        a, b = nv[re[:, 0]], nv[re[:, 1]]; d = b - a; t = np.clip(((V[i] - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1); q = a + t[:, None] * d
        V[i] = q[np.linalg.norm(q - V[i], axis=1).argmin()]
    return np.vstack([V, nv]), np.vstack([W, W[near]]), np.vstack([keepT, nt + len(V)])
for s in 'LR':
    V, W, T = thin(V, W, T, np.where(W[:, BI[f'hand.{s}']] > 0.9)[0], 0.50)
    V, W, T = thin(V, W, T, np.where(W[:, BI[f'foot.{s}']] > 0.9)[0], 0.72)
V, W, T = compact(V, W, T)

# ---- cut triangles where muscles meet ----
L = label(V, W); edge = {}; nv, nw = [], []
def cut(i, j):
    k = (min(i, j), max(i, j))
    if k not in edge:
        a, b = k; lo, hi = 0.0, 1.0; la = L[a]
        for _ in range(9):
            m = (lo + hi) / 2; p = V[a] * (1 - m) + V[b] * m; w = W[a] * (1 - m) + W[b] * m
            if label(p[None], w[None])[0] == la: lo = m
            else: hi = m
        m = min(0.88, max(0.12, (lo + hi) / 2)); edge[k] = len(V) + len(nv); nv.append(V[a] * (1 - m) + V[b] * m); nw.append(W[a] * (1 - m) + W[b] * m)
    return edge[k]
NT, NL = [], []
for t in T:
    a, b, cc = t; la, lb, lc = L[t]
    if la == lb == lc: NT.append([a, b, cc]); NL.append(la)
    elif la != lb and lb != lc and la != lc:
        p, q, r = cut(a, b), cut(b, cc), cut(cc, a); m = len(V) + len(nv); nv.append((V[a] + V[b] + V[cc]) / 3); nw.append((W[a] + W[b] + W[cc]) / 3)
        for tri, l in (([a, p, m], la), ([a, m, r], la), ([b, q, m], lb), ([b, m, p], lb), ([cc, r, m], lc), ([cc, m, q], lc)): NT.append(tri); NL.append(l)
        edge[('c', m)] = m
    else:
        if lb == lc: o, x, y = a, b, cc
        elif la == lc: o, x, y = b, cc, a
        else: o, x, y = cc, a, b
        p, q = cut(o, x), cut(o, y)
        NT += [[o, p, q], [p, x, y], [p, y, q]]; NL += [L[o], L[x], L[x]]
isedge = np.zeros(len(V) + len(nv), bool); isedge[list(edge.values())] = True
V = np.vstack([V] + ([np.array(nv)] if nv else [])); W = np.vstack([W, np.array(nw)]); T = np.array(NT); L = np.array(NL)

# ---- swell the muscles, carve the grooves ----
def normals(V, T):
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros_like(V)
    for k in range(3): np.add.at(N, T[:, k], fn)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
dist = np.where(isedge, 0.0, 9.0); e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]])
el = np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1)
for _ in range(30): np.minimum.at(dist, e[:, 0], dist[e[:, 1]] + el)
muscle_v = np.zeros(len(V), bool); muscle_v[T[L < 20].ravel()] = True
f = np.clip(dist / 0.50, 0, 1); bulge = f * f * (3 - 2 * f)
N = normals(V, T); limbness = np.clip(W[:, [BI[f'{n}.{s}'] for s in 'LR' for n in ('upperarm', 'forearm', 'shin')]].sum(1), 0, 1)
amp = 0.062 - 0.020 * limbness
V = V + N * np.where(muscle_v, amp * (bulge - 0.62), 0)[:, None]
groove = np.where(muscle_v | isedge, np.clip(dist / 0.20, 0, 1) ** 0.8, 1.0)
core = np.where(muscle_v, np.clip(dist / 0.40, 0, 1), 0.0)
# The rectus abdominis has its own lines: the midline and three crossings.
ab = np.zeros(len(V), bool); ab[T[L == ID['abdominals']].ravel()] = True
x, y = np.abs(V[:, 0]), V[:, 1]
ln = np.minimum(x / 0.14, np.min([np.abs(y - k + 0.12 * np.clip(x, 0, 1)) / 0.13 for k in (2.35, 3.0, 3.62)], axis=0)); ln = np.clip(ln, 0, 1)
V = V - N * np.where(ab, 0.028 * (1 - ln), 0)[:, None]; groove = np.where(ab, np.minimum(groove, 0.35 + 0.65 * ln), groove)

# ---- head back on, relaxed pose (arms down) ----
off = len(V); V = np.vstack([V, HV]); hw = np.zeros((len(HV), len(BONES))); hw[:, BI['head']] = 1; W = np.vstack([W, hw])
T = np.vstack([T, HT + off]); L = np.concatenate([L, np.full(len(HT), STRUCT)]); groove = np.concatenate([groove, np.ones(len(HV))]); core = np.concatenate([core, np.zeros(len(HV))])
def pose(V, W, R):
    """R: bone -> rotation in the bind frame's axes. Returns the skinned vertices and the moved joints."""
    M = {}
    for b in sorted(BONES, key=lambda b: 0 if PARENT[b] is None else 1 + sum(1 for _ in iter(lambda c=[b]: (c.__setitem__(0, PARENT[c[0]]), c[0])[1], None))):
        r, j = R.get(b, np.eye(3)), JOINT[b]; loc = np.eye(4); loc[:3, :3] = r; loc[:3, 3] = j - r @ j
        M[b] = loc if PARENT[b] is None else M[PARENT[b]] @ loc
    A = np.stack([M[b] for b in BONES]); H = np.hstack([V, np.ones((len(V), 1))])
    P = np.einsum('vb,bij,vj->vi', W, A, H)[:, :3]
    J2 = {b: (M[b] @ np.append(JOINT[b], 1))[:3] for b in BONES}
    for s in 'LR':
        g, a, n = GRIP[s]; m = M[f'hand.{s}']
        J2[f'grip.{s}'], J2[f'axis.{s}'], J2[f'palm.{s}'] = ((m @ np.append(p, 1))[:3] for p in (g, g + a, g + n))
    return P, J2
R = {}
for s, sg in (('L', 1), ('R', -1)):
    u = JOINT[f'forearm.{s}'] - JOINT[f'upperarm.{s}']; q = between(u, np.array([sg * 0.40, -1, 0.02])); R[f'upperarm.{s}'] = q
    fa = JOINT[f'hand.{s}'] - JOINT[f'forearm.{s}']; R[f'forearm.{s}'] = q.T @ between(q @ fa, np.array([sg * 0.24, -1, 0.34])) @ q
    lg = JOINT[f'shin.{s}'] - JOINT[f'thigh.{s}']; R[f'thigh.{s}'] = rot([0, 0, 1], -sg * 3.0)
V, JP = pose(V, W, R)
W4 = np.argsort(-W, 1)[:, :3]; WV = np.take_along_axis(W, W4, 1); WV /= WV.sum(1, keepdims=True)

# ---- ambient occlusion: how open the sky is over each vertex (cheap: against the vertex cloud) ----
from scipy.spatial import cKDTree
N = normals(V, T); kd = cKDTree(V); ao = np.zeros(len(V))
for i, nb in enumerate(kd.query_ball_point(V, 1.5)):
    d = V[nb] - V[i]; r = np.linalg.norm(d, axis=1) + 1e-6; cs = (d @ N[i]) / r; ao[i] = np.sum(np.clip(cs - 0.12, 0, 1) * np.clip(1 - r / 1.5, 0, 1) ** 1) / max(len(nb), 1)
ao = 1 - np.clip(ao / max(np.percentile(ao, 99), 1e-6), 0, 1) * 0.55
shade = np.clip(ao * (0.52 + 0.48 * groove), 0, 1)
def blur(x, it):
    e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); deg = np.bincount(e[:, 0], minlength=len(V))
    for _ in range(it): x = x * .5 + .5 * np.bincount(e[:, 0], x[e[:, 1]], minlength=len(V)) / np.maximum(deg, 1)
    return x
shade = blur(shade, 1); core = blur(core, 2)

# ---- write ----
lo, hi = V.min(0), V.max(0); mid = (lo + hi) / 2; scale = 2 / (hi[1] - lo[1]); Q = (V - mid) * scale
NRM = normals(V, T)
key, inv = np.unique(np.stack([T.ravel(), np.repeat(L, 3)], 1), axis=0, return_inverse=True)
src, L = key[:, 0], key[:, 1]; V, Q, NRM, shade, W4, WV = V[src], Q[src], NRM[src], shade[src], W4[src], WV[src]; core = core[src]; T = inv.reshape(-1, 3)
with open(OUT, 'wb') as f:
    f.write(struct.pack('<4sIII', b'S3D2', len(V), len(T), len(BONES) + 6))
    f.write((Q * 16000).round().astype('<i2').tobytes()); f.write((NRM * 127).round().astype('i1').tobytes())
    f.write((shade * 255).round().astype('u1').tobytes()); f.write(L.astype('u1').tobytes()); f.write((core * 255).round().astype('u1').tobytes()); f.write(W4.astype('u1').tobytes()); f.write((WV * 255).round().astype('u1').tobytes())
    f.write(b'\0' * ((-f.tell()) % 2)); f.write(T.astype('<u2').tobytes())
    for b in BONES: f.write(struct.pack('<b3f', -1 if PARENT[b] is None else BI[PARENT[b]], *((JP[b] - mid) * scale)))
    # No skin hangs on these: where a bar lies in each hand, a point further along it, and one further out of the palm.
    for s in 'LR':
        for k in ('grip', 'axis', 'palm'): f.write(struct.pack('<b3f', BI[f'hand.{s}'], *((JP[f'{k}.{s}'] - mid) * scale)))
print('verts', len(V), 'tris', len(T), 'missing', [m for m in MUSCLES if ID[m] not in L])

if len(sys.argv) > 3:
    from PIL import Image, ImageDraw
    pal = np.array([[int(255 * c) for c in __import__('colorsys').hsv_to_rgb((i * 0.381) % 1, 0.55, 0.95)] for i in range(20)] + [[120, 114, 106], [150, 144, 136]])
    ims = []
    for yaw in (0, 50, 180, 230):
        a = math.radians(yaw); Rm = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        P = Q @ Rm.T; Nn = NRM @ Rm.T; H, Wd = 1200, 620; s = H * 0.47; im = Image.new('RGB', (Wd * 1, H), (13, 13, 14)); d = ImageDraw.Draw(im)
        z = P[T].mean(1)[:, 2]; fz = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])[:, 2]; Ld = np.array([-.5, .65, .6]); Ld /= np.linalg.norm(Ld)
        for i in np.argsort(z):
            if fz[i] <= 0: continue
            n = Nn[T[i]].mean(0); n /= np.linalg.norm(n); b = (max(0, n @ Ld) * .8 + .2 + .3 * max(0, 1 - n[2]) ** 3) * shade[T[i]].mean()
            d.polygon([(Wd / 2 + P[j, 0] * s, H / 2 - P[j, 1] * s) for j in T[i]], fill=tuple(int(min(255, b * k)) for k in pal[L[T[i][0]]]))
        ims.append(im)
    o = Image.new('RGB', (620 * 4, 1200)); [o.paste(m, (620 * i, 0)) for i, m in enumerate(ims)]; o.save(sys.argv[3])
