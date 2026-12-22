"""차도연. 박사과정, 세미나실을 맡고 있다. 낮게 묶어 앞으로 넘긴 머리, 안경, 터틀넥과 긴 재킷."""
import math
import numpy as np
from lib.hair import Head, C, strand, chain_weight, spline, glide
from lib.mesh import Patch, smooth
from lib import paint
from lib.paint import hexc

ID = 'cha_doyeon'
BODY = dict(leg=1.055, torso=1.012, arm=1.02, head=0.985)
PERSON = dict(name='차도연', cloth=0.014)
FRAME = (0.16, 0.15, 0.17)
FACE = dict(eye_h=0.84, eye_w=1.05, eye_tilt=4.0, eye_out=0.0006, eye_up=-0.0006, long=0.0050, jaw=0.05, chin=0.001,
            nose=0.0012, nose_up=-0.001, mouth_w=1.08, mouth_up=0.0004, brow_up=-0.0022, brow_tilt=2.0)
HAIR = dict(root=hexc('1b2030'), mid=hexc('2c3650'), tip=hexc('44567a'), shine=hexc('9fb6da'), line=hexc('10131f'), shine_amount=0.62)
EYES = dict(outer=hexc('4b6a63'), inner=hexc('86a998'), glow=hexc('d8ecc9'), pupil=hexc('1a2a2e'))

TIE = np.array([0.046, 0.070, 1.372])  # 목 뒤 왼쪽에서 묶는다


def hair(fig):
    head = Head([(fig.face, None), (fig.body, None)])
    out = Patch()
    HB = 'J_Bip_C_Head'
    solid = lambda p, t: {HB: 1.0}
    outward = lambda p, t: p - C
    rng = np.random.default_rng(7)

    # 1. 가르마에서 뒤로 넘겨 묶는 곳까지. 귀 위를 지난다. 묶는 곳이 왼쪽이라 오른쪽 가닥이 뒤통수를 덮는다
    def swept(side, n, mids, off):
        for i in range(n):
            s = i / (n - 1)
            if s < 0.7:
                q = s / 0.7
                az0, el0 = -14 * (1 - q) + side * (2 + 5 * (1 - q)), 57 + 31 * q
            else:
                q = (s - 0.7) / 0.3
                az0, el0 = 180 - side * (20 * (1 - q) - 14 * q), 88 - 14 * q
            j = rng.uniform(-2, 2)
            mid = head.dir(side * (mids[0] + (mids[1] - mids[0]) * s) + j, 22 + 10 * math.sin(s * math.pi))
            o = off + 0.0016 * rng.uniform(-1, 1)
            first = glide(head, head.dir(az0, el0), mid, (0.005, o + 0.005, o + 0.003), 9)
            low = TIE + np.array([side * 0.016 * (1 - s) - 0.004, -0.008 + 0.012 * s, 0.014]) - C
            second = glide(head, mid, low, (o + 0.003, o, 0.0), 8)
            pts = first + second[1:-2]
            pts.append(TIE + np.array([side * 0.007 * (1 - s), -0.004 + 0.006 * s, 0.004]))
            u = rng.uniform(0, 0.75)
            strand(out, pts, 0.036 + 0.005 * rng.uniform(-1, 1), 0.0050, outward, solid, rows=22, u=(u, u + 0.24), v=(0.0, 0.66),
                   taper=lambda t: np.minimum(0.45 + 0.55 * smooth(0, 0.22, t), 1 - 0.72 * smooth(0.62, 1.0, t)))
    swept(1, 11, (74, 158), 0.006)
    swept(-1, 17, (74, 212), 0.006)

    # 2. 앞머리: 바탕의 옆으로 넘긴 앞머리를 좌우로 뒤집고 조금 길게
    def flip(q, w):
        q = q * np.array([-1, 1, 1])
        k = smooth(1.56, 1.44, q[:, 2])
        q[:, 2] -= 0.004 * k
        q[:, 0] += 0.004 * k
        r = (q - C)
        q = C + r * (1 + 0.035 * smooth(1.60, 1.52, q[:, 2]))[:, None]
        return q, [{HB: 1.0}] * len(q), True
    v, f, uv, w = fig.keep_hair(lambda k: k < 22, flip)
    uv = np.stack([uv[:, 0], 0.30 + 0.70 * uv[:, 1]], 1)
    fig_bangs = (v, f, uv, w)
    out.add(v, f, uv, w)

    # 3. 귀 앞으로 흘러내린 옆머리
    fig.locks = {}
    for side, spec in ((1, ((62, 0.014, 0.062), (72, 0.010, 0.085), (80, 0.011, 0.050))), (-1, ((64, 0.012, 0.075), (74, 0.012, 0.095), (82, 0.010, 0.055)))):
        for az, wd, drop in spec:
            a = head.at(side * (az - 26), 56, 0.012)
            b = head.at(side * (az - 8), 26, 0.013)
            c = head.at(side * az, 2, 0.011)
            d = c + np.array([side * 0.004, -0.004, -drop * 0.55])
            e = c + np.array([-side * 0.004, -0.008, -drop - 0.025])
            u = rng.uniform(0, 0.8)
            tag = 'L' if side == 1 else 'R'
            if tag not in fig.locks:
                fig.locks[tag] = [('J_Sec_Lock%s1' % tag, c), ('J_Sec_Lock%s2' % tag, c + [0, -0.002, -0.045]), ('end', c + [0, -0.004, -0.095])]
            zt, zm = c[2], c[2] - 0.045

            def lockw(p, t, g=tag, zt=zt, zm=zm):
                h, k = smooth(zt + 0.012, zt - 0.012, p[2]), smooth(zm + 0.015, zm - 0.015, p[2])
                return {HB: 1 - h, 'J_Sec_Lock%s1' % g: h * (1 - k), 'J_Sec_Lock%s2' % g: h * k}
            strand(out, [a, b, c, d, e], wd * 1.5, 0.005, lambda p, t, s=side: (p - C) * (1 - t) + np.array([s * 0.05, -0.10, 0]) * t, lockw, rows=15, u=(u, u + 0.12), v=(0.05, 0.95))

    # 4. 묶은 머리. 어깨를 넘어 가슴 앞으로 내려온다
    path = [TIE, TIE + [0.016, 0.010, -0.014], [0.080, 0.056, 1.352], [0.094, 0.004, 1.346], [0.098, -0.066, 1.290],
            [0.093, -0.118, 1.205], [0.080, -0.138, 1.115], [0.068, -0.130, 1.035]]
    line, _ = spline(path, 40)
    J = [0, 6, 12, 18, 24, 31]
    joints = [('J_Sec_Tail%d' % (i + 1), line[k]) for i, k in enumerate(J)]
    fig.tail = joints + [('end', line[-1])]
    wt = chain_weight(joints, hold=0.06)
    tan = np.gradient(line, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    up = np.array([0.0, 0.0, 1.0])
    A = np.cross(tan, up); A /= np.linalg.norm(A, axis=1)[:, None]
    B = np.cross(A, tan)
    N = 14
    for i in range(N):
        inner = i >= 9
        th = 2 * math.pi * i / (5 if inner else 9) + 0.3
        rad = 0.010 if inner else 0.021
        end = 1.0 - (0.10 * rng.random() if not inner else 0.0)
        n = int(len(line) * end)
        tt = np.linspace(0, 1, n)
        prof = (0.35 + 0.65 * smooth(0, 0.14, tt)) * (1 - 0.72 * smooth(0.62, 1.0, tt)) * (1 + 0.10 * np.sin(tt * 9 + i))
        th2 = th + 0.7 * tt
        pts = line[:n] + (A[:n] * np.cos(th2)[:, None] + B[:n] * np.sin(th2)[:, None] * 0.75) * (rad * prof)[:, None]
        u = rng.uniform(0, 0.78)
        near = lambda p, t, L=line: p - L[int(np.argmin(np.linalg.norm(L - p, axis=1)))]
        strand(out, pts[::4] if (n - 1) % 4 == 0 else np.vstack([pts[::4], pts[-1]]), 0.030 if not inner else 0.022, 0.008, near, wt, rows=20,
               u=(u, u + 0.2), v=(0.52, 1.0), taper=lambda t: np.minimum(0.5 + 0.5 * smooth(0, 0.12, t), 1 - smooth(0.68, 1.0, t) ** 1.3))

    # 5. 머리끈
    g = Patch()
    q = TIE + np.array([0.009, 0.006, -0.008])
    ax = tan[2]
    e1 = np.cross(ax, up); e1 /= np.linalg.norm(e1)
    e2 = np.cross(ax, e1)
    M, K = 28, 10
    v, f, uv = [], [], []
    for a in range(M):
        ta = 2 * math.pi * a / M
        for b in range(K):
            tb = 2 * math.pi * b / K
            r = 0.0145 + 0.0065 * (1 + 0.22 * math.sin(ta * 7)) * math.cos(tb)
            v.append(q + (e1 * math.cos(ta) + e2 * math.sin(ta)) * r + ax * 0.0075 * math.sin(tb))
            uv.append((a / M, b / K))
            f.append((a * K + b, ((a + 1) % M) * K + b, ((a + 1) % M) * K + (b + 1) % K, a * K + (b + 1) % K))
    g.add(v, f, uv, {HB: 1.0})
    return out, g


def springs(fig):
    """묶은 머리와 옆머리가 흔들린다. 굵은 가닥이라 조금 뻣뻣하게 둔다."""
    # 어깨를 넘어가는 앞의 세 마디는 단단히 두어야 머리카락이 몸속으로 떨어지지 않는다
    hard, fall = (6.0, 6.0, 5.0, 1.2, 0.6, 0.4), (0.02, 0.02, 0.04, 0.25, 0.32, 0.36)
    tail = lambda i, n: {'hitRadius': 0.010, 'stiffness': hard[min(i, 5)], 'gravityPower': fall[min(i, 5)], 'gravityDir': [0, -1, 0], 'dragForce': 0.5}
    lock = {'hitRadius': 0.004, 'stiffness': 1.1, 'gravityPower': 0.05, 'gravityDir': [0, -1, 0], 'dragForce': 0.45}
    return [('Tail', fig.tail, tail)] + [('Lock%s' % n, c, lock) for n, c in fig.locks.items()]


def glasses(fig):
    """얇은 금속테 안경. 렌즈는 넣지 않는다(투명 재질은 외곽선, 눈동자와 겹치면 지저분해진다)."""
    g = Patch()
    HB = {'J_Bip_C_Head': 1.0}

    def tube(pts, r, closed=False, k=6, flat=1.0):
        p = np.asarray(pts, float)
        n = len(p)
        tan = (np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else np.gradient(p, axis=0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        v, f, uv = [], [], []
        ref = np.array([0.0, -1.0, 0.0])
        for i in range(n):
            a = ref - tan[i] * ref.dot(tan[i])
            if np.linalg.norm(a) < 0.3:
                a = np.array([0, 0, 1.0]) - tan[i] * tan[i][2]
            a /= np.linalg.norm(a)
            b = np.cross(tan[i], a)
            for j in range(k):
                t = 2 * math.pi * j / k
                v.append(p[i] + a * math.cos(t) * r * flat + b * math.sin(t) * r)
                uv.append((i / n, j / k))
        for i in range(n if closed else n - 1):
            for j in range(k):
                f.append((i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j))
        g.add(v, f, uv, HB)
    cz, cx, y0 = 1.4395, 0.0355, -0.0835
    wrap = lambda x: y0 + 3.4 * max(0, abs(x) - 0.012) ** 2  # 얼굴을 따라 살짝 휜다
    rims = {}
    for s in (1, -1):
        ring = []
        for i in range(40):
            t = 2 * math.pi * i / 40
            c, d = math.cos(t), math.sin(t)
            # 둥근 네모
            e = 2.6
            x = math.copysign(abs(c) ** (2 / e), c) * 0.0262
            z = math.copysign(abs(d) ** (2 / e), d) * (0.0182 if d > 0 else 0.0205)
            X = s * cx + x
            ring.append((X, wrap(X), cz + z + 0.0012 * (x * s) / 0.026))
        tube(ring, 0.00095, True)
        rims[s] = np.array(ring)
    bridge = [(x, wrap(x) - 0.0015 * (1 - (x / 0.0098) ** 2), cz + 0.0055 + 0.0035 * (1 - (x / 0.0098) ** 2)) for x in np.linspace(-0.0098, 0.0098, 9)]
    tube(bridge, 0.00085)
    for s in (1, -1):
        x1 = s * (cx + 0.0262)
        a = np.array([x1, wrap(x1), cz + 0.0095])
        pts = [a, a + [s * 0.006, 0.004, 0.0005], [s * 0.0790, -0.045, cz + 0.0095], [s * 0.0880, 0.000, cz + 0.0065], [s * 0.0900, 0.026, cz + 0.004],
               [s * 0.0890, 0.042, cz - 0.010]]
        p, _ = spline(pts, 18)
        tube(p, 0.0010)
    return g


# ---- 옷 ---------------------------------------------------------------------
from lib.cloth import BodyMap, Torso, Sheet, limb, shorts, blur  # noqa: E402

JACKET_HEM = 0.800


def jacket(bm, T):
    """허리까지 살짝 들어간 긴 재킷. 앞은 열어 둔다. 섹션마다 그림의 네모 칸을 나눠 쓴다."""
    J = Patch()
    sheets = {}
    off = 0.0125
    n_s, n_a = 40, 58
    S = np.linspace(0, 0.955, n_s)
    zs = np.array([T.center(s)[2] for s in S])

    def edge(s):
        z = T.center(s)[2]
        k = max(0.0, (s - T.split) / (1 - T.split))
        return 0.050 + 0.014 * smooth(1.05, 0.80, z) + 0.006 * smooth(0.0, 0.5, k) - 0.004 * smooth(0.6, 1.0, k)
    a0 = np.array([T.angle_for(edge(s), s, off) for s in S])
    a0 = blur(a0[:, None], 1.2, 0)[:, 0]
    pts = np.zeros((n_s, n_a, 3))
    for i, s in enumerate(S):
        A = np.linspace(a0[i], 360 - a0[i], n_a)
        z = T.center(s)[2]
        for j, a in enumerate(A):
            front = math.exp(-((min(a, 360 - a) - a0[i]) / 14) ** 2)
            flare = 0.012 * smooth(1.0, 0.80, z) * (0.5 + 0.5 * front)
            pts[i, j] = T.at(a, s, off + flare + 0.004 * front)
    # 앞섶과 밑단을 안쪽으로 접어 두께를 만든다
    def tuck(col, ref, d, n):
        out = []
        for k in range(1, n + 1):
            t = k / n
            v = pts[:, col] + (pts[:, ref] - pts[:, col]) * (t * d)
            c = np.array([T.center(s) for s in S])
            nrm = pts[:, col] - c
            nrm /= np.linalg.norm(nrm, axis=1)[:, None]
            out.append(v - nrm * 0.0055 * min(1, t * 2.5))
        return out
    L = tuck(0, 4, 1.0, 3)[::-1]
    R = tuck(-1, -5, 1.0, 3)
    pts = np.concatenate([np.stack(L, 1), pts, np.stack(R, 1)], 1)
    c0 = np.array([T.center(0)] * pts.shape[1])
    inner = [pts[0] + (c0 - pts[0]) * k + np.array([0, 0, dz]) for k, dz in ((0.030, 0.0005), (0.045, 0.012), (0.050, 0.040))]
    pts = np.concatenate([np.stack(inner[::-1], 0), pts], 0)
    keep = lambda b: 'Neck' not in b and 'Head' not in b and 'LowerLeg' not in b
    sheets['body'] = Sheet(pts, (0.0, 0.0, 1.0, 0.56)).put(J, lambda p: bm.cloth(p, keep), relax=3)
    base_a0, off_l = a0, off + 0.004

    # 깃. 앞섶을 따라 바깥으로 접힌 띠. 가슴 아래에서 시작해 어깨까지 넓어진다
    def on(a, s, up):
        z = T.center(s)[2]
        front = math.exp(-((min(a % 360, 360 - a % 360) - np.interp(s, S, base_a0)) / 14) ** 2)
        return T.at(a, s, off + 0.012 * smooth(1.0, 0.80, z) * (0.5 + 0.5 * front) + 0.004 * front + up)
    s0, s1 = T.s_of(1.055), 0.90
    rows, cols = 26, 7
    for side in (1, -1):
        g = np.zeros((rows, cols, 3))
        for i in range(rows):
            t = i / (rows - 1)
            s = s0 + (s1 - s0) * t
            a = float(np.interp(s, S, base_a0))
            r = T.radius(a, s)
            w = 0.052 * smooth(0, 0.62, t) ** 0.8
            w *= 1 - 0.75 * smooth(0.80, 0.90, t)  # 위쪽 깃과 만나는 자리에서 모인다
            for j in range(cols):
                x = j / (cols - 1)
                da = math.degrees(w * x / r) / max(0.45, math.cos(math.radians(T.EL * max(0, (s - T.split) / (1 - T.split)))))
                up = 0.0078 * math.sin(min(1, x * 3) * math.pi / 2) * (1 if x < 0.99 else 0.25) + (0.0015 if x == 0 else 0)
                g[i, j] = on(side * (a + da), s, up)
        sh = Sheet(g if side == 1 else g[:, ::-1], (0.02 if side == 1 else 0.14, 0.58, 0.12 if side == 1 else 0.24, 0.98))
        sheets['lapel' + ('L' if side == 1 else 'R')] = sh.put(J, lambda p: bm.cloth(p, keep), relax=3)

    # 목 뒤를 도는 위쪽 깃: 안쪽에서 섰다가 바깥으로 접힌다
    rows, cols = 8, 41
    g = np.zeros((rows, cols, 3))
    s_c = 0.875
    a_c = float(np.interp(s_c, S, base_a0))
    for j in range(cols):
        q = j / (cols - 1)
        a = a_c - 3 + (360 - 2 * a_c + 6) * q
        back = math.sin(q * math.pi) ** 0.8
        sb = 0.955 - 0.0 * back
        root = on(a, sb, 0.0)
        fold = on(a, sb + 0.012, 0.004 + 0.017 * back)
        end = on(a, sb - (0.100 + 0.055 * math.exp(-(min(q, 1 - q) / 0.09) ** 2)), 0.0125)
        path = [root + [0, 0, -0.004], (root + fold) / 2, fold, fold * 0.72 + end * 0.28 + [0, 0, 0.004 * back], fold * 0.4 + end * 0.6, end, end - [0, 0, 0.0025]]
        p, _ = spline(path[:-1], rows)
        g[:, j] = p[::-1]
    sheets['collar'] = Sheet(g, (0.27, 0.58, 0.98, 0.70)).put(J, lambda p: bm.cloth(p, lambda b: 'Head' not in b), relax=4)

    # 소매
    for side, n in ((1, 'L'), (-1, 'R')):
        xs = np.linspace(0.076, 0.530, 26)
        axis = np.stack([xs * side, np.full_like(xs, 0.026), np.where(xs < 0.14, 1.268 + 0.004 * (xs - 0.076) / 0.064, 1.272)], 1)

        def rad(i, w, r, xs=xs):
            x = xs[i]
            loose = np.interp(x, (0.076, 0.13, 0.22, 0.33, 0.45, 0.53), (0.010, 0.0155, 0.016, 0.0165, 0.0155, 0.0135))
            # 접힘: 팔꿈치 안쪽과 소매 끝에 얕은 주름
            f = 0.0020 * math.sin(x * 95 + 1.7 * math.cos(w)) * math.exp(-((x - 0.33) / 0.07) ** 2)
            f += 0.0016 * math.sin(x * 120 + 2.0 * math.sin(w)) * math.exp(-((x - 0.49) / 0.05) ** 2)
            return min(r, 0.062) + loose + f
        g = limb(bm, 'arm' + n, axis, rad, 18)
        end = axis[-1]
        tuckin = [end + (g[-1] - end) * k + np.array([dx * side, 0, 0]) for k, dx in ((0.93, 0.0008), (0.90, -0.006), (0.86, -0.030))]
        g = np.concatenate([g, np.stack(tuckin, 0)], 0)
        arm = lambda b: any(k in b for k in ('Arm', 'Shoulder', 'Chest', 'Elbow', 'Roll', 'Aim')) and 'Finger' not in b
        sheets['sleeve' + n] = Sheet(g, (0.27 + (0.0 if side == 1 else 0.36), 0.72, 0.61 + (0.0 if side == 1 else 0.36), 0.99), closed=True).put(J, lambda p: bm.cloth(p, arm), relax=2)
    return J, sheets


def knit(bm):
    """안에 입는 터틀넥. 재킷 사이로 보이는 앞쪽과 목, 소매 끝만 만든다."""
    T = Torso(bm, 0.86, rows=40, cols=96, wide=(3, 2), fit=0.30, soft=1.4, waist=0.8)
    K = Patch()
    sh = {}
    S = np.linspace(0, 1.0, 34)
    # 가슴 높이에서는 재킷이 덮는 데까지만, 어깨 위에서는 목 옆까지 돌린다
    A = lambda s: np.linspace(-1, 1, 45) * (47 + 71 * smooth(T.split + 0.45 * (1 - T.split), T.split + 0.75 * (1 - T.split), s))
    pts = np.array([[T.at(a, s, 0.0045 + 0.004 * smooth(0.95, 0.86, T.center(s)[2])) for a in A(s)] for s in S])
    c0 = T.center(0)
    pts = np.concatenate([(pts[0] + (c0 - pts[0]) * 0.05 + [0, 0, 0.012])[None], (pts[0] + (c0 - pts[0]) * 0.03)[None], pts], 0)
    keep = lambda b: 'Head' not in b and 'LowerLeg' not in b
    sh['front'] = Sheet(pts, (0.0, 0.0, 1.0, 0.62)).put(K, lambda p: bm.cloth(p, keep), relax=3)
    # 목: 아래에서 올라가 접혀 내려온다
    ax = lambda z: np.array([0, 0.030 - 0.10 * (z - 1.33), z])
    rows = []
    prof = [(1.262, 0.030), (1.280, 0.020), (1.296, 0.0095), (1.312, 0.0055), (1.328, 0.0045), (1.342, 0.0052), (1.348, 0.0075), (1.344, 0.0100), (1.330, 0.0110), (1.314, 0.0118), (1.306, 0.0105), (1.306, 0.0060)]
    seg = 26
    for z, o in prof:
        c = ax(z)
        ring = []
        for j in range(seg):
            w = 2 * math.pi * j / seg
            d = np.array([math.sin(w), -math.cos(w), 0.0])
            r = np.mean([bm.ray('neck', ax(max(z, 1.31)), np.array([math.sin(w + e), -math.cos(w + e), 0]), 0.12, 0.047) for e in (-0.2, 0, 0.2)])
            tilt = 0.012 * (1 - math.cos(w)) / 2  # 뒤가 높다
            ring.append(c + d * (min(r, 0.052) + o) + [0, 0, tilt * smooth(1.285, 1.33, z)])
        rows.append(ring)
    nk = lambda b: any(k in b for k in ('Neck', 'UpperChest', 'Shoulder'))
    sh['neck'] = Sheet(np.array(rows), (0.0, 0.64, 1.0, 0.86), closed=True).put(K, lambda p: bm.weight(p, nk), relax=2)
    for side, n in ((1, 'L'), (-1, 'R')):
        xs = np.array([0.510, 0.520, 0.531, 0.541, 0.5445, 0.543, 0.530])
        o = np.array([0.0030, 0.0042, 0.0056, 0.0062, 0.0050, 0.0030, 0.0025])
        axis = np.stack([xs * side, np.full_like(xs, 0.0265), np.full_like(xs, 1.272)], 1)
        ax2 = axis.copy(); ax2[:, 0] = np.linspace(axis[0, 0], axis[0, 0] + side * 0.046, 7)
        g = limb(bm, 'arm' + n, ax2, lambda i, w, r: min(r, 0.034) + o[i], 16)
        g[:, :, 0] = axis[:, 0:1]
        sh['cuff' + n] = Sheet(g, (0.0 + (0 if side == 1 else 0.5), 0.88, 0.5 + (0 if side == 1 else 0.5), 0.99), closed=True).put(K, lambda p: bm.cloth(p))
    return K, sh


def slacks(fig, bm):
    """바탕의 반바지에서 이어 내린 일자 바지. 이음매가 없다."""
    v, f, uv, w, hems = shorts(fig.body, bm)
    v = v.copy()
    k = 1 - 0.13 * smooth(0.835, 0.895, v[:, 2])
    v[:, 0] *= k
    v[:, 1] = 0.004 + (v[:, 1] - 0.004) * k
    print('밑단 고리', [len(h) for h in hems])
    faces, uvs, verts, ws = [list(q) for q in f], [list(u) for u in uv], list(v), list(w)
    # 허리 위는 스웨터에 가리므로 그대로 두고, 통만 아래로 늘인다
    rows = 20
    for h in hems:
        side = 1 if v[h][:, 0].mean() > 0 else -1
        c0 = np.array([side * 0.080, 0.004, 0])
        ring = v[h]
        d = ring[:, :2] - c0[:2]
        ang = np.arctan2(d[:, 1], d[:, 0])
        r0 = np.linalg.norm(d, axis=1)
        zt, zb = ring[:, 2].mean(), 0.052
        order = np.unwrap(ang)
        u = (order - order[0]) / (2 * math.pi)
        u = np.abs(u)
        prev = list(h)
        pv = 1 - 0.36
        for k in range(1, rows + 1):
            t = k / rows
            z = zt + (zb - zt) * t
            cy = np.interp(z, (0.05, 0.10, 0.50, 0.70), (0.028, 0.026, 0.008, 0.004))
            now = []
            for i, a in enumerate(ang):
                leg = bm.ray('legL' if side == 1 else 'legR', np.array([side * 0.080, cy, max(z, 0.13)]), np.array([math.cos(a), math.sin(a), 0]), 0.16, 0.05)
                line = np.interp(z, (0.05, 0.30, 0.50, 0.70), (0.0655, 0.066, 0.072, 0.086))
                # 앞뒤로 조금 길쭉한 단면, 앞쪽 가운데에 다림 선
                e = 1 + 0.10 * abs(math.sin(a)) ** 2 + (0.05 * math.exp(-(((a + math.pi / 2 + math.pi) % (2 * math.pi) - math.pi) / 0.22) ** 2))
                r = max(leg + 0.006, line * e)
                r = r0[i] * (1 - smooth(0, 0.30, t)) + r * smooth(0, 0.30, t)
                fold = 0.0022 * math.sin(z * 210 + 1.4 * math.cos(a)) * smooth(0.20, 0.07, z) + 0.0022 * math.sin(z * 120 + 2 * math.sin(a)) * math.exp(-((z - 0.50) / 0.06) ** 2)
                q = np.array([side * 0.080 + math.cos(a) * (r + fold), cy + math.sin(a) * (r + fold), z + ring[i, 2] * 0 + (ring[i, 2] - zt) * (1 - t)])
                if side * q[0] < 0.004:  # 두 다리가 겹치지 않게
                    q[0] = side * 0.004
                now.append(len(verts))
                verts.append(q)
                ws.append(bm.weight(q, lambda b, s=side: ('_L_' in b if s == 1 else '_R_' in b)))
            n = len(h)
            for i in range(n):
                j = (i + 1) % n
                a, b, c, d2 = prev[i], prev[j], now[j], now[i]
                faces.append([a, b, c, d2])
                base = 0.02 if side == 1 else 0.52
                ua, ub = base + 0.46 * i / n, base + 0.46 * (i + 1) / n
                y0, y1 = 0.62 - 0.60 * (k - 1) / rows, 0.62 - 0.60 * k / rows
                uvs.append([(ua, y0), (ub, y0), (ub, y1), (ua, y1)])
            prev = now
        # 밑단 안쪽
        c = np.array([verts[i] for i in prev]).mean(0)
        now = []
        for i in prev:
            q = np.array(verts[i])
            now.append(len(verts))
            verts.append(c + (q - c) * 0.90 + [0, 0, 0.012])
            ws.append(ws[i])
        n = len(h)
        for i in range(n):
            j = (i + 1) % n
            faces.append([prev[i], prev[j], now[j], now[i]])
            uvs.append([(0.01, 0.01)] * 4)
    P = Patch()
    P.add_loops(verts, faces, uvs, ws)
    return P


def paint_jacket(sheets, size=1024):
    base, dark, lite, line = hexc('a98c6d'), hexc('7e6350'), hexc('c6ab8a'), hexc('5a4438')
    h = w = size
    img = np.broadcast_to(base, (h, w, 3)).copy()
    hgt = np.zeros((h, w))
    # 직물 결: 가는 능직
    Y, X = np.mgrid[0:h, 0:w]
    weave = 0.5 + 0.5 * np.sin((X + Y) * 2 * np.pi / 4.0)
    n = paint.noise2(h, w, 3, 3, 5) * 0.5 + paint.noise2(h, w, 90, 90, 6) * 0.5
    img *= (1 + 0.030 * (weave - 0.5) + 0.030 * n)[..., None]
    hgt += 0.10 * weave

    def shade(sl, amount, col=dark):
        img[sl] = paint.mix(img[sl], col, np.clip(amount, 0, 1))

    def seam(sl, d, width=0.0011, depth=0.75):
        """d: 솔기까지의 거리(m)."""
        k = np.exp(-(d / width) ** 2)
        shade(sl, k * depth, line)
        shade(sl, np.exp(-((d - width * 2.2) / (width * 1.3)) ** 2) * 0.25, lite)
        hgt[sl] -= k * 1.2
    sl, P, s, t = sheets['body'].texel(h, w)
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    # 그늘: 겨드랑이 아래, 허리의 당김, 밑단
    arm = np.exp(-(((ax - 0.115) / 0.035) ** 2 + ((z - 1.205) / 0.05) ** 2))
    shade(sl, arm * 0.35)
    ang = np.arctan2(x, -y)
    f1 = np.sin(z * 150 + np.abs(ang) * 5.0 + 2.0 * np.sin(np.abs(ang) * 3)) * np.exp(-((z - 1.025) / 0.040) ** 2) * paint.sm(0.05, 0.11, ax)
    shade(sl, np.clip(f1, 0, 1) * 0.30)
    shade(sl, np.clip(-f1, 0, 1) * 0.14, lite)
    hgt[sl] += f1 * 1.5
    f2 = np.sin(ang * 9 + z * 25) * paint.sm(0.95, 0.82, z) * 0.6
    shade(sl, np.clip(f2, 0, 1) * 0.16)
    hgt[sl] += f2 * 1.2
    # 솔기: 옆선, 등 가운데, 앞 다트, 밑단 박음질
    seam(sl, np.where((np.abs(y - 0.012) < 0.03) & (z < 1.2), np.abs(y - 0.012), 1))
    seam(sl, np.where((y > 0.03) & (z < 1.29), ax, 1))
    seam(sl, np.where((y < -0.02) & (z < 1.12) & (z > 0.90), np.abs(ax - 0.088), 1), depth=0.55)
    seam(sl, np.where(z > JACKET_HEM + 0.004, np.abs(z - (JACKET_HEM + 0.022)), 1), 0.0008, 0.5)
    # 앞섶 박음질
    edge = P[:, 3:4] if False else None
    # 주머니 덮개
    for cx in (0.112,):
        u = (ax - cx) / 0.038
        v = (z - 0.905) / 0.013
        inside = (y < 0.0) & (np.abs(u) < 1) & (np.abs(v) < 1)
        d = np.minimum((1 - np.abs(u)) * 0.038, (1 - np.abs(v)) * 0.013)
        seam(sl, np.where(inside, d, 1), 0.0012, 0.7)
        under = (y < 0.0) & (np.abs(u) < 1) & (v < -1) & (v > -1.7)
        shade(sl, under * (1 - (-v - 1) / 0.7) * 0.45)
        hgt[sl] += inside * 1.5
    # 단추 둘과 단춧구멍
    for bz in (0.985, 0.925):
        d = np.sqrt((x - 0.074) ** 2 + (z - bz) ** 2)
        on = (y < 0) & (d < 0.0068)
        img[sl][on] = hexc('4a372d')
        img[sl][(y < 0) & (np.abs(d - 0.0050) < 0.0007)] = hexc('7d6250')
        shade(sl, ((y < 0) & (d >= 0.0068) & (d < 0.0092)) * 0.45, line)
        for ox, oz in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            img[sl][(y < 0) & (np.sqrt((x - 0.074 - ox * 0.0015) ** 2 + (z - bz - oz * 0.0015) ** 2) < 0.0008)] = hexc('20160f')
        hgt[sl] += on * 3
    # 안감(접혀 들어간 줄)
    cols = sheets['body'].full.shape[1]
    lining = (t < 2.4 / (cols - 1)) | (t > 1 - 2.4 / (cols - 1)) | (s < 2.4 / (sheets['body'].full.shape[0] - 1))
    img[sl] = paint.mix(img[sl], hexc('6d4a47'), lining * 0.95)
    # 깃
    for n_, flip in (('lapelL', False), ('lapelR', True)):
        sl, P, s, t = sheets[n_].texel(h, w)
        q = 1 - t if flip else t
        img[sl] *= 1.03
        shade(sl, np.exp(-(q / 0.10) ** 2) * 0.30)
        seam(sl, np.where((q > 0.5) & (s > 0.1), np.abs(q - 0.88) * 0.05, 1), 0.0007, 0.5)
        shade(sl, paint.sm(0.955, 0.985, q) * 0.75, line)
    sl, P, s, t = sheets['collar'].texel(h, w)
    img[sl] *= 0.985
    shade(sl, np.maximum(paint.sm(0.05, 0.02, s), np.maximum(paint.sm(0.012, 0.004, t), paint.sm(0.988, 0.996, t))) * 0.75, line)
    seam(sl, np.where((t > 0.02) & (t < 0.98), np.abs(s - 0.16) * 0.045, 1), 0.0007, 0.5)
    shade(sl, np.exp(-((s - 0.62) / 0.10) ** 2) * 0.22, lite)
    shade(sl, paint.sm(0.72, 0.95, s) * 0.55)
    # 소매
    for n_ in ('sleeveL', 'sleeveR'):
        sl, P, s, t = sheets[n_].texel(h, w)
        X_ = np.abs(P[..., 0])
        a = t * 2 * np.pi
        f = np.sin(X_ * 105 + 2.2 * np.cos(a)) * np.exp(-((X_ - 0.335) / 0.050) ** 2)
        f += np.sin(X_ * 130 + 2.0 * np.sin(a + 1)) * np.exp(-((X_ - 0.490) / 0.035) ** 2) * 0.7
        f += np.sin(X_ * 90 + 3.0 * np.cos(a + 2)) * np.exp(-((X_ - 0.150) / 0.035) ** 2) * 0.8
        shade(sl, np.clip(f, 0, 1) * 0.34)
        shade(sl, np.clip(-f, 0, 1) * 0.14, lite)
        hgt[sl] += f * 2.0
        seam(sl, np.abs(t - 0.5) * 0.25, 0.0009, 0.5)
        for k in range(3):  # 소매 단추
            d = np.sqrt((X_ - (0.518 - 0.012 * k)) ** 2 + ((t - 0.42) * 0.26) ** 2)
            img[sl][d < 0.0044] = hexc('4a372d')
            shade(sl, ((d >= 0.0044) & (d < 0.006)) * 0.4, line)
        rows = sheets[n_].full.shape[0]
        img[sl] = paint.mix(img[sl], hexc('6d4a47'), (s > 1 - 1.9 / (rows - 1)) * 0.95)
    return img, hgt


def paint_knit(sheets, size=1024):
    base, dark, lite = hexc('efe6d8'), hexc('cdbba8'), hexc('fffaf0')
    h = w = size
    img = np.broadcast_to(base, (h, w, 3)).copy()
    hgt = np.zeros((h, w))
    for n in sheets:
        sl, P, s, t = sheets[n].texel(h, w)
        if n == 'front':
            x, y, z = P[..., 0], P[..., 1], P[..., 2]
            rib = 0.5 + 0.5 * np.cos(t * 2 * np.pi * 60)
            hem = z < 0.90
        else:
            c = {'neck': 44, 'cuffL': 26, 'cuffR': 26}[n]
            rib = 0.5 + 0.5 * np.cos(t * 2 * np.pi * c)
        img[sl] = paint.mix(img[sl], dark, (1 - rib) ** 2 * 0.42)
        img[sl] = paint.mix(img[sl], lite, rib ** 3 * 0.35)
        hgt[sl] += rib * 2.2
        if n == 'front':
            ax = np.abs(x)
            f = np.sin(z * 120 + ax * 50) * np.exp(-((z - 1.00) / 0.05) ** 2)
            img[sl] = paint.mix(img[sl], dark, np.clip(f, 0, 1) * 0.30)
            img[sl] = paint.mix(img[sl], dark * 0.93, np.exp(-((z - 1.292) / 0.018) ** 2) * 0.5)
            img[sl] = paint.mix(img[sl], dark * 0.9, paint.sm(0.055, 0.085, ax) * 0.55)  # 재킷 그늘
            img[sl] = paint.mix(img[sl], dark * 0.9, np.exp(-((z - 0.897) / 0.0025) ** 2) * 0.7)
        if n == 'neck':
            img[sl] = paint.mix(img[sl], dark * 0.92, paint.sm(0.55, 0.40, s) * 0.45)
            img[sl] = paint.mix(img[sl], dark * 0.85, paint.sm(0.90, 1.0, s) * 0.8)
    return img, hgt


def paint_slacks(fig, size=1024):
    base, dark, lite, line = hexc('3d3f49'), hexc('2a2b34'), hexc('555866'), hexc('1c1c24')
    h = w = size
    img = np.broadcast_to(base, (h, w, 3)).copy()
    hgt = np.zeros((h, w))
    Y, X = np.mgrid[0:h, 0:w] / size
    img *= (1 + 0.05 * paint.noise2(h, w, 2, 2, 9) + 0.03 * paint.noise2(h, w, 60, 60, 10))[..., None]
    for b in (0.02, 0.52):
        t = (X - b) / 0.46
        s = (Y - 0.38) / 0.60
        on = (t > 0) & (t < 1) & (s > 0) & (s < 1)
        z = 0.70 - 0.65 * s
        f = np.sin(z * 170 + 3 * np.cos(t * 6.283)) * (paint.sm(0.22, 0.06, z) + np.exp(-((z - 0.50) / 0.05) ** 2) * 0.8)
        img = paint.mix(img, dark, on * np.clip(f, 0, 1) * 0.26)
        img = paint.mix(img, lite, on * np.clip(-f, 0, 1) * 0.10)
        crease = np.exp(-(((t - 0.5) if False else np.abs(np.mod(t * 2 + 0.5, 1) - 0.5)) / 0.012) ** 2)
        img = paint.mix(img, lite, on * crease * 0.0)
        hgt += on * f * 1.6
    # 반바지 부분: 바탕 그림의 주름과 주머니 선을 어둡기로만 가져온다
    src = None
    for m in bpy.data.materials:
        if m.name.startswith('Bottoms'):
            for n in m.node_tree.nodes:
                if n.type == 'TEX_IMAGE':
                    src = n.image
    if src:
        a = np.empty(src.size[0] * src.size[1] * 4, np.float32)
        src.pixels.foreach_get(a)
        a = a.reshape(src.size[1], src.size[0], 4)[::-1, :, 0]
        k = src.size[0] // size
        a = a[::k, ::k] if k > 1 else a
        top = Y < 0.335
        d = np.clip((a - 0.10) / 0.10, -1, 1)
        img = np.where(top[..., None], paint.mix(paint.mix(img, dark, np.clip(-d, 0, 1) * 0.8), lite, np.clip(d, 0, 1) * 0.35), img)
    return img, hgt


import bpy  # noqa: E402


def shoes():
    """운동화 그림을 짙은 갈색 가죽 구두 색으로 바꾼다. 모양은 바탕 그대로다."""
    for m in bpy.data.materials:
        if m.name.startswith('Shoes'):
            for n in m.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and 'nml' not in n.image.name:
                    im = n.image
                    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
                    im.pixels.foreach_get(a)
                    a = a.reshape(im.size[1], im.size[0], 4)[::-1, :, :3]
                    g = a.mean(-1)
                    c = paint.mix(np.broadcast_to(hexc('33211b'), a.shape), hexc('6a4836'), paint.sm(0.05, 0.75, g))
                    c = paint.mix(c, hexc('8d684d'), paint.sm(0.86, 1.0, g) * 0.6)
                    n.image = paint.to_image('shoes_albedo', c)


def wear(fig):
    from lib.make import material, relief
    bm = BodyMap(fig.body)
    T = Torso(bm, JACKET_HEM, waist=0.75, fit=0.55)
    J, js = jacket(bm, T)
    K, ks = knit(bm)
    S = slacks(fig, bm)
    img, hg = paint_jacket(js)
    fig.extra.append(J.to_object('Jacket', fig.arm, [material('Jacket', paint.to_image('jacket_albedo', img), normal=relief('jacket_normal', hg, 0.9))]))
    img, hg = paint_knit(ks)
    fig.extra.append(K.to_object('Knit', fig.arm, [material('Knit', paint.to_image('knit_albedo', img), normal=relief('knit_normal', hg, 1.0))]))
    img, hg = paint_slacks(fig)
    fig.extra.append(S.to_object('Slacks', fig.arm, [material('Slacks', paint.to_image('slacks_albedo', img), normal=relief('slacks_normal', hg, 0.9))]))
    shoes()
    fig.trim(lambda p: p[2] > 1.300 and abs(p[0]) < 0.12 or abs(p[0]) > 0.512 or p[2] < 0.17, ('Tops', 'Bottoms'))
    for o in fig.extra:
        print(o.name, 'tris', sum(len(p.vertices) - 2 for p in o.data.polygons))
