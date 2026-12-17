"""Realistic-looking cars (v2): smooth lofted shells, proper glasshouse with pillars, lamps, grilles, alloy wheels
with tread.  Same kit3d primitives / material categories as models.py, so export_models.py needs no changes.
Z = forward in the kit (rear axle at z = 0), the exporter mirrors it for Godot."""
import numpy as np
from kit3d import *
from models import rgb, _plate, NEUTRAL, TAIL, AMBER, CHR, GLASSC

# ---- mobile budget: lighter tessellation for every small part (a bevelled rbox was ~220 triangles, a cylinder ~28)
_rbox, _cyl, _ell, _disc = rbox, cyl, ellipsoid, disc
def rbox(*a, **k):
    k.setdefault('steps', 1); k.setdefault('nc', 2)
    return _rbox(*a, **k)
def cyl(*a, **k):
    k.setdefault('n', 8)
    return _cyl(*a, **k)
def ellipsoid(*a, **k):
    k.setdefault('nu', 5); k.setdefault('nv', 8)
    return _ell(*a, **k)
def disc(*a, **k):
    k['n'] = min(k.get('n', 24), 14)
    return _disc(*a, **k)

DARK = rgb('0b0d10'); TRIM = rgb('1b1c1f'); RUB = rgb('151515'); ALLOY = rgb('b9bfc6'); BRAKE = rgb('3b3d41')
HEAD = rgb('f4f6ff')


# ----------------------------------------------------------------------------------------------- wheels
def wheel(P, x, y, z, r, wd, offroad=False, rim='alloy'):
    """tyre (tread blocks, sidewall) + alloy rim with 5 spokes + hub + brake disc. Centred on the axle."""
    n = 18 if r < 0.45 else 22
    if offroad:
        prof = [(-wd / 2, r * 0.72), (-wd / 2 + 0.02, r * 0.90), (-wd * 0.46, r * 0.985)]
        k = 5
        for i in range(k):
            o = -wd * 0.36 + i * (wd * 0.72 / (k - 1))
            prof += [(o - wd * 0.045, r * 0.955), (o, r), (o + wd * 0.045, r * 0.955)]
        prof += [(wd * 0.46, r * 0.985), (wd / 2 - 0.02, r * 0.90), (wd / 2, r * 0.72)]
    else:
        prof = [(-wd / 2, r * 0.70), (-wd / 2 + 0.012, r * 0.88), (-wd * 0.40, r * 0.985), (-wd * 0.12, r),
                (wd * 0.12, r), (wd * 0.40, r * 0.985),
                (wd / 2 - 0.012, r * 0.88), (wd / 2, r * 0.70)]
    P.append(tube_profile((1, 0, 0), (x, y, z), prof, RUBBER, RUB, n=n))
    rc = {'alloy': ALLOY, 'black': rgb('1c1d20'), 'gold': rgb('c9a227')}[rim]
    side = 1 if x > 0 else -1
    for sg in (-1, 1):
        xo = x + sg * (wd / 2 - 0.012)
        P.append(disc((xo, y, z), (sg, 0, 0), r * 0.70, METAL, rgb('141517'), n=24))      # dark barrel behind spokes
        P.append(disc((xo + sg * 0.004, y, z), (sg, 0, 0), r * 0.69, METAL, rc, n=24) if False else disc((x + sg * (wd / 2 - 0.004), y, z), (sg, 0, 0), r * 0.50, METAL, rc, n=24))
        if sg == side or True:
            for a in np.linspace(0, 2 * np.pi, 5, endpoint=False) + 0.3:
                p1 = (x + sg * (wd / 2 - 0.002), y + np.cos(a) * r * 0.66, z + np.sin(a) * r * 0.66)
                P.append(cyl((x + sg * (wd / 2 - 0.002), y, z), p1, r * 0.075, METAL, rc, n=4))
        P.append(disc((x + sg * (wd / 2 + 0.004), y, z), (sg, 0, 0), r * 0.13, CHROME, CHR, n=12))
    P.append(tube_profile((1, 0, 0), (x, y, z), [(-wd * 0.28, r * 0.52), (wd * 0.28, r * 0.52)], METAL, BRAKE, n=24))   # brake disc


def arches(P, xs, zs, r, half_w, lift=1.12):
    """dark wheel-arch shadows on the flanks (the body is a closed shell, so we paint the cut-out)."""
    for x in xs:
        s = 1 if x > 0 else -1
        for z in zs:
            P.append(disc((s * (half_w + 0.004), r, z), (s, 0, 0), r * lift, MATTE, rgb('08090b'), n=28))


# ----------------------------------------------------------------------------------------------- generic car
def _end_cap(ring_pts, mat, col):
    """flat two-sided cap for the open ends of a lofted shell (the kit's own caps can face inwards)."""
    c = ring_pts.mean(axis=0)
    n = len(ring_pts)
    V = np.vstack([ring_pts, c[None, :]])
    T = [(i, (i + 1) % n, n) for i in range(n)] + [((i + 1) % n, i, n) for i in range(n)]
    nz = np.array([0, 0, 1.0])
    return Part(V, np.tile(nz, (n + 1, 1)), T, mat, col)


def shell(rows, col=NEUTRAL):
    """rows: (z, top, bottom, width, corner radius) -> smooth body shell, closed at both ends."""
    secs = [(z, 0.0, (t + b) / 2, w, t - b, r) for z, t, b, w, r in rows]
    parts = [lofted(secs, BODY, col, nc=4, cap0=False, cap1=False)]
    for s_ in (secs[0], secs[-1]):
        parts.append(_end_cap(sec_z(*s_, nc=4), BODY, col))
    return parts


def glasshouse(P, G, belt, secs, interior=True):
    """secs: (z, top, width). Tinted glass volume + dark interior + body coloured roof skin is added by the caller."""
    gs = [(z, 0.0, (belt + t) / 2, w, max(t - belt, 0.02), 0.07) for z, t, w in secs]
    G.append(lofted(gs, GLASS, GLASSC, nc=5))
    if interior:
        ins = [(z, 0.0, (belt + t - 0.03) / 2, w - 0.12, max(t - 0.03 - belt, 0.02), 0.05) for z, t, w in secs]
        P.append(lofted(ins, MATTE, rgb('15171a'), nc=4))


def lamp_front(P, x, y, z, w=0.42, h=0.11, d=0.10):
    P.append(rbox(x, y, z, w, h, d, LIGHT, HEAD, r=0.045, rz=0.03, emissive=0.35))
    P.append(rbox(x, y - h * 0.5 - 0.012, z + 0.01, w * 0.9, 0.018, d * 0.8, CHROME, CHR, r=0.008, rz=0.006))
    P.append(rbox(x * 0.93, y - 0.01, z - 0.02, w * 0.5, h * 0.55, d * 0.9, MATTE, rgb('25282d'), r=0.03, rz=0.02))


def build_car(kind='sedan', taxi=False):
    P, G = [], []
    if kind == 'sedan':
        zr, zf, wb, W, belt, rw = -1.00, 3.86, 2.80, 1.84, 0.97, 0.33
        rows = [(-1.00, 0.84, 0.44, 1.60, 0.10), (-0.96, 0.93, 0.34, 1.74, 0.14), (-0.80, 0.99, 0.30, 1.82, 0.19),
                (-0.40, 1.01, 0.28, 1.84, 0.22), (0.60, 0.97, 0.28, 1.85, 0.22), (1.85, 0.99, 0.28, 1.85, 0.22),
                (2.60, 0.92, 0.28, 1.83, 0.22), (3.40, 0.83, 0.30, 1.79, 0.20), (3.80, 0.70, 0.32, 1.70, 0.15),
                (3.86, 0.58, 0.38, 1.58, 0.10)]
        gh = [(-0.34, belt + 0.02, 1.62), (0.10, 1.40, 1.50), (0.55, 1.44, 1.52), (1.10, 1.45, 1.52), (1.45, 1.35, 1.58), (1.92, belt + 0.02, 1.66)]
        roof = (0.10, 1.10, 1.455, 1.40)
        wheels = ((-0.80, 0.80), (0.0, wb), rw, 0.225)
        hl, tl = (0.62, 0.745, 3.74), (0.64, 0.92, -0.93)
    elif kind == 'hatch':
        zr, zf, wb, W, belt, rw = -0.85, 3.45, 2.62, 1.80, 0.93, 0.31
        rows = [(-0.85, 0.80, 0.44, 1.56, 0.10), (-0.80, 0.93, 0.34, 1.70, 0.14), (-0.55, 1.00, 0.30, 1.78, 0.19),
                (0.30, 0.97, 0.28, 1.80, 0.22), (1.80, 0.96, 0.28, 1.80, 0.22), (2.50, 0.88, 0.28, 1.79, 0.21),
                (3.15, 0.80, 0.30, 1.74, 0.19), (3.40, 0.68, 0.32, 1.66, 0.14), (3.45, 0.56, 0.38, 1.54, 0.10)]
        gh = [(-0.80, belt + 0.02, 1.62), (-0.30, 1.41, 1.50), (0.35, 1.45, 1.50), (0.95, 1.43, 1.50), (1.30, 1.33, 1.56), (1.78, belt + 0.02, 1.64)]
        roof = (-0.28, 0.95, 1.47, 1.40)
        wheels = ((-0.78, 0.78), (0.0, wb), rw, 0.205)
        hl, tl = (0.60, 0.72, 3.34), (0.66, 0.96, -0.80)
    elif kind == 'suv':
        zr, zf, wb, W, belt, rw = -1.05, 4.05, 2.85, 1.95, 1.12, 0.40
        rows = [(-1.05, 0.98, 0.50, 1.72, 0.10), (-1.00, 1.10, 0.40, 1.88, 0.14), (-0.85, 1.16, 0.36, 1.94, 0.17),
                (0.0, 1.18, 0.34, 1.95, 0.18), (2.0, 1.16, 0.34, 1.95, 0.18), (2.55, 1.10, 0.34, 1.94, 0.18),
                (3.40, 1.04, 0.36, 1.90, 0.17), (3.95, 0.96, 0.38, 1.84, 0.14), (4.05, 0.78, 0.46, 1.70, 0.10)]
        gh = [(-0.95, 1.20, 1.70), (-0.90, 1.88, 1.68), (-0.2, 1.92, 1.72), (1.55, 1.92, 1.72), (1.90, 1.80, 1.74), (2.22, belt + 0.02, 1.78)]
        roof = (-0.9, 1.9, 1.94, 1.64)
        wheels = ((-0.85, 0.85), (0.0, wb), rw, 0.26)
        hl, tl = (0.70, 0.90, 3.95), (0.74, 1.12, -1.0)
    elif kind == 'van':
        zr, zf, wb, W, belt, rw = -1.15, 3.85, 2.95, 1.90, 1.04, 0.34
        rows = [(-1.15, 1.18, 0.46, 1.70, 0.10), (-1.10, 1.45, 0.38, 1.84, 0.16), (-0.7, 1.80, 0.32, 1.90, 0.18),
                (0.0, 1.92, 0.30, 1.90, 0.18), (1.8, 1.92, 0.30, 1.90, 0.18), (2.70, 1.88, 0.30, 1.90, 0.18),
                (3.30, 1.30, 0.32, 1.88, 0.18), (3.78, 0.98, 0.36, 1.82, 0.15), (3.85, 0.80, 0.42, 1.68, 0.10)]
        gh = [(2.55, 1.02, 1.76), (3.05, 1.52, 1.76), (3.35, 1.60, 1.76)]
        roof = None
        wheels = ((-0.82, 0.82), (0.0, wb), rw, 0.22)
        hl, tl = (0.68, 0.84, 3.76), (0.78, 1.20, -1.12)
    half_w = W / 2
    P.extend(shell(rows))
    # underbody
    P.append(rbox(0, 0.27, (zr + zf) / 2, W * 0.80, 0.10, zf - zr - 0.3, MATTE, rgb('0a0a0c'), r=0.02, rz=0.02))
    if kind != 'van':
        glasshouse(P, G, belt, gh)
        zA, zB, y, wr = roof
        P.append(rbox(0, y, (zA + zB) / 2, wr, 0.045, zB - zA, BODY, NEUTRAL, r=0.02, rz=0.05))     # roof skin
        for s in (-1, 1):
            # A / B / C pillars
            zg0 = gh[-1][0]; zg1 = gh[0][0]
            P.append(cyl((s * (W * 0.40), belt, gh[-2][0] + 0.35), (s * (wr / 2 - 0.02), y - 0.01, zB - 0.05), 0.045, BODY, NEUTRAL, n=8))
            P.append(cyl((s * (W * 0.40), belt, gh[1][0] - 0.12 if kind != 'hatch' else gh[1][0] - 0.2), (s * (wr / 2 - 0.02), y - 0.01, zA + 0.05), 0.06, BODY, NEUTRAL, n=8))
            mid = (zA + zB) / 2 + 0.05
            P.append(cyl((s * (W * 0.405), belt + 0.01, mid), (s * (wr / 2 + 0.005), y - 0.02, mid), 0.032, PLASTIC, TRIM, n=8))
        if kind == 'suv':
            for s in (-1, 1):
                P.append(cyl((s * 0.74, y + 0.05, -0.8), (s * 0.74, y + 0.05, 1.9), 0.022, CHROME, rgb('2a2c30'), n=8))
                for zz in (-0.4, 0.5, 1.4):
                    P.append(cyl((s * 0.74, y, zz), (s * 0.74, y + 0.05, zz), 0.02, METAL, rgb('2a2c30'), n=6))
        if kind == 'hatch':
            P.append(rbox(0, y - 0.04, zA - 0.18, 1.36, 0.05, 0.26, BODY, NEUTRAL, r=0.02, rz=0.05))     # roof spoiler
        if kind == 'sedan':
            P.append(rbox(0, 1.015, -0.78, 1.30, 0.03, 0.22, BODY, NEUTRAL, r=0.012, rz=0.04))           # boot spoiler lip
    else:
        # van: big windscreen + side windows band
        G.append(lofted([(2.60, 0.0, 1.50, 1.72, 0.12, 0.05), (3.05, 0.0, 1.62, 1.74, 0.50, 0.05), (3.32, 0.0, 1.72, 1.76, 0.30, 0.05)], GLASS, GLASSC, nc=3))
        for s in (-1, 1):
            G.append(panel((s * 0.955, 1.30, 2.45), (s * 0.955, 1.30, 3.20), (s * 0.945, 1.68, 3.20), (s * 0.945, 1.68, 2.45), GLASS, GLASSC))
            for z0, z1 in [(-0.75, -0.05), (0.15, 0.95), (1.05, 1.85)]:
                G.append(panel((s * 0.955, 1.30, z0), (s * 0.955, 1.30, z1), (s * 0.955, 1.72, z1), (s * 0.955, 1.72, z0), GLASS, GLASSC)) if s > 0 else \
                    G.append(panel((s * 0.955, 1.30, z1), (s * 0.955, 1.30, z0), (s * 0.955, 1.72, z0), (s * 0.955, 1.72, z1), GLASS, GLASSC))
        # rear window
        G.append(panel((-0.65, 1.30, -1.135), (0.65, 1.30, -1.135), (0.65, 1.72, -1.135), (-0.65, 1.72, -1.135), GLASS, GLASSC))
        P.append(rbox(0, 1.95, 0.9, 1.0, 0.09, 1.3, PAINT, rgb('dcdcdc'), r=0.04, rz=0.1))            # roof vent
        P.append(rbox(0, 0.92, (zr + zf) / 2, W + 0.01, 0.07, zf - zr - 0.4, PAINT, rgb('1e5fb8'), r=0.02, rz=0.03))   # stripe
    # --- bumpers and lower trim
    P.append(rbox(0, 0.42, zr + 0.03, W * 0.93, 0.26, 0.17, PLASTIC, TRIM, r=0.07, rz=0.07))
    P.append(rbox(0, 0.40, zf - 0.03, W * 0.94, 0.28 if kind != 'suv' else 0.34, 0.20, PLASTIC, TRIM, r=0.08, rz=0.07))
    for s in (-1, 1):
        P.append(rbox(s * half_w * 0.995, 0.36, (zr + zf) / 2, 0.035, 0.12, wb + 0.5, PLASTIC, TRIM, r=0.012, rz=0.04))   # side sills
    # --- front end
    hx, hy, hz = hl
    gy = hy - 0.14
    P.append(rbox(0, gy, zf - 0.03, 0.98 if kind != 'suv' else 1.05, 0.19 if kind != 'van' else 0.15, 0.06, MATTE, rgb('0c0d0f'), r=0.04, rz=0.02))   # grille
    for k in range(4 if kind != 'suv' else 5):
        P.append(rbox(0, gy - 0.075 + k * (0.15 / (3 if kind != 'suv' else 4)), zf + 0.0, 0.92 if kind != 'suv' else 1.0, 0.016, 0.03, CHROME, CHR, r=0.006, rz=0.006))
    P.append(rbox(0, gy + 0.115, zf - 0.04, 1.06 if kind != 'suv' else 1.12, 0.03, 0.04, CHROME, CHR, r=0.01, rz=0.008))
    P.append(rbox(0, 0.38, zf + 0.03, 0.62, 0.11, 0.06, MATTE, rgb('08090b'), r=0.03, rz=0.02))             # lower intake
    for s in (-1, 1):
        lamp_front(P, s * hx, hy, zf - 0.07, 0.38 if kind != 'van' else 0.30, 0.10, 0.10)
        P.append(ellipsoid((s * (hx - 0.05), 0.40, zf - 0.02), 0.07, 0.04, 0.03, LIGHT, rgb('fff6d8'), emissive=0.25))   # fog lamp
        # mirrors
        mz = gh[-1][0] - 0.28 if kind != 'van' else 2.65
        P.append(rbox(s * (half_w + 0.10), belt + 0.13, mz, 0.12, 0.10, 0.20, BODY, NEUTRAL, r=0.04, rz=0.06))
        P.append(cyl((s * (half_w - 0.02), belt + 0.08, mz + 0.03), (s * (half_w + 0.06), belt + 0.11, mz), 0.012, PLASTIC, TRIM, n=6))
        # door handles + door seams
        for dz in ((0.45, 1.35) if kind != 'van' else (1.0,)):
            P.append(rbox(s * (half_w + 0.004), belt - 0.05, dz, 0.012, 0.025, 0.14, CHROME, CHR, r=0.005, rz=0.005))
        P.append(rbox(s * (half_w + 0.002), 0.64, gh[-2][0] + 0.45 if kind != 'van' else 2.55, 0.008, 0.62, 0.012, MATTE, rgb('15161a'), r=0.003, rz=0.003))
    # --- rear end
    tx, ty, tz = tl
    for s in (-1, 1):
        P.append(rbox(s * tx, ty, zr + 0.055, 0.46 if kind != 'van' else 0.14, 0.12 if kind != 'van' else 0.50, 0.06, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
    P.append(rbox(0, ty, zr + 0.05, 0.02, 0.04, 0.02, MATTE, rgb('1a1a1a'))) if False else None
    _plate(P, 0, 0.60 if kind != 'suv' else 0.70, zr - 0.005, 0.5, 0.12)
    # --- wheels + arches
    xs, zs, r, wd = wheels
    for x in xs:
        for z in zs:
            wheel(P, x, r, z, r, wd, rim='alloy')
    arches(P, xs, zs, r, half_w if kind != 'van' else half_w)
    if taxi:
        P.append(rbox(0, 1.50, (roof[0] + roof[1]) / 2, 0.58, 0.15, 0.26, LIGHT, rgb('ffd54a'), r=0.04, rz=0.04, emissive=0.4))
        P.append(rbox(0, 0.80, 1.4, W + 0.012, 0.05, 2.8, PAINT, rgb('f2b705'), r=0.01, rz=0.02))       # taxi stripe
    # --- kind specific
    if kind == 'suv':
        # spare wheel on the tailgate
        P.append(tube_profile((0, 0, 1), (0, 1.02, zr - 0.10), [(-0.11, 0.31), (-0.10, 0.35), (0.10, 0.35), (0.11, 0.31)], RUBBER, RUB, n=30))
        P.append(disc((0, 1.02, zr - 0.215), (0, 0, -1), 0.22, METAL, ALLOY, n=20))
        P.append(rbox(0, 0.52, zf + 0.02, 1.5, 0.05, 0.12, METAL, rgb('3a3c40'), r=0.02, rz=0.03))          # skid plate
    if kind == 'sedan':
        P.append(rbox(0, 0.995, zr + 0.35, 0.4, 0.025, 0.03, CHROME, CHR, r=0.01, rz=0.008))
    cz = (zr + zf) / 2
    lo_y = 0.0
    info = dict(pivot=(0.0, cz), width=W + 0.3, center_z=cz, cam=dict(dist=7.6, h=2.55, ty=0.85))
    return P, G, info


def build_sedan3(): return build_car('sedan')
def build_taxi3(): return build_car('sedan', taxi=True)
def build_hatch3(): return build_car('hatch')
def build_suv3(): return build_car('suv')
def build_microbus3(): return build_car('van')


# ----------------------------------------------------------------------------------------------- pickup
def build_pickup3():
    """Double-cab off-road pickup: lifted, big mud tyres, fender flares, bull bar, roof light bar, bed with roll bar."""
    P, G = [], []
    zr, zf, wb, W, rw, wdt = -1.35, 3.95, 3.10, 1.92, 0.46, 0.31
    belt = 1.18
    rows = [(-1.35, 1.02, 0.62, 1.78, 0.09), (-1.30, 1.08, 0.52, 1.88, 0.13), (-1.2, 1.10, 0.50, 1.92, 0.14),
            (0.35, 1.10, 0.50, 1.92, 0.14), (0.50, 1.18, 0.46, 1.92, 0.20), (2.30, 1.18, 0.46, 1.92, 0.20),
            (2.55, 1.12, 0.46, 1.90, 0.20), (3.30, 1.08, 0.48, 1.88, 0.20), (3.80, 1.00, 0.52, 1.82, 0.16), (3.95, 0.84, 0.56, 1.70, 0.12)]
    P.extend(shell(rows))
    # cargo bed: floor + inner walls (hollow look) + roll bar
    P.append(rbox(0, 1.06, -0.45, 1.60, 0.05, 1.70, MATTE, rgb('18191b'), r=0.01, rz=0.01))
    P.append(rbox(0, 1.14, -1.28, 1.86, 0.10, 0.06, BODY, NEUTRAL, r=0.03, rz=0.02))
    for s in (-1, 1):
        P.append(rbox(s * 0.93, 1.13, -0.45, 0.06, 0.10, 1.90, BODY, NEUTRAL, r=0.025, rz=0.03))
        P.append(cyl((s * 0.78, 1.10, 0.38), (s * 0.78, 1.62, 0.38), 0.028, METAL, rgb('1b1c1f'), n=8))      # headache rack
    P.append(cyl((-0.78, 1.62, 0.38), (0.78, 1.62, 0.38), 0.028, METAL, rgb('1b1c1f'), n=8))
    # cab
    gh = [(0.62, 1.50, 1.66), (0.70, 1.84, 1.62), (1.30, 1.90, 1.62), (1.95, 1.84, 1.64), (2.30, 1.55, 1.70), (2.50, belt + 0.04, 1.78)]
    glasshouse(P, G, belt, gh)
    P.append(rbox(0, 1.915, 1.28, 1.52, 0.05, 1.34, BODY, NEUTRAL, r=0.02, rz=0.05))
    for s in (-1, 1):
        P.append(cyl((s * 0.84, belt, 2.38), (s * 0.78, 1.90, 1.95), 0.05, BODY, NEUTRAL, n=8))
        P.append(cyl((s * 0.86, belt, 0.60), (s * 0.78, 1.90, 0.72), 0.06, BODY, NEUTRAL, n=8))
        P.append(cyl((s * 0.89, belt + 0.01, 1.35), (s * 0.80, 1.90, 1.32), 0.034, PLASTIC, TRIM, n=8))
    # roof light bar (LED pods)
    P.append(rbox(0, 2.02, 1.78, 1.30, 0.07, 0.20, METAL, rgb('141518'), r=0.02, rz=0.03))
    for i in range(8):
        P.append(rbox(-0.55 + i * 0.157, 2.03, 1.89, 0.12, 0.055, 0.03, LIGHT, rgb('fff3d2'), r=0.02, rz=0.01, emissive=0.45))
    for s in (-1, 1):
        P.append(cyl((s * 0.5, 1.92, 1.78), (s * 0.5, 2.0, 1.78), 0.02, METAL, rgb('141518'), n=6))
    # fender flares + front end
    for s in (-1, 1):
        for z in (0.0, wb):
            P.append(tube_profile((1, 0, 0), (s * (W / 2 + 0.035), rw, z), [(-0.04, rw * 1.28), (0.04, rw * 1.28)], BODY, NEUTRAL, n=28, cap0=False, cap1=False)) if False else None
            P.append(rbox(s * (W / 2 + 0.02), rw * 2.05, z, 0.10, 0.07, rw * 2.5, PLASTIC, TRIM, r=0.03, rz=0.09))
    P.append(rbox(0, 0.72, zf - 0.03, 1.12, 0.30, 0.07, MATTE, rgb('0c0d0f'), r=0.04, rz=0.02))
    for k in range(3):
        P.append(rbox(0, 0.62 + k * 0.10, zf + 0.0, 1.05, 0.03, 0.03, CHROME, CHR, r=0.01, rz=0.01))
    P.append(rbox(0, 0.62, zf - 0.02, 1.7, 0.11, 0.10, PLASTIC, TRIM, r=0.04, rz=0.04))
    # bull bar
    for s in (-1, 1):
        P.append(cyl((s * 0.62, 0.50, zf + 0.12), (s * 0.62, 1.02, zf + 0.12), 0.034, CHROME, rgb('9aa0a6'), n=10))
        P.append(cyl((s * 0.62, 0.52, zf + 0.12), (s * 0.82, 0.52, zf - 0.02), 0.034, CHROME, rgb('9aa0a6'), n=10))
        lamp_front(P, s * 0.68, 0.98, zf - 0.07, 0.40, 0.12, 0.10)
        P.append(cyl((s * 0.72, 0.37, zf - 0.06), (s * 0.72, 0.37, zf + 0.18), 0.055, METAL, rgb('2a2c30'), n=10))   # tow hook points
    P.append(cyl((-0.62, 1.02, zf + 0.12), (0.62, 1.02, zf + 0.12), 0.034, CHROME, rgb('9aa0a6'), n=10))
    P.append(rbox(0, 0.52, zf + 0.05, 1.5, 0.06, 0.12, METAL, rgb('3a3c40'), r=0.02, rz=0.03))                  # skid plate
    P.append(rbox(0.0, 0.76, zf + 0.20, 0.60, 0.07, 0.04, LIGHT, rgb('fff3d2'), r=0.02, rz=0.01, emissive=0.3))  # winch / spot
    # rear
    for s in (-1, 1):
        P.append(rbox(s * 0.82, 1.00, zr + 0.05, 0.20, 0.30, 0.06, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
        P.append(rbox(s * (W / 2 - 0.0), 0.80, 1.35, 0.008, 0.70, 0.012, MATTE, rgb('15161a'), r=0.003, rz=0.003))
        P.append(rbox(s * (W / 2 + 0.004), belt - 0.06, 1.55, 0.012, 0.025, 0.15, CHROME, CHR, r=0.005, rz=0.005))
        P.append(rbox(s * (W / 2 + 0.11), belt + 0.16, 2.30, 0.12, 0.12, 0.22, BODY, NEUTRAL, r=0.04, rz=0.06))
    _plate(P, 0, 0.75, zr - 0.005, 0.52, 0.13)
    P.append(rbox(0, 0.70, zr + 0.03, 1.80, 0.18, 0.12, PLASTIC, TRIM, r=0.05, rz=0.05))
    for s in (-1, 1):
        P.append(rbox(s * (W / 2 * 0.99), 0.46, (zr + zf) / 2, 0.04, 0.16, wb + 0.7, PLASTIC, TRIM, r=0.015, rz=0.05))   # step rails
    P.append(rbox(0, 0.36, (zr + zf) / 2, W * 0.78, 0.10, zf - zr - 0.3, MATTE, rgb('0a0a0c'), r=0.02, rz=0.02))
    for x in (-0.83, 0.83):
        for z in (0.0, wb):
            wheel(P, x, rw, z, rw, wdt, offroad=True, rim='alloy')
    arches(P, (-0.83, 0.83), (0.0, wb), rw, W / 2, lift=1.14)
    cz = (zr + zf) / 2
    return P, G, dict(pivot=(0.0, cz), width=W + 0.4, center_z=cz, cam=dict(dist=8.0, h=2.9, ty=1.0))


# ----------------------------------------------------------------------------------------------- city bus (low floor)
_FONT = {  # 5x7 LED font for the destination board
 '0': ["01110", "10001", "10011", "10101", "11001", "10001", "01110"], '1': ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
 '2': ["01110", "10001", "00001", "00110", "01000", "10000", "11111"], '3': ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
 '4': ["00010", "00110", "01010", "10010", "11111", "00010", "00010"], '5': ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
 '6': ["00110", "01000", "10000", "11110", "10001", "10001", "01110"], '7': ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
 '8': ["01110", "10001", "10001", "01110", "10001", "10001", "01110"], '9': ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
 'R': ["11110", "10001", "10001", "11110", "10100", "10010", "10001"], 'A': ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
 'M': ["10001", "11011", "10101", "10101", "10001", "10001", "10001"], 'S': ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
 'E': ["11111", "10000", "10000", "11110", "10000", "10000", "11111"], 'C': ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
 'I': ["01110", "00100", "00100", "00100", "00100", "00100", "01110"], 'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
 ' ': ["00000"] * 7}


def led_text(P, text, x_center, y, z, pitch, col):
    """Amber dot-matrix text on a plane facing -z (the bus front, kit +z is forward so facing +z)."""
    cols = len(text) * 6 - 1
    x0 = x_center - cols * pitch / 2
    V, N, T = [], [], []
    s = pitch * 0.38
    for ci, ch in enumerate(text):
        g = _FONT.get(ch, _FONT[' '])
        for ry, row in enumerate(g):
            for rx, bit in enumerate(row):
                if bit == '1':
                    cx = x0 + (ci * 6 + rx) * pitch
                    cy = y + (6 - ry) * pitch
                    b = len(V)
                    V += [(cx - s, cy - s, z), (cx + s, cy - s, z), (cx + s, cy + s, z), (cx - s, cy + s, z)]
                    N += [(0, 0, 1)] * 4
                    T += [(b, b + 2, b + 1), (b, b + 3, b + 2)]
    if V:
        P.append(Part(V, N, T, LIGHT, col, 0.9))


def build_bus3():
    """White low-floor city bus: black window band, LED destination board, double doors, roof pods, ramps of detail."""
    global P
    P, G = [], []
    zr, zf = -5.2, 5.4
    W, H = 2.52, 3.05
    P.append(lofted([(zr, 0, 1.55, 2.30, 2.55, 0.18), (zr + 0.12, 0, 1.58, 2.46, 2.70, 0.20), (zr + 0.8, 0, 1.58, 2.52, 2.78, 0.16),
                     (zf - 1.2, 0, 1.58, 2.52, 2.78, 0.12), (zf - 0.5, 0, 1.55, 2.50, 2.66, 0.18), (zf - 0.12, 0, 1.45, 2.40, 2.42, 0.22),
                     (zf, 0, 1.40, 2.28, 2.20, 0.22)], BODY, NEUTRAL, nc=5))
    # window band (glass) all around
    for s in (-1, 1):
        G.append(panel((s * 1.265, 1.50, zr + 0.5), (s * 1.265, 1.50, zf - 0.75), (s * 1.265, 2.55, zf - 0.75), (s * 1.265, 2.55, zr + 0.5), GLASS, GLASSC)) if s > 0 else \
            G.append(panel((s * 1.265, 1.50, zf - 0.75), (s * 1.265, 1.50, zr + 0.5), (s * 1.265, 2.55, zr + 0.5), (s * 1.265, 2.55, zf - 0.75), GLASS, GLASSC))
        P.append(rbox(s * 1.262, 2.0, (zr + zf) / 2 - 0.1, 0.02, 1.08, zf - zr - 1.0, MATTE, rgb('0d1013'), r=0.005, rz=0.02))
        # pillars between windows
        for zz in np.linspace(zr + 1.4, zf - 1.9, 7):
            P.append(rbox(s * 1.268, 2.0, zz, 0.025, 1.08, 0.07, BODY, NEUTRAL, r=0.005, rz=0.01))
        # doors (right side only is real, both for simplicity): two double doors
        for zz in (zf - 2.3, zr + 4.0 - 4.0 + 1.9):
            if s > 0:
                P.append(rbox(1.272, 1.35, zz, 0.02, 2.1, 1.2, MATTE, rgb('1a1d21'), r=0.01, rz=0.02))
                G.append(panel((1.285, 0.55, zz - 0.58), (1.285, 0.55, zz + 0.58), (1.285, 2.35, zz + 0.58), (1.285, 2.35, zz - 0.58), GLASS, GLASSC))
    # windscreen (big, curved look) + dark surround
    P.append(rbox(0, 1.96, zf - 0.02, 2.28, 1.30, 0.10, MATTE, rgb('0b0d10'), r=0.10, rz=0.04))
    G.append(panel((-1.08, 1.38, zf + 0.045), (1.08, 1.38, zf + 0.045), (1.08, 2.58, zf + 0.045), (-1.08, 2.58, zf + 0.045), GLASS, GLASSC)) if False else \
        G.append(panel((1.08, 1.38, zf + 0.045), (-1.08, 1.38, zf + 0.045), (-1.08, 2.58, zf + 0.045), (1.08, 2.58, zf + 0.045), GLASS, GLASSC))
    P.append(rbox(0, 2.86, zf - 0.02, 1.50, 0.26, 0.05, MATTE, rgb('050506'), r=0.04, rz=0.02))          # LED board housing
    led_text(P, "16 RAMSES", 0.0, 2.755, zf + 0.04, 0.0155, rgb('ffb326'))
    # lower front
    P.append(rbox(0, 0.62, zf - 0.04, 2.30, 0.72, 0.10, PLASTIC, rgb('2b2d31'), r=0.08, rz=0.05))
    P.append(rbox(0, 0.82, zf + 0.02, 0.9, 0.22, 0.04, MATTE, rgb('0c0d0f'), r=0.03, rz=0.01))
    for s in (-1, 1):
        for k, (yy, cc, em) in enumerate([(1.10, HEAD, 0.35), (0.84, AMBER, 0.25)]):
            pass
        P.append(rbox(s * 0.98, 1.00, zf - 0.02, 0.30, 0.14, 0.08, LIGHT, HEAD, r=0.05, rz=0.03, emissive=0.35))
        P.append(rbox(s * 0.98, 0.84, zf - 0.02, 0.26, 0.07, 0.08, LIGHT, AMBER, r=0.03, rz=0.02, emissive=0.3))
        P.append(rbox(s * 1.40, 2.38, zf - 1.0, 0.22, 0.52, 0.12, METAL, rgb('141518'), r=0.05, rz=0.05))      # big mirrors
        P.append(cyl((s * 1.24, 2.0, zf - 0.95), (s * 1.38, 2.26, zf - 1.0), 0.02, METAL, rgb('141518'), n=6))
        P.append(rbox(s * 1.05, 1.02, zr + 0.04, 0.30, 0.50, 0.06, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
    P.append(rbox(0, 0.55, zf + 0.0, 0.62, 0.14, 0.03, CHROME, CHR, r=0.02, rz=0.01))
    _plate(P, 0, 0.42, zf + 0.06, 0.62, 0.15)
    P.append(rbox(0, 0.40, zr + 0.02, 2.40, 0.34, 0.14, PLASTIC, TRIM, r=0.06, rz=0.06))
    P.append(rbox(0, 0.30, (zr + zf) / 2, 2.1, 0.12, zf - zr - 0.6, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    P.append(rbox(0, 3.20, -0.5, 1.5, 0.22, 3.2, PAINT, rgb('d8dbde'), r=0.08, rz=0.12))                # roof AC
    P.append(rbox(0, 3.17, 2.6, 1.2, 0.16, 1.4, PAINT, rgb('d8dbde'), r=0.06, rz=0.1))
    # coloured stripe (accent): city-bus livery
    P.append(rbox(0, 1.12, (zr + zf) / 2, W + 0.012, 0.12, zf - zr - 0.8, PAINT, rgb('1d6fb8'), r=0.02, rz=0.04))
    # wheels: front axle (single), rear axle
    for x in (-1.06, 1.06):
        wheel(P, x, 0.5, zf - 1.55, 0.5, 0.30, rim='alloy')
        wheel(P, x, 0.5, zr + 1.6, 0.5, 0.30, rim='alloy')
    arches(P, (-1.06, 1.06), (zf - 1.55, zr + 1.6), 0.5, W / 2, lift=1.18)
    cz = (zr + zf) / 2
    return P, G, dict(pivot=(0.0, cz), width=W + 0.2, center_z=cz, cam=dict(dist=11.0, h=3.9, ty=1.5))


def _xform(part, sc, off, paint=None):
    """copy of a part scaled by sc and moved by off; body panels become fixed-colour paint, tyres plain black rubber-look."""
    m, c = part.mat, part.col
    if m == BODY:
        m, c = PAINT, np.array(paint)
    elif m == RUBBER:
        m, c = MATTE, rgb('101010')
    return Part(part.V * sc + np.array(off), part.N, part.T, m, c, part.emissive)


def build_carrier():
    """Two-deck car-carrier lorry (cab-over tractor + loaded trailer): 6 hatchbacks / sedans ride on the decks."""
    P, G = [], []
    LT = 12.0                                   # trailer length
    dark = rgb('2a2d31'); steel = rgb('8d949b')
    # decks
    for y in (1.06, 2.52):
        P.append(rbox(0, y, LT / 2, 2.50, 0.12, LT, METAL, steel, r=0.02, rz=0.03))
        for s_ in (-1, 1):
            P.append(rbox(s_ * 1.18, y + 0.10, LT / 2, 0.10, 0.10, LT, METAL, rgb('c9ced3'), r=0.02, rz=0.03))   # kerb rails
    P.append(rbox(0, 0.88, LT / 2 + 0.6, 1.30, 0.22, LT + 1.0, MATTE, dark, r=0.03, rz=0.04))               # chassis
    # uprights, cross braces, hydraulic rams
    for z in (0.15, 4.0, 8.0, LT - 0.15):
        for s_ in (-1, 1):
            P.append(cyl((s_ * 1.22, 1.1, z), (s_ * 1.22, 3.95, z), 0.045, METAL, rgb('c9ced3'), n=8))
        P.append(cyl((-1.22, 3.95, z), (1.22, 3.95, z), 0.04, METAL, rgb('c9ced3'), n=8))
    for s_ in (-1, 1):
        P.append(cyl((s_ * 1.22, 3.95, 0.15), (s_ * 1.22, 3.95, LT - 0.15), 0.04, METAL, rgb('c9ced3'), n=8))
        for z0, z1 in ((0.15, 4.0), (4.0, 8.0), (8.0, LT - 0.15)):
            P.append(cyl((s_ * 1.22, 1.15, z0), (s_ * 1.22, 2.50, z1), 0.022, METAL, rgb('aab0b6'), n=6))
        P.append(cyl((s_ * 0.9, 1.0, 5.0), (s_ * 0.9, 2.46, 5.6), 0.05, CHROME, CHR, n=8))                     # rams
    # rear lights, bumper, plate
    P.append(rbox(0, 0.66, -0.12, 2.40, 0.24, 0.12, PAINT, rgb('d9d9d9'), r=0.05, rz=0.04))
    for k in range(8):
        P.append(rbox(-1.02 + k * 0.29, 0.66, -0.19, 0.15, 0.18, 0.02, PAINT, rgb('d01818'), r=0.01, rz=0.005))
    for s_ in (-1, 1):
        P.append(rbox(s_ * 1.04, 1.02, -0.08, 0.18, 0.22, 0.05, LIGHT, TAIL, r=0.05, rz=0.02, emissive=0.7))
    _plate(P, 0, 0.98, -0.12, 0.52, 0.13)
    # the cargo: (deck y, rear z, colour, kind)
    cargo = [(1.12, 0.35, rgb('f1f1f1'), 'hatch'), (1.12, 4.20, rgb('b8231b'), 'hatch'), (1.12, 8.05, rgb('c8a24a'), 'hatch'),
             (2.58, 0.35, rgb('2b2f36'), 'hatch'), (2.58, 4.20, rgb('9aa3ab'), 'hatch'), (2.58, 8.05, rgb('2f5fa8'), 'hatch')]
    sc = 0.84
    cp, cg, _ = build_car('hatch')
    for y, z, col, _k in cargo:
        off = (0.0, y, z + 0.85 * sc)                  # hatch rear end is at local z = -0.85
        P.extend(_xform(p_, sc, off, col) for p_ in cp if len(p_.T) >= 70 or p_.mat in (LIGHT,))
        G.extend(Part(g_.V * sc + np.array(off), g_.N, g_.T, g_.mat, g_.col, g_.emissive) for g_ in cg)
    # --- tractor cab (cab-over)
    zc0, zc1 = LT + 0.35, LT + 2.75
    P.append(lofted([(zc0, 0, 1.95, 2.50, 1.9, 0.22), (zc0 + 0.3, 0, 2.15, 2.52, 2.3, 0.26), (zc1 - 0.5, 0, 2.15, 2.52, 2.3, 0.22),
                     (zc1 - 0.08, 0, 2.05, 2.46, 2.1, 0.24), (zc1, 0, 1.85, 2.40, 1.7, 0.22)], BODY, NEUTRAL, nc=5, cap0=False, cap1=False))
    P.extend([_end_cap(sec_z(zc0, 0, 1.95, 2.50, 1.9, 0.22, nc=5), BODY, NEUTRAL), _end_cap(sec_z(zc1, 0, 1.85, 2.40, 1.7, 0.22, nc=5), BODY, NEUTRAL)])
    P.append(rbox(0, 3.42, zc0 + 0.9, 2.30, 0.34, 1.7, BODY, NEUTRAL, r=0.12, rz=0.18))                       # roof / spoiler
    P.append(rbox(0, 3.02, zc1 - 0.02, 2.30, 0.05, 0.1, BODY, NEUTRAL, r=0.02, rz=0.02))
    G.append(panel((1.08, 2.28, zc1 + 0.025), (-1.08, 2.28, zc1 + 0.025), (-1.08, 3.28, zc1 + 0.025), (1.08, 3.28, zc1 + 0.025), GLASS, GLASSC))
    for s_ in (-1, 1):
        G.append(panel((s_ * 1.26, 2.30, zc0 + 0.55) if s_ > 0 else (s_ * 1.26, 2.30, zc1 - 0.55), (s_ * 1.26, 2.30, zc1 - 0.55) if s_ > 0 else (s_ * 1.26, 2.30, zc0 + 0.55),
                       (s_ * 1.26, 3.20, zc1 - 0.55) if s_ > 0 else (s_ * 1.26, 3.20, zc0 + 0.55), (s_ * 1.26, 3.20, zc0 + 0.55) if s_ > 0 else (s_ * 1.26, 3.20, zc1 - 0.55), GLASS, GLASSC))
        P.append(rbox(s_ * 1.12, 1.28, zc1 - 0.02, 0.50, 0.30, 0.06, LIGHT, HEAD, r=0.05, rz=0.02, emissive=0.35))
        P.append(rbox(s_ * 1.42, 2.75, zc1 - 0.45, 0.14, 0.72, 0.16, METAL, rgb('141518'), r=0.05, rz=0.05))   # mirrors
        P.append(rbox(s_ * 1.27, 0.95, zc1 - 0.9, 0.12, 0.08, 0.6, METAL, rgb('c9ced3'), r=0.02, rz=0.03))    # steps
        P.append(tube_profile((1, 0, 0), (s_ * 1.28, 0.78, LT - 1.0), [(-0.28, 0.40), (0.28, 0.40)], METAL, rgb('c9ced3'), n=20))  # fuel tank
    P.append(rbox(0, 1.30, zc1 + 0.01, 1.50, 0.62, 0.05, MATTE, rgb('0c0d0f'), r=0.05, rz=0.02))
    for k in range(4):
        P.append(rbox(0, 1.12 + k * 0.14, zc1 + 0.04, 1.40, 0.03, 0.03, CHROME, CHR, r=0.01, rz=0.01))
    P.append(rbox(0, 0.66, zc1 + 0.05, 2.40, 0.30, 0.14, PLASTIC, TRIM, r=0.07, rz=0.07))
    P.append(rbox(0, 3.28, zc1 - 0.02, 1.2, 0.08, 0.06, LIGHT, rgb('ffb326'), r=0.02, rz=0.01, emissive=0.4))
    _plate(P, 0, 0.60, zc1 + 0.13, 0.55, 0.14)
    # wheels: steering axle + drive axle on the tractor, tandem on the trailer
    for z in (zc1 - 0.65, 2.4, 3.9, LT - 1.6):
        for x in (-1.02, 1.02):
            wheel(P, x, 0.52, z, 0.52, 0.30)
    arches(P, (-1.02, 1.02), (zc1 - 0.65,), 0.52, 1.25, lift=1.12)
    cz = (zc1) / 2
    return P, G, dict(pivot=(0.0, cz), width=2.7, center_z=cz, fill=0.42, cam=dict(dist=19.0, h=7.4, ty=1.9))

def build_bajaj():
    """Auto-rickshaw in the black + yellow livery of the reference photo: black apron, yellow cab/canopy, curved red visor,
    chrome round headlamp on the front mudguard, open black bench."""
    from models import BLK, BLK2, FLOOR, PLATE, MGRAY
    P, G = [], []
    # lower black body (tapering nose, wide tail)
    P.append(lofted([(-0.60, 0, 0.60, 1.00, 0.46, 0.17), (-0.50, 0, 0.62, 1.24, 0.56, 0.20), (0.0, 0, 0.66, 1.30, 0.60, 0.22),
                     (0.70, 0, 0.68, 1.26, 0.62, 0.22), (1.30, 0, 0.66, 1.08, 0.62, 0.24), (1.66, 0, 0.64, 0.92, 0.62, 0.26),
                     (1.80, 0, 0.58, 0.80, 0.52, 0.24)], PAINT, BLK, nc=5))
    # yellow cab front (cowl + A-pillar frame) - tinted body colour
    P.append(lofted([(0.95, 0, 1.04, 1.12, 0.28, 0.10), (1.40, 0, 1.06, 1.06, 0.34, 0.12), (1.70, 0, 1.04, 0.96, 0.36, 0.14),
                     (1.80, 0, 0.98, 0.86, 0.30, 0.14)], BODY, NEUTRAL, nc=5))
    P.append(rbox(0, 1.00, -0.52, 1.20, 0.24, 0.07, BODY, NEUTRAL, r=0.05, rz=0.03))
    # roof: yellow canopy with a rolled edge + the curved red visor over the windscreen
    P.append(lofted([(-0.80, 0, 1.40, 1.20, 0.10, 0.04), (-0.74, 0, 1.52, 1.30, 0.12, 0.05), (-0.62, 0, 1.62, 1.42, 0.12, 0.05),
                     (-0.1, 0, 1.70, 1.46, 0.12, 0.06), (0.9, 0, 1.72, 1.42, 0.12, 0.06), (1.20, 0, 1.70, 1.34, 0.12, 0.06)],
                    BODY, NEUTRAL, nc=5))
    P.append(rbox(0, 1.30, -0.78, 1.16, 0.26, 0.04, FABRIC, rgb('b8860b'), r=0.02, rz=0.03))        # rolled rear curtain
    P.append(lofted([(1.10, 0, 1.70, 1.30, 0.07, 0.035), (1.45, 0, 1.69, 1.24, 0.08, 0.04), (1.80, 0, 1.62, 1.14, 0.08, 0.04),
                     (2.00, 0, 1.50, 1.00, 0.08, 0.04), (2.06, 0, 1.38, 0.90, 0.07, 0.035)], PAINT, rgb('c8311e'), nc=4))
    P.append(rbox(0, 1.745, 1.30, 1.10, 0.03, 0.9, PAINT, rgb('c8311e'), r=0.01, rz=0.05))
    P.append(rbox(0, 1.575, -0.72, 1.20, 0.025, 0.03, CHROME, CHR, r=0.01, rz=0.01))
    # pillars + rear rods
    for sg in (-1, 1):
        P.append(cyl((sg * 0.57, 1.00, 1.54), (sg * 0.54, 1.68, 1.18), 0.042, BODY, NEUTRAL, n=8))          # yellow A pillars
        P.append(cyl((sg * 0.62, 1.00, -0.50), (sg * 0.62, 1.56, -0.50), 0.030, PLASTIC, BLK2, n=8))
        P.append(cyl((sg * 0.64, 1.00, 0.52), (sg * 0.64, 1.62, 0.52), 0.030, PLASTIC, BLK2, n=8))
        P.append(cyl((sg * 0.64, 1.16, -0.50), (sg * 0.64, 1.16, 0.52), 0.018, PLASTIC, BLK2, n=6))          # side rail
        P.append(cyl((sg * 0.64, 1.40, -0.50), (sg * 0.64, 1.40, 0.52), 0.014, PLASTIC, BLK2, n=6))
    # windscreen + rear window
    G.append(panel((-0.55, 1.00, 1.52), (0.55, 1.00, 1.52), (0.52, 1.66, 1.20), (-0.52, 1.66, 1.20), GLASS, GLASSC))
    P.append(rbox(0, 0.99, 1.53, 1.16, 0.07, 0.07, BODY, NEUTRAL, r=0.03, rz=0.03))
    P.append(cyl((-0.02, 1.02, 1.50), (0.46, 1.52, 1.26), 0.014, MATTE, rgb('0a0a0a'), n=6))   # wiper
    G.append(panel((-0.54, 1.12, -0.58), (0.54, 1.12, -0.58), (0.54, 1.50, -0.58), (-0.54, 1.50, -0.58), GLASS, GLASSC))
    # interior: floor, black leatherette bench with back, driver seat
    P.append(rbox(0, 0.40, 0.45, 1.20, 0.05, 2.2, MATTE, FLOOR, r=0.02, rz=0.02))
    P.append(rbox(0, 0.70, -0.06, 1.14, 0.18, 0.58, FABRIC, rgb('202225'), r=0.07, rz=0.07))
    P.append(rbox(0, 1.00, -0.36, 1.14, 0.48, 0.14, FABRIC, rgb('202225'), r=0.07, rz=0.06))
    P.append(rbox(0, 0.64, 0.98, 0.46, 0.14, 0.40, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.05))
    P.append(rbox(0, 0.92, 0.80, 0.44, 0.46, 0.10, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.04))
    # driver
    P.append(ellipsoid((0, 0.99, 0.98), 0.22, 0.27, 0.14, SHIRT, NEUTRAL))
    P.append(cyl((0, 1.19, 0.98), (0, 1.28, 0.98), 0.055, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.36, 0.98), 0.105, 0.125, 0.115, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.395, 0.975), 0.118, 0.095, 0.125, HAT, NEUTRAL, cut=lambda p: (p[1] > 1.38) or (p[2] < 0.94 and p[1] > 1.32)))
    for sg in (-1, 1):
        P.append(cyl((sg * 0.20, 1.10, 0.96), (sg * 0.34, 1.00, 1.34), 0.045, SHIRT, NEUTRAL))
    P.append(cyl((-0.44, 1.02, 1.34), (0.44, 1.02, 1.34), 0.022, CHROME, CHR))
    P.append(cyl((0, 0.82, 1.34), (0, 1.02, 1.34), 0.032, METAL, MGRAY))
    # wheels (same layout as the Ape so physics is identical)
    def tw(x, z, wd=0.13, r=0.255):
        prof = [(-wd / 2, r * 0.78), (-wd / 2 + 0.012, r * 0.95), (-wd * 0.30, r), (wd * 0.30, r), (wd / 2 - 0.012, r * 0.95), (wd / 2, r * 0.78)]
        parts = [tube_profile((1, 0, 0), (x, r, z), prof, RUBBER, rgb('161616'), n=32)]
        for sg in (-1, 1):
            parts.append(disc((x + sg * (wd / 2 + 0.002), r, z), (sg, 0, 0), r * 0.64, METAL, rgb('1a1b1d'), n=24))
            parts.append(disc((x + sg * (wd / 2 + 0.006), r, z), (sg, 0, 0), r * 0.20, CHROME, CHR, n=12))
        return parts
    for sg in (-1, 1):
        P.extend(tw(sg * 0.66, 0.0))
        arch = tube_profile((1, 0, 0), (sg * 0.66, 0.255, 0.0), [(-0.11, 0.33), (-0.10, 0.345), (0.10, 0.345), (0.11, 0.33)], PAINT, BLK, n=36, cap0=False, cap1=False)
        P.append(filter_tris(arch, lambda c: c[1] > 0.30))
    P.extend(tw(0, 1.98, wd=0.12))
    farch = tube_profile((1, 0, 0), (0, 0.255, 1.98), [(-0.10, 0.34), (-0.09, 0.37), (0.09, 0.37), (0.10, 0.34)], PAINT, BLK, n=36, cap0=False, cap1=False)
    P.append(filter_tris(farch, lambda c: c[1] > 0.33))
    for sg in (-1, 1):
        P.append(cyl((sg * 0.085, 0.26, 1.98), (sg * 0.085, 0.62, 1.90), 0.022, METAL, MGRAY, n=10))
    # round chrome headlamp on the nose + bumper bars (as in the photo)
    P.append(disc((0, 0.74, 1.84), (0, 0, 1), 0.14, CHROME, CHR, n=28))
    P.append(tube_profile((0, 0, 1), (0, 0.74, 1.86), [(-0.01, 0.17), (0.04, 0.17)], CHROME, CHR, n=28, cap0=False, cap1=False))
    P.append(ellipsoid((0, 0.74, 1.835), 0.11, 0.11, 0.06, LIGHT, rgb('fff6d6'), emissive=0.65))
    for sg in (-1, 1):
        P.append(rbox(sg * 0.40, 0.84, 1.66, 0.12, 0.10, 0.10, LIGHT, AMBER, r=0.03, rz=0.03, emissive=0.5))
        P.append(rbox(sg * 0.58, 0.62, 1.56, 0.07, 0.07, 0.10, LIGHT, rgb('ffb326'), r=0.02, rz=0.02, emissive=0.3))
        P.append(rbox(sg * 0.50, 0.72, -0.585, 0.17, 0.10, 0.04, LIGHT, TAIL, r=0.03, rz=0.015, emissive=0.55))
        P.append(cyl((sg * 0.12, 0.34, 1.90), (sg * 0.46, 0.34, 1.72), 0.022, CHROME, CHR, n=8))
        P.append(cyl((sg * 0.55, 1.20, 1.40), (sg * 0.70, 1.28, 1.36), 0.014, CHROME, CHR))
        P.append(rbox(sg * 0.71, 1.30, 1.34, 0.02, 0.10, 0.13, PLASTIC, BLK2, r=0.006, rz=0.02))
    P.append(rbox(0, 0.47, -0.575, 0.36, 0.13, 0.025, PAINT, PLATE, r=0.02, rz=0.01))
    P.append(rbox(0, 0.30, -0.56, 1.02, 0.075, 0.10, PLASTIC, BLK2, r=0.03, rz=0.04))
    P.append(cyl((0.40, 0.27, 0.05), (0.40, 0.27, -0.66), 0.036, CHROME, CHR, n=12))
    return P, G, dict(pivot=(0.0, 0.85), width=1.46, center_z=0.85, cam=dict(dist=7.6, h=2.2, ty=0.78))


BUILDERS = {'tuk': build_bajaj, 'carrier': build_carrier, 'sedan': build_sedan3, 'taxi': build_taxi3, 'hatch': build_hatch3, 'suv': build_suv3,
            'microbus': build_microbus3, 'pickup': build_pickup3, 'bus': build_bus3}
