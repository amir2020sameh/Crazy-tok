"""
Tiny 3D toolkit: mesh primitives + software rasterizer that renders layered
sprites (base / tintable body / driver colour-channels / glass+specular).
Coordinates: X right, Y up, Z forward (left-handed). Units: metres.
"""
import numpy as np

# ---------------------------------------------------------------- materials
BODY, SKIN, SHIRT, HAT, GLASS, PLASTIC, RUBBER, CHROME, LIGHT, FABRIC, METAL, PAINT, MATTE = range(13)
#            ks    shin  kr    f0   (spec strength, shininess, env-reflect, fresnel0)
MAT = {
    BODY:    (0.55, 90, 0.30, 0.05),
    SKIN:    (0.05, 10, 0.00, 0.0),
    SHIRT:   (0.03, 8,  0.00, 0.0),
    HAT:     (0.05, 10, 0.00, 0.0),
    GLASS:   (0.0,  1,  0.0,  0.0),
    PLASTIC: (0.25, 30, 0.08, 0.04),
    RUBBER:  (0.05, 8,  0.0,  0.0),
    CHROME:  (1.0, 120, 0.85, 0.6),
    LIGHT:   (0.4,  60, 0.1,  0.05),
    FABRIC:  (0.02, 6,  0.0,  0.0),
    METAL:   (0.35, 40, 0.20, 0.2),
    PAINT:   (0.45, 70, 0.22, 0.05),
    MATTE:   (0.0,  1,  0.0,  0.0),
}
MAT_KS = np.array([MAT[i][0] for i in range(13)])
MAT_SH = np.array([MAT[i][1] for i in range(13)])
MAT_KR = np.array([MAT[i][2] for i in range(13)])
MAT_F0 = np.array([MAT[i][3] for i in range(13)])


class Part:
    def __init__(self, V, N, T, mat, col, emissive=0.0):
        self.V = np.asarray(V, float)
        self.N = np.asarray(N, float)
        self.T = np.asarray(T, np.int32)
        self.mat = mat
        self.col = np.array(col, float)
        self.emissive = emissive


def _norm(a):
    l = np.linalg.norm(a, axis=-1, keepdims=True)
    return a / np.maximum(l, 1e-12)


# ------------------------------------------------------------------ lofting
def loft(sections, mat, col, cap0=True, cap1=True, emissive=0.0):
    sec = [np.asarray(s, float) for s in sections]
    S, N = len(sec), len(sec[0])
    V = np.concatenate(sec, axis=0)
    tris = []
    for s in range(S - 1):
        for i in range(N):
            a = s * N + i
            b = s * N + (i + 1) % N
            c = (s + 1) * N + i
            d = (s + 1) * N + (i + 1) % N
            tris.append((a, b, c))
            tris.append((b, d, c))
    T = np.array(tris, np.int32)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    Nv = np.zeros_like(V)
    for k in range(3):
        np.add.at(Nv, T[:, k], fn)
    cent = np.repeat(np.array([s.mean(axis=0) for s in sec]), N, axis=0)
    d = V - cent
    flip = np.einsum('ij,ij->i', Nv, d) < 0
    Nv[flip] *= -1
    Nv = _norm(Nv)
    Vs, Ns, Ts = [V], [Nv], [T]
    off = len(V)
    for end in (0, 1):
        if (end == 0 and not cap0) or (end == 1 and not cap1):
            continue
        ring = sec[0] if end == 0 else sec[-1]
        nxt = sec[1] if end == 0 else sec[-2]
        c = ring.mean(axis=0)
        axis = _norm((c - nxt.mean(axis=0))[None, :])[0]
        if np.linalg.norm(c - nxt.mean(axis=0)) < 1e-9:
            continue
        cv = np.vstack([ring, c[None, :]])
        cn = np.tile(axis, (N + 1, 1))
        ct = [(i, (i + 1) % N, N) for i in range(N)]
        Vs.append(cv); Ns.append(cn); Ts.append(np.array(ct, np.int32) + off)
        off += N + 1
    return Part(np.vstack(Vs), np.vstack(Ns), np.vstack(Ts), mat, col, emissive)


def rrect(w, h, r, nc=4):
    r = max(1e-4, min(r, w / 2 - 1e-4, h / 2 - 1e-4))
    pts = []
    for cx, cy, a0 in [(w / 2 - r, -h / 2 + r, -90), (w / 2 - r, h / 2 - r, 0),
                       (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180)]:
        for i in range(nc + 1):
            a = np.radians(a0 + 90.0 * i / nc)
            pts.append((cx + r * np.cos(a), cy + r * np.sin(a)))
    return np.array(pts)


def sec_z(z, cx, cy, w, h, r, nc=4):
    p = rrect(w, h, r, nc)
    return np.stack([cx + p[:, 0], cy + p[:, 1], np.full(len(p), z)], 1)


def lofted(sections, mat, col, nc=4, **kw):
    """sections: list of (z, cx, cy, w, h, r) along Z."""
    return loft([sec_z(*s, nc=nc) for s in sections], mat, col, **kw)


def rbox(cx, cy, cz, w, h, d, mat, col, r=0.03, rz=0.03, nc=3, steps=3, **kw):
    """Box with rounded cross-section (r) and bevelled ends (rz) along Z."""
    r = min(r, w / 2 - 1e-3, h / 2 - 1e-3)
    rz = min(rz, d / 2 - 1e-3)
    secs = []
    for a in np.linspace(0, np.pi / 2, steps + 1):
        inset = rz * (1 - np.sin(a))
        z = cz - d / 2 + rz * (1 - np.cos(a))
        secs.append((z, cx, cy, w - 2 * inset, h - 2 * inset, max(r - inset, 1e-3)))
    for a in np.linspace(np.pi / 2, 0, steps + 1)[1:]:
        inset = rz * (1 - np.sin(a))
        z = cz + d / 2 - rz * (1 - np.cos(a))
        secs.append((z, cx, cy, w - 2 * inset, h - 2 * inset, max(r - inset, 1e-3)))
    return lofted(secs, mat, col, nc=nc, **kw)


def _basis(axis):
    axis = _norm(np.asarray(axis, float)[None, :])[0]
    t = np.array([0, 1, 0.0]) if abs(axis[1]) < 0.9 else np.array([1.0, 0, 0])
    u = _norm(np.cross(axis, t)[None, :])[0]
    v = np.cross(axis, u)
    return axis, u, v


def ring(c, axis, radius, n=20, ry=None):
    axis, u, v = _basis(axis)
    ry = radius if ry is None else ry
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return np.asarray(c)[None, :] + np.cos(a)[:, None] * radius * u[None, :] + np.sin(a)[:, None] * ry * v[None, :]


def cyl(p0, p1, r0, mat, col, r1=None, n=14, **kw):
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    r1 = r0 if r1 is None else r1
    ax = p1 - p0
    return loft([ring(p0, ax, r0, n), ring(p1, ax, r1, n)], mat, col, **kw)


def tube_profile(axis, c, profile, mat, col, n=28, **kw):
    """profile: list of (offset along axis, radius). For wheels/tyres."""
    axis, _, _ = _basis(axis)
    secs = [ring(np.asarray(c, float) + axis * o, axis, r, n) for o, r in profile]
    return loft(secs, mat, col, **kw)


def ellipsoid(c, rx, ry, rz, mat, col, nu=10, nv=16, cut=None, **kw):
    c = np.asarray(c, float)
    Vs, Ns, Ts = [], [], []
    lat = np.linspace(-np.pi / 2, np.pi / 2, nu + 1)
    lon = np.linspace(0, 2 * np.pi, nv, endpoint=False)
    for i, la in enumerate(lat):
        for lo in lon:
            n = np.array([np.cos(la) * np.cos(lo), np.sin(la), np.cos(la) * np.sin(lo)])
            Vs.append(c + n * np.array([rx, ry, rz]))
            nn = n / np.array([rx, ry, rz]) ** 1
            Ns.append(nn / np.linalg.norm(nn))
    for i in range(nu):
        for j in range(nv):
            a = i * nv + j; b = i * nv + (j + 1) % nv
            cc = (i + 1) * nv + j; d = (i + 1) * nv + (j + 1) % nv
            Ts += [(a, b, cc), (b, d, cc)]
    V, N, T = np.array(Vs), np.array(Ns), np.array(Ts, np.int32)
    if cut is not None:  # keep only triangles whose centroid satisfies cut(centroid)
        cen = V[T].mean(axis=1)
        T = T[np.array([cut(p) for p in cen])]
    return Part(V, N, T, mat, col, kw.get('emissive', 0.0))


def panel(p0, p1, p2, p3, mat, col, emissive=0.0):
    V = np.array([p0, p1, p2, p3], float)
    n = _norm(np.cross(V[1] - V[0], V[3] - V[0])[None, :])[0]
    return Part(V, np.tile(n, (4, 1)), [(0, 1, 2), (0, 2, 3)], mat, col, emissive)


def disc(c, normal, r, mat, col, n=24, emissive=0.0):
    c = np.asarray(c, float)
    ax, u, v = _basis(normal)
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    ring_ = c[None, :] + np.cos(a)[:, None] * r * u[None, :] + np.sin(a)[:, None] * r * v[None, :]
    V = np.vstack([ring_, c[None, :]])
    T = [(i, (i + 1) % n, n) for i in range(n)]
    return Part(V, np.tile(ax, (n + 1, 1)), T, mat, col, emissive)


def mirror_x(part):
    V = part.V.copy(); V[:, 0] *= -1
    N = part.N.copy(); N[:, 0] *= -1
    T = part.T[:, ::-1].copy()
    return Part(V, N, T, part.mat, part.col, part.emissive)


# ---------------------------------------------------------------- rendering
def env_color(ry):
    """Procedural street/sky environment, ry = reflection direction Y."""
    ry = np.asarray(ry)
    up = np.clip(ry, 0, 1) ** 0.6
    zen = np.array([0.30, 0.52, 0.85]); hor = np.array([0.92, 0.93, 0.90])
    gnd = np.array([0.30, 0.27, 0.24])
    sky = hor[None, :] * (1 - up[:, None]) + zen[None, :] * up[:, None]
    g = np.clip(-ry, 0, 1)[:, None] ** 0.5
    out = np.where((ry >= 0)[:, None], sky, hor[None, :] * (1 - g) * 0.55 + gnd[None, :] * g)
    return out


class Camera:
    def __init__(self, pos, target, fpx, W, H):
        self.pos = np.array(pos, float)
        f = _norm((np.array(target, float) - self.pos)[None, :])[0]
        r = _norm(np.cross([0, 1.0, 0], f)[None, :])[0]
        u = np.cross(f, r)
        self.f, self.r, self.u = f, r, u
        self.fpx, self.W, self.H = fpx, W, H

    def project(self, P):
        d = P - self.pos
        xc = d @ self.r; yc = d @ self.u; zc = d @ self.f
        zc = np.maximum(zc, 1e-3)
        return self.W / 2 + self.fpx * xc / zc, self.H / 2 - self.fpx * yc / zc, zc


LIGHT1 = _norm(np.array([[0.50, 0.80, -0.45]]))[0]   # key (from camera-right, above)
LIGHT2 = _norm(np.array([[-0.75, 0.30, -0.35]]))[0]  # fill (from left)


def _raster(parts, cam, zbuf, bufs, glass=False, zlimit=None, glass_cb=None):
    W, H = cam.W, cam.H
    for pi, part in enumerate(parts):
        sx, sy, zc = cam.project(part.V)
        T = part.T
        for t in range(len(T)):
            i0, i1, i2 = T[t]
            x0, y0, x1, y1, x2, y2 = sx[i0], sy[i0], sx[i1], sy[i1], sx[i2], sy[i2]
            minx = max(int(np.floor(min(x0, x1, x2))), 0); maxx = min(int(np.ceil(max(x0, x1, x2))), W - 1)
            miny = max(int(np.floor(min(y0, y1, y2))), 0); maxy = min(int(np.ceil(max(y0, y1, y2))), H - 1)
            if minx > maxx or miny > maxy:
                continue
            area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
            if abs(area) < 1e-9:
                continue
            xs = np.arange(minx, maxx + 1) + 0.5
            ys = (np.arange(miny, maxy + 1) + 0.5)[:, None]
            w0 = ((x1 - xs) * (y2 - ys) - (x2 - xs) * (y1 - ys)) / area
            w1 = ((x2 - xs) * (y0 - ys) - (x0 - xs) * (y2 - ys)) / area
            w2 = 1.0 - w0 - w1
            inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
            if not inside.any():
                continue
            iz0, iz1, iz2 = 1 / zc[i0], 1 / zc[i1], 1 / zc[i2]
            q = w0 * iz0 + w1 * iz1 + w2 * iz2
            z = 1.0 / np.maximum(q, 1e-9)
            sl = (slice(miny, maxy + 1), slice(minx, maxx + 1))
            lim = zbuf[sl] if zlimit is None else zlimit[sl]
            m = inside & (z < lim - (0 if not glass else 1e-4))
            if not m.any():
                continue
            a0, a1, a2 = (w0[m] * iz0 / q[m])[:, None], (w1[m] * iz1 / q[m])[:, None], (w2[m] * iz2 / q[m])[:, None]
            P = a0 * part.V[i0] + a1 * part.V[i1] + a2 * part.V[i2]
            Nn = _norm(a0 * part.N[i0] + a1 * part.N[i1] + a2 * part.N[i2])
            if glass:
                glass_cb(sl, m, P, Nn, part)
            else:
                zbuf[sl][m] = z[m]
                bufs['id'][sl][m] = part.mat
                bufs['pi'][sl][m] = pi
                bufs['P'][sl][m] = P
                bufs['N'][sl][m] = Nn


def _shade(P, N, mat, cols, emis, cam, ao_h=0.45):
    """Return (diffuse light scalar, rgb colour lit, spec rgb, spec alpha)."""
    V = _norm(cam.pos[None, :] - P)
    flip = (N * V).sum(1) < 0
    N = np.where(flip[:, None], -N, N)
    ndl1 = np.clip(N @ LIGHT1, 0, 1)
    ndl2 = np.clip(N @ LIGHT2, 0, 1)
    sky_amb = 0.38 + 0.22 * (N[:, 1] * 0.5 + 0.5)
    # cheap occlusion: low + downward facing surfaces get darker
    ao = np.clip(0.55 + 0.45 * np.clip(P[:, 1] / ao_h, 0, 1), 0, 1) * np.clip(0.75 + 0.25 * (N[:, 1] * 0.5 + 0.5) * 2, 0.55, 1)
    light = (0.78 * ndl1 + 0.20 * ndl2 + sky_amb) * ao
    H = _norm(V + LIGHT1[None, :])
    ndh = np.clip((N * H).sum(1), 0, 1)
    ks, sh, kr, f0 = MAT_KS[mat], MAT_SH[mat], MAT_KR[mat], MAT_F0[mat]
    spec = ks * ndh ** sh * (ndl1 > 0)
    ndv = np.clip((N * V).sum(1), 0, 1)
    fres = f0 + (1 - f0) * (1 - ndv) ** 5
    Rr = 2 * ndv[:, None] * N - V
    envc = env_color(Rr[:, 1])
    refl = kr * fres
    return light, N, V, spec, envc, refl, ndv


def render(parts, cam, glass_parts=None, ss=2, body_dark=0.20):
    W, H = cam.W * ss, cam.H * ss
    c2 = Camera(cam.pos, cam.pos + cam.f, cam.fpx * ss, W, H)
    c2.f, c2.r, c2.u = cam.f, cam.r, cam.u
    zbuf = np.full((H, W), np.inf)
    bufs = {'id': np.full((H, W), -1, np.int16), 'pi': np.full((H, W), -1, np.int16),
            'P': np.zeros((H, W, 3)), 'N': np.zeros((H, W, 3))}
    _raster(parts, c2, zbuf, bufs)
    op = np.isfinite(zbuf)
    ids = bufs['id']
    idx = np.where(op)
    P = bufs['P'][idx]; N = bufs['N'][idx]; mid = ids[idx].astype(int); pidx = bufs['pi'][idx].astype(int)
    col = np.array([parts[i].col for i in pidx]) if len(pidx) else np.zeros((0, 3))
    emis = np.array([parts[i].emissive for i in pidx]) if len(pidx) else np.zeros(0)
    light, Nf, V, spec, envc, refl, ndv = _shade(P, N, mid, col, emis, c2)

    # linear-ish lighting -> display
    lit = np.clip(light, 0, 1.25)
    rgb = (col ** 2.2) * lit[:, None]
    rgb = rgb + (emis[:, None] * (col ** 2.2))
    rgb = np.clip(rgb, 0, 1) ** (1 / 2.2)

    base = np.zeros((H, W, 4)); body = np.zeros((H, W, 4)); drv = np.zeros((H, W, 4)); top = np.zeros((H, W, 4))
    shade_gray = np.clip((np.clip(light, 0, 1.2) / 1.15) ** (1 / 1.6), 0, 1)

    is_body = mid == BODY
    is_drv = (mid == SKIN) | (mid == SHIRT) | (mid == HAT)
    out_rgb = rgb.copy()
    out_rgb[is_body] = body_dark
    out_rgb[is_drv] = 0.28
    base[idx[0], idx[1], 0:3] = out_rgb
    base[idx[0], idx[1], 3] = 1.0

    bi = np.where(is_body)[0]
    body[idx[0][bi], idx[1][bi], 0:3] = shade_gray[bi][:, None]
    body[idx[0][bi], idx[1][bi], 3] = 1.0
    for m, ch in ((SKIN, 0), (SHIRT, 1), (HAT, 2)):
        sel = np.where(mid == m)[0]
        drv[idx[0][sel], idx[1][sel], ch] = shade_gray[sel]
        drv[idx[0][sel], idx[1][sel], 3] = 1.0

    # specular + environment sheen (premultiplied, white-ish)
    sa = np.clip(spec + refl * (envc.mean(1)), 0, 0.95)
    sa = np.where(mid == RUBBER, 0, sa)
    srgb = np.clip(envc * 0.6 + 0.4, 0, 1)
    top[idx[0], idx[1], 0:3] = srgb * sa[:, None]
    top[idx[0], idx[1], 3] = sa

    # glass pass (far -> near), blended over spec layer
    if glass_parts:
        order = sorted(glass_parts, key=lambda p: -float(c2.project(p.V)[2].mean()))

        def cb(sl, m, P_, N_, part):
            Vv = _norm(c2.pos[None, :] - P_)
            Nn = np.where(((N_ * Vv).sum(1) < 0)[:, None], -N_, N_)
            ndv_ = np.clip((Nn * Vv).sum(1), 0, 1)
            fr = 0.04 + 0.96 * (1 - ndv_) ** 4
            Rr = 2 * ndv_[:, None] * Nn - Vv
            ec = env_color(Rr[:, 1])
            streak = np.clip(1 - np.abs(((P_[:, 0] * 0.9 + P_[:, 1] * 0.7) % 0.6) - 0.3) / 0.07, 0, 1) * 0.16
            a = np.clip(0.30 + 0.55 * fr + streak, 0, 0.9)
            gc = part.col[None, :] * (1 - fr[:, None]) + ec * fr[:, None]
            gc = np.clip(gc + streak[:, None] * 0.8, 0, 1)
            cur = top[sl]
            sub = cur[m]
            newa = a + sub[:, 3] * (1 - a)
            newrgb = gc * a[:, None] + sub[:, 0:3] * (1 - a)[:, None]
            tmp = np.concatenate([newrgb, newa[:, None]], axis=1)
            cur[m] = tmp
            top[sl] = cur
        _raster(order, c2, zbuf, bufs, glass=True, zlimit=zbuf, glass_cb=cb)

    def down(layer):
        L = layer.reshape(cam.H, ss, cam.W, ss, 4).mean(axis=(1, 3))
        return L

    outs = {}
    for name, layer in (('base', base), ('body', body), ('drv', drv), ('top', top)):
        # layers hold straight colour in rgb for base/body/drv, premultiplied for top
        if name != 'top':
            pre = layer.copy()
            pre[..., 0:3] *= pre[..., 3:4]
        else:
            pre = layer
        d = down(pre)
        a = d[..., 3:4]
        rgbs = np.where(a > 1e-4, d[..., 0:3] / np.maximum(a, 1e-4), 0)
        outs[name] = np.concatenate([np.clip(rgbs, 0, 1), a], axis=2)
    return outs


def rot_y(part, yaw_deg, pivot):
    """Rotate a part around vertical axis through pivot (x,z). Positive yaw turns right."""
    a = np.radians(yaw_deg)
    ca, sa = np.cos(a), np.sin(a)
    px, pz = pivot

    def rot(v, trans):
        x = v[:, 0] - (px if trans else 0); z = v[:, 2] - (pz if trans else 0)
        nx = x * ca + z * sa; nz = -x * sa + z * ca
        out = v.copy()
        out[:, 0] = nx + (px if trans else 0); out[:, 2] = nz + (pz if trans else 0)
        return out
    return Part(rot(part.V, True), rot(part.N, False), part.T, part.mat, part.col, part.emissive)


def filter_tris(part, keep):
    """Keep only triangles whose centroid satisfies keep(centroid)->bool (used for arches / half shells)."""
    cen = part.V[part.T].mean(axis=1)
    mask = np.array([keep(p) for p in cen])
    return Part(part.V, part.N, part.T[mask], part.mat, part.col, part.emissive)
