"""그림을 numpy로 그린다. 배열은 위가 0행이고, 색은 0..1의 sRGB다."""
import numpy as np
import bpy


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise1(n, step, seed):
    """이어지는 1차원 잡음(-1..1). 양끝이 맞물린다."""
    r = np.random.default_rng(seed)
    k = max(int(round(n / step)), 2)
    g = r.uniform(-1, 1, k)
    x = np.arange(n) / n * k
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return g[i % k] * (1 - f) + g[(i + 1) % k] * f


def noise2(h, w, step_y, step_x, seed):
    r = np.random.default_rng(seed)
    ky, kx = max(int(round(h / step_y)), 2), max(int(round(w / step_x)), 2)
    g = r.uniform(-1, 1, (ky, kx))
    y, x = np.arange(h) / h * ky, np.arange(w) / w * kx
    iy, ix = np.floor(y).astype(int), np.floor(x).astype(int)
    fy, fx = y - iy, x - ix
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = g[iy % ky][:, ix % kx] * (1 - fx) + g[iy % ky][:, (ix + 1) % kx] * fx
    b = g[(iy + 1) % ky][:, ix % kx] * (1 - fx) + g[(iy + 1) % ky][:, (ix + 1) % kx] * fx
    return a * (1 - fy[:, None]) + b * fy[:, None]


def to_image(name, rgb, path=None, data=False):
    h, w = rgb.shape[:2]
    out = np.ones((h, w, 4), np.float32)
    out[..., :rgb.shape[2]] = np.clip(rgb, 0, 1)
    im = bpy.data.images.new(name, w, h, alpha=rgb.shape[2] == 4)
    if data:
        im.colorspace_settings.name = 'Non-Color'
    im.pixels.foreach_set(out[::-1].ravel())
    if path:
        im.filepath_raw = path
        im.file_format = 'PNG'
        im.save()
    im.pack()
    return im


def hair(root, mid, tip, shine, line, w=512, h=1024, seed=1, ring=(0.22, 0.33), ring2=(0.46, 0.5), shine_amount=0.8):
    """세로가 뿌리(위)에서 끝(아래)이다. 결, 들쭉날쭉한 윤기 띠, 끝으로 갈수록 밝아지는 색."""
    y = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    fine = noise1(w, 5, seed)[None, :] * 0.6 + noise1(w, 14, seed + 1)[None, :] * 0.7
    broad = noise1(w, 46, seed + 2)[None, :]
    yy = y + 0.03 * broad + 0.012 * fine
    col = mix(np.broadcast_to(root, (h, w, 3)), mid, sm(0.02, 0.42, yy))
    col = mix(col, tip, sm(0.5, 1.0, yy) * 0.9)
    # 짙은 결
    dark = sm(0.35, 0.95, noise1(w, 9, seed + 3)[None, :] + 0.25 * noise2(h, w, 260, 9, seed + 4))
    col = mix(col, line, dark * 0.35 * (0.35 + 0.65 * sm(0.05, 0.3, y)))
    lite = sm(0.4, 1.0, noise1(w, 7, seed + 5)[None, :] + 0.2 * noise2(h, w, 200, 7, seed + 6))
    col = mix(col, shine, lite * 0.14)
    # 윤기 띠: 가닥마다 높이와 길이가 다르다
    for (a, b), k, s in ((ring, shine_amount, 11), (ring2, shine_amount * 0.35, 17)):
        j = noise1(w, 16, seed + s) * 0.5 + noise1(w, 5, seed + s + 1) * 0.5
        top = a + 0.018 * noise1(w, 60, seed + s + 2) + 0.012 * j
        bot = b + 0.05 * j + 0.02 * noise1(w, 60, seed + s + 3)
        band = sm(0, 0.010, y - top[None, :]) * (1 - sm(-0.004, 0.006, y - bot[None, :]))
        band = band * sm(-0.55, -0.15, noise1(w, 22, seed + s + 4))[None, :]
        col = mix(col, shine, band * k)
    return col


def iris(outer, inner, glow, pupil, w=1024, h=512, cx=(0.254, 0.746), cy=0.514, rx=0.105, ry=0.245, seed=3, tint=None):
    """눈동자 두 개. 반지름은 그림 크기에 대한 비율이다. 위는 어둡고 아래에 빛이 고인다."""
    Y, X = np.mgrid[0:h, 0:w]
    out = np.broadcast_to(outer * 0.55, (h, w, 3)).copy()
    for s, c in ((1, cx[0]), (-1, cx[1])):
        x = (X / w - c) / rx
        y = (Y / h - cy) / ry
        r = np.sqrt(x * x + y * y)
        a = np.arctan2(y, x)
        fib = np.interp((a + np.pi) / (2 * np.pi) * 720, np.arange(720), noise1(720, 9, seed) * 0.6 + noise1(720, 4, seed + 1) * 0.4)
        c0 = mix(np.broadcast_to(outer, (h, w, 3)), inner, sm(-0.55, 0.55, y + 0.10 * fib))
        # 홍채 결
        c0 = mix(c0, outer * 0.7, sm(0.2, 0.9, fib) * sm(0.42, 0.6, r) * (1 - sm(0.8, 0.95, r)) * 0.55)
        # 아래쪽 빛
        g = np.exp(-((x / 0.55) ** 2 + ((y - 0.58) / 0.30) ** 2))
        c0 = mix(c0, glow, np.clip(g * 1.05, 0, 1))
        # 윗부분 그늘. 눈꺼풀 그림자 노릇을 한다
        c0 = mix(c0, pupil, (1 - sm(-0.75, 0.02, y + 0.05 * np.cos(x * 3))) * 0.85)
        # 눈동자
        pr = np.sqrt((x / 0.40) ** 2 + ((y + 0.02) / 0.42) ** 2)
        c0 = mix(c0, pupil, 1 - sm(0.86, 1.04, pr))
        ringp = np.exp(-((pr - 1.18) / 0.10) ** 2) * sm(-0.2, 0.5, y)
        c0 = mix(c0, glow, ringp * 0.35)
        # 가장자리 테
        c0 = mix(c0, pupil, sm(0.80, 0.93, r) * 0.9)
        # 비친 빛(그림에 넣는 작은 것. 큰 반짝임은 따로 된 메시다)
        q = np.sqrt(((x + 0.30 * s * 0 + 0.42) / 0.13) ** 2 + ((y - 0.48) / 0.10) ** 2)
        c0 = mix(c0, np.ones(3), (1 - sm(0.7, 1.1, q)) * 0.75)
        m = (np.abs(X / w - c) < 0.245)
        out[m] = c0[m]
    if tint is not None:
        out = out * tint
    return out


def pixels(im):
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)[::-1].copy()


def by_place(ob, mat_name, img, fn, near=None):
    """그림의 점마다 얼굴의 어디인지 알아내 색을 얹는다. fn(점들) -> (색, 짙기). near(점)이 참인 면만 본다."""
    me = ob.data
    mi = [i for i, m in enumerate(me.materials) if m and mat_name in m.name][0]
    layer = me.uv_layers[0].data
    h, w = img.shape[:2]
    P = np.zeros((h, w, 3))
    on = np.zeros((h, w), bool)
    for p in me.polygons:
        if p.material_index != mi:
            continue
        v = np.array([me.vertices[i].co[:] for i in p.vertices])
        if near is not None and not near(v.mean(0)):
            continue
        uv = np.array([layer[l].uv[:] for l in p.loop_indices])
        q = np.stack([uv[:, 0] * w, (1 - uv[:, 1]) * h], 1)
        for k in range(1, len(v) - 1):
            a, b, c = q[0], q[k], q[k + 1]
            lo = np.maximum(np.floor(np.min([a, b, c], 0)).astype(int) - 1, 0)
            hi = np.minimum(np.ceil(np.max([a, b, c], 0)).astype(int) + 2, (w, h))
            X, Y = np.meshgrid(np.arange(lo[0], hi[0]) + 0.5, np.arange(lo[1], hi[1]) + 0.5)
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9 or X.size == 0:
                continue
            s = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
            t = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
            u = 1 - s - t
            e = -0.6 / max(1.0, abs(d) ** 0.5)
            m = (s >= e) & (t >= e) & (u >= e)
            sl = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
            P[sl][m] = s[m][:, None] * v[0] + t[m][:, None] * v[k] + u[m][:, None] * v[k + 1]
            on[sl] |= m
    col, k = fn(P[on])
    out = img.copy()
    out[on, :3] = out[on, :3] * (1 - k[:, None]) + col * k[:, None]
    return out


def make_up(face, cheek='f2a59c', amount=0.34, lip='d9837f', lip_amount=0.28):
    """볼과 입술에 옅은 색을 얹는다. 하린의 볼 색에 맞춘 값이다."""
    for m in face.data.materials:
        if m and 'Face_00' in m.name:
            for n in m.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image and 'nml' not in n.image.name.lower():
                    im = n.image

                    def fn(p):
                        x, z = np.abs(p[:, 0]), p[:, 2]
                        a = np.exp(-(((x - 0.047) / 0.0155) ** 2 + ((z - 1.4075) / 0.0085) ** 2)) * amount
                        nose = np.exp(-((x / 0.006) ** 2 + ((z - 1.408) / 0.005) ** 2)) * amount * 0.5
                        l = np.exp(-((x / 0.0115) ** 4 + ((z - 1.3815) / 0.0032) ** 2)) * lip_amount * (p[:, 1] < -0.05)
                        k = np.maximum(np.maximum(a, nose), l)
                        c = np.where((l > a)[:, None], hexc(lip), hexc(cheek))
                        return c, k
                    out = by_place(face, 'Face_00', pixels(im), fn, lambda c: c[1] < 0.0 and 1.35 < c[2] < 1.45)
                    n.image = to_image('face_albedo', out[..., :3])
                    return
