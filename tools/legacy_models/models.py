"""Vehicle models built from kit3d primitives. Z = forward, rear axle at z=0 for the tuk-tuk."""
import numpy as np
from kit3d import *

def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

WHITE = rgb('e8e8e8'); BLACK = rgb('141414'); DGRAY = rgb('2a2a2e'); MGRAY = rgb('55585c')
RED = rgb('d01818'); TAIL = rgb('ff2a1a'); AMBER = rgb('ff9a10'); CHR = rgb('d8dde2')
SEAT = rgb('5a1a18'); FLOOR = rgb('2c2c2c'); GLASSC = rgb('1b2a33'); PLATE = rgb('e9d27a')
NEUTRAL = (0.8, 0.8, 0.8)


def mir(parts):
    """add mirrored copies across x for symmetric details"""
    return parts + [mirror_x(p) for p in parts]


def build_tuktuk():
    P, G = [], []
    # ---- rear cowl / lower body (tintable)
    P.append(lofted([
        (-0.56, 0, 0.60, 0.92, 0.38, 0.16),
        (-0.52, 0, 0.60, 1.10, 0.46, 0.19),
        (-0.36, 0, 0.62, 1.24, 0.54, 0.21),
        (0.10, 0, 0.64, 1.30, 0.58, 0.22),
        (0.62, 0, 0.66, 1.26, 0.58, 0.22)], BODY, NEUTRAL, nc=4))
    # rear wall below window
    P.append(rbox(0, 1.00, -0.47, 1.22, 0.22, 0.09, BODY, NEUTRAL, r=0.06, rz=0.03))
    # ---- side skirt / sill (tintable)
    # ---- front cowl / nose
    P.append(lofted([
        (0.55, 0, 0.78, 1.12, 0.64, 0.24),
        (1.05, 0, 0.80, 1.04, 0.62, 0.24),
        (1.55, 0, 0.78, 0.86, 0.56, 0.22),
        (2.05, 0, 0.74, 0.66, 0.50, 0.20),
        (2.32, 0, 0.70, 0.50, 0.42, 0.17)], BODY, NEUTRAL, nc=4))
    # front fender
    P.append(rbox(0, 0.56, 1.95, 0.30, 0.07, 0.62, BODY, NEUTRAL, r=0.03, rz=0.1))
    # ---- roof (black canvas hood)
    P.append(lofted([
        (-0.64, 0, 1.55, 1.16, 0.10, 0.045),
        (-0.57, 0, 1.585, 1.30, 0.13, 0.06),
        (-0.30, 0, 1.625, 1.36, 0.15, 0.07),
        (0.40, 0, 1.635, 1.36, 0.15, 0.07),
        (0.80, 0, 1.60, 1.28, 0.13, 0.06),
        (1.02, 0, 1.53, 1.10, 0.10, 0.045)], PLASTIC, rgb('1a1b1e'), nc=4))
    # roof trim line (tint accent)
    P.append(rbox(0, 1.50, -0.60, 1.22, 0.035, 0.05, BODY, NEUTRAL, r=0.015, rz=0.015))
    # ---- pillars
    for s in (-1, 1):
        P.append(rbox(s * 0.60, 1.30, -0.47, 0.065, 0.50, 0.08, PLASTIC, rgb('1d1e21'), r=0.02, rz=0.02))
        P.append(rbox(s * 0.62, 1.28, 0.98, 0.06, 0.52, 0.07, PLASTIC, rgb('1d1e21'), r=0.02, rz=0.02))
        P.append(rbox(s * 0.62, 1.34, 0.25, 0.04, 0.42, 0.05, METAL, rgb('3a3c40'), r=0.015, rz=0.015))
    # ---- glass
    G.append(panel((-0.55, 1.10, -0.47), (0.55, 1.10, -0.47), (0.55, 1.50, -0.43), (-0.55, 1.50, -0.43), GLASS, GLASSC))
    G.append(panel((-0.56, 1.04, 1.06), (0.56, 1.04, 1.06), (0.54, 1.52, 0.93), (-0.54, 1.52, 0.93), GLASS, GLASSC))
    # ---- interior
    P.append(rbox(0, 0.40, 0.30, 1.22, 0.05, 1.7, MATTE, FLOOR, r=0.02, rz=0.02))
    P.append(rbox(0, 0.70, -0.08, 1.12, 0.16, 0.56, FABRIC, SEAT, r=0.06, rz=0.06))
    P.append(rbox(0, 0.98, -0.37, 1.12, 0.46, 0.14, FABRIC, SEAT, r=0.07, rz=0.06))
    P.append(rbox(0, 0.63, 0.70, 0.46, 0.14, 0.40, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.05))
    P.append(rbox(0, 0.92, 0.55, 0.44, 0.46, 0.10, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.04))
    # ---- driver (materials encode recolourable parts)
    P.append(ellipsoid((0, 0.98, 0.70), 0.22, 0.27, 0.14, SHIRT, NEUTRAL))
    P.append(cyl((0, 1.18, 0.70), (0, 1.27, 0.70), 0.055, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.35, 0.70), 0.105, 0.125, 0.115, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.385, 0.695), 0.118, 0.095, 0.125, HAT, NEUTRAL,
                       cut=lambda p: (p[1] > 1.37) or (p[2] < 0.66 and p[1] > 1.31)))
    for s in (-1, 1):
        P.append(cyl((s * 0.20, 1.10, 0.68), (s * 0.34, 0.95, 1.05), 0.045, SHIRT, NEUTRAL))
    P.append(cyl((-0.42, 0.98, 1.06), (0.42, 0.98, 1.06), 0.022, CHROME, CHR))
    P.append(cyl((0, 0.80, 1.06), (0, 0.98, 1.06), 0.03, METAL, MGRAY))
    # ---- wheels
    def wheel(x, z, wd=0.13, r=0.255):
        prof = [(-wd / 2, r * 0.80), (-wd / 2 + 0.012, r * 0.95), (-wd * 0.30, r), (wd * 0.30, r),
                (wd / 2 - 0.012, r * 0.95), (wd / 2, r * 0.80)]
        parts = [tube_profile((1, 0, 0), (x, r, z), prof, RUBBER, rgb('161616'), n=30)]
        for sgn in (-1, 1):
            parts.append(disc((x + sgn * (wd / 2 + 0.002), r, z), (sgn, 0, 0), r * 0.62, METAL, rgb('8c9096'), n=24))
            parts.append(disc((x + sgn * (wd / 2 + 0.012), r, z), (sgn, 0, 0), r * 0.22, CHROME, CHR, n=12))
        return parts
    for s in (-1, 1):
        P += wheel(s * 0.66, 0.0)
        # fenders over rear wheels (tint)
        arch = tube_profile((1, 0, 0), (s * 0.66, 0.255, 0.0), [(-0.11, 0.33), (-0.10, 0.345), (0.10, 0.345), (0.11, 0.33)], BODY, NEUTRAL, n=36, cap0=False, cap1=False)
        P.append(filter_tris(arch, lambda c: c[1] > 0.30))
    P += wheel(0, 1.98, wd=0.12)
    # ---- rear details
    for s in (-1, 1):
        P.append(rbox(s * 0.48, 0.71, -0.585, 0.17, 0.10, 0.04, LIGHT, TAIL, r=0.03, rz=0.015, emissive=0.55))
        P.append(rbox(s * 0.30, 0.71, -0.585, 0.08, 0.06, 0.03, LIGHT, AMBER, r=0.02, rz=0.012, emissive=0.35))
    P.append(rbox(0, 0.46, -0.575, 0.36, 0.13, 0.025, PAINT, PLATE, r=0.02, rz=0.01))
    for k in range(5):
        P.append(rbox(-0.12 + k * 0.06, 0.46, -0.59, 0.035, 0.075, 0.012, MATTE, rgb('1a1a1a'), r=0.01, rz=0.005))
    P.append(rbox(0, 0.30, -0.56, 1.02, 0.075, 0.10, PLASTIC, rgb('1d1e21'), r=0.03, rz=0.04))
    P.append(rbox(0, 0.66, -0.572, 0.40, 0.20, 0.03, MATTE, rgb('0f0f10'), r=0.03, rz=0.01))
    for k in range(4):
        P.append(rbox(0, 0.60 + k * 0.045, -0.59, 0.34, 0.012, 0.012, PLASTIC, rgb('2c2d30'), r=0.005, rz=0.005))
    P.append(cyl((0.40, 0.27, 0.05), (0.40, 0.27, -0.66), 0.036, CHROME, CHR, n=12))
    P.append(disc((0.40, 0.27, -0.66), (0, 0, -1), 0.022, MATTE, rgb('050505')))
    # accent stripe along the rear (fixed colour)
    P.append(rbox(0, 0.88, -0.565, 1.00, 0.05, 0.02, PAINT, rgb('f4f4f4'), r=0.012, rz=0.008))
    # ---- front details
    P.append(ellipsoid((0, 0.80, 2.31), 0.12, 0.10, 0.07, LIGHT, rgb('fff6d6'), emissive=0.6))
    for s in (-1, 1):
        P.append(cyl((s * 0.50, 1.05, 0.95), (s * 0.66, 1.05, 0.55), 0.015, CHROME, CHR))  # mirrors stalk
        P.append(rbox(s * 0.68, 1.06, 0.50, 0.015, 0.10, 0.14, CHROME, CHR, r=0.005, rz=0.02))
    info = dict(pivot=(0.0, 0.85), width=1.46, center_z=0.85, cam=dict(dist=7.6, h=2.2, ty=0.78))
    return P, G, info



# ====================================================== Ape-style tuk-tuk (black body, yellow front hood)
BLK = rgb('131417')
BLK2 = rgb('1d1e22')


def build_ape():
    P, G = [], []
    # ---- black rear body + wheel-arch shoulders
    P.append(lofted([
        (-0.58, 0, 0.62, 0.94, 0.40, 0.15),
        (-0.54, 0, 0.63, 1.12, 0.48, 0.18),
        (-0.36, 0, 0.64, 1.26, 0.56, 0.21),
        (0.10, 0, 0.66, 1.32, 0.60, 0.22),
        (0.70, 0, 0.68, 1.30, 0.60, 0.22)], PAINT, BLK, nc=4))
    # yellow band across the rear (tinted)
    P.append(rbox(0, 1.02, -0.47, 1.24, 0.26, 0.09, BODY, NEUTRAL, r=0.06, rz=0.03))
    # ---- front: black nose / fascia
    P.append(lofted([
        (0.62, 0, 0.64, 1.24, 0.48, 0.20),
        (1.05, 0, 0.64, 1.18, 0.48, 0.20),
        (1.45, 0, 0.64, 1.10, 0.50, 0.20),
        (1.74, 0, 0.63, 1.00, 0.50, 0.18),
        (1.84, 0, 0.62, 0.90, 0.46, 0.17)], PAINT, BLK, nc=4))
    # yellow cowl under the windscreen (tinted)
    P.append(lofted([
        (1.10, 0, 1.00, 1.16, 0.22, 0.09),
        (1.30, 0, 1.01, 1.14, 0.24, 0.10),
        (1.55, 0, 1.00, 1.10, 0.26, 0.12),
        (1.78, 0, 0.99, 1.04, 0.26, 0.13),
        (1.84, 0, 0.98, 0.96, 0.24, 0.12)], BODY, NEUTRAL, nc=4))
    # ---- roof: black rear canopy + yellow front visor
    P.append(lofted([
        (-0.66, 0, 1.55, 1.18, 0.10, 0.045),
        (-0.58, 0, 1.585, 1.32, 0.13, 0.06),
        (-0.30, 0, 1.625, 1.38, 0.15, 0.07),
        (0.10, 0, 1.64, 1.38, 0.15, 0.07),
        (0.40, 0, 1.64, 1.36, 0.15, 0.07)], PAINT, BLK2, nc=4))
    P.append(lofted([
        (0.38, 0, 1.64, 1.36, 0.15, 0.07),
        (0.90, 0, 1.645, 1.32, 0.16, 0.07),
        (1.45, 0, 1.635, 1.26, 0.16, 0.07),
        (1.68, 0, 1.60, 1.16, 0.15, 0.07),
        (1.82, 0, 1.55, 1.02, 0.13, 0.06),
        (1.88, 0, 1.52, 0.92, 0.10, 0.045)], BODY, NEUTRAL, nc=4))
    # ---- pillars: rear + middle black, front A-pillars yellow
    for s in (-1, 1):
        P.append(rbox(s * 0.61, 1.28, -0.47, 0.065, 0.55, 0.08, PLASTIC, BLK2, r=0.02, rz=0.02))
        P.append(rbox(s * 0.64, 1.28, 0.50, 0.06, 0.62, 0.07, PLASTIC, BLK2, r=0.02, rz=0.02))
        a0 = (s * 0.56, 0.98, 1.60); a1 = (s * 0.52, 1.58, 1.52)
        P.append(cyl(a0, a1, 0.042, BODY, NEUTRAL, n=8))
    # ---- glass: rear window + big windscreen
    G.append(panel((-0.55, 1.10, -0.47), (0.55, 1.10, -0.47), (0.55, 1.52, -0.43), (-0.55, 1.52, -0.43), GLASS, GLASSC))
    G.append(panel((-0.55, 0.99, 1.63), (0.55, 0.99, 1.63), (0.52, 1.54, 1.53), (-0.52, 1.54, 1.53), GLASS, GLASSC))
    # side glass (rear quarter)
    for s in (-1, 1):
        G.append(panel((s * 0.64, 1.02, -0.40), (s * 0.64, 1.02, 0.42), (s * 0.63, 1.50, 0.42), (s * 0.63, 1.50, -0.40), GLASS, GLASSC))
    # ---- interior
    P.append(rbox(0, 0.40, 0.45, 1.22, 0.05, 2.2, MATTE, FLOOR, r=0.02, rz=0.02))
    P.append(rbox(0, 0.70, -0.08, 1.12, 0.16, 0.56, FABRIC, rgb('3a2a22'), r=0.06, rz=0.06))
    P.append(rbox(0, 0.98, -0.37, 1.12, 0.46, 0.14, FABRIC, rgb('3a2a22'), r=0.07, rz=0.06))
    P.append(rbox(0, 0.64, 0.98, 0.46, 0.14, 0.40, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.05))
    P.append(rbox(0, 0.92, 0.80, 0.44, 0.46, 0.10, FABRIC, rgb('2a2a2c'), r=0.05, rz=0.04))
    # ---- driver (sits behind the windscreen)
    P.append(ellipsoid((0, 0.99, 0.98), 0.22, 0.27, 0.14, SHIRT, NEUTRAL))
    P.append(cyl((0, 1.19, 0.98), (0, 1.28, 0.98), 0.055, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.36, 0.98), 0.105, 0.125, 0.115, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.395, 0.975), 0.118, 0.095, 0.125, HAT, NEUTRAL,
                       cut=lambda p: (p[1] > 1.38) or (p[2] < 0.94 and p[1] > 1.32)))
    for s in (-1, 1):
        P.append(cyl((s * 0.20, 1.10, 0.96), (s * 0.34, 1.00, 1.34), 0.045, SHIRT, NEUTRAL))
    # handlebar + stem (Ape style)
    P.append(cyl((-0.44, 1.02, 1.34), (0.44, 1.02, 1.34), 0.022, CHROME, CHR))
    P.append(cyl((0, 0.82, 1.34), (0, 1.02, 1.34), 0.032, METAL, MGRAY))
    # ---- wheels
    def wheel(x, z, wd=0.13, r=0.255):
        prof = [(-wd / 2, r * 0.80), (-wd / 2 + 0.012, r * 0.95), (-wd * 0.30, r), (wd * 0.30, r),
                (wd / 2 - 0.012, r * 0.95), (wd / 2, r * 0.80)]
        parts = [tube_profile((1, 0, 0), (x, r, z), prof, RUBBER, rgb('161616'), n=30)]
        for sgn in (-1, 1):
            parts.append(disc((x + sgn * (wd / 2 + 0.002), r, z), (sgn, 0, 0), r * 0.62, METAL, rgb('8c9096'), n=24))
            parts.append(disc((x + sgn * (wd / 2 + 0.012), r, z), (sgn, 0, 0), r * 0.22, CHROME, CHR, n=12))
        return parts
    for s in (-1, 1):
        P += wheel(s * 0.66, 0.0)
        arch = tube_profile((1, 0, 0), (s * 0.66, 0.255, 0.0), [(-0.11, 0.33), (-0.10, 0.345), (0.10, 0.345), (0.11, 0.33)], PAINT, BLK, n=36, cap0=False, cap1=False)
        P.append(filter_tris(arch, lambda c: c[1] > 0.30))
    P += wheel(0, 1.98, wd=0.12)
    # front fender + fork (black)
    farch = tube_profile((1, 0, 0), (0, 0.255, 1.98), [(-0.10, 0.34), (-0.09, 0.36), (0.09, 0.36), (0.10, 0.34)], PAINT, BLK, n=36, cap0=False, cap1=False)
    P.append(filter_tris(farch, lambda c: c[1] > 0.33))
    for sg in (-1, 1):
        P.append(cyl((sg * 0.085, 0.26, 1.98), (sg * 0.085, 0.60, 1.90), 0.022, METAL, MGRAY, n=10))
    # ---- rear details
    for s in (-1, 1):
        P.append(rbox(s * 0.50, 0.72, -0.585, 0.17, 0.10, 0.04, LIGHT, TAIL, r=0.03, rz=0.015, emissive=0.55))
        P.append(rbox(s * 0.31, 0.72, -0.585, 0.08, 0.06, 0.03, LIGHT, AMBER, r=0.02, rz=0.012, emissive=0.35))
    P.append(rbox(0, 0.47, -0.575, 0.36, 0.13, 0.025, PAINT, PLATE, r=0.02, rz=0.01))
    for k in range(5):
        P.append(rbox(-0.12 + k * 0.06, 0.47, -0.59, 0.035, 0.075, 0.012, MATTE, rgb('1a1a1a'), r=0.01, rz=0.005))
    P.append(rbox(0, 0.30, -0.56, 1.02, 0.075, 0.10, PLASTIC, BLK2, r=0.03, rz=0.04))
    P.append(rbox(0, 0.67, -0.572, 0.40, 0.20, 0.03, MATTE, rgb('0a0a0b'), r=0.03, rz=0.01))
    for k in range(4):
        P.append(rbox(0, 0.61 + k * 0.045, -0.59, 0.34, 0.012, 0.012, PLASTIC, rgb('2c2d30'), r=0.005, rz=0.005))
    P.append(cyl((0.40, 0.27, 0.05), (0.40, 0.27, -0.66), 0.036, CHROME, CHR, n=12))
    P.append(disc((0.40, 0.27, -0.66), (0, 0, -1), 0.022, MATTE, rgb('050505')))
    # ---- front details: round headlights, indicators, logo, wiper, mirrors
    for s in (-1, 1):
        P.append(disc((s * 0.34, 0.74, 1.845), (0, 0, 1), 0.105, CHROME, CHR, n=22))
        P.append(ellipsoid((s * 0.34, 0.74, 1.84), 0.082, 0.082, 0.05, LIGHT, rgb('fff6d6'), emissive=0.65))
        P.append(rbox(s * 0.545, 0.76, 1.77, 0.07, 0.08, 0.09, LIGHT, AMBER, r=0.025, rz=0.025, emissive=0.5))
    P.append(disc((0, 0.76, 1.855), (0, 0, 1), 0.03, PAINT, rgb('2f7fd6'), n=16))
    P.append(rbox(0, 0.52, 1.84, 0.62, 0.06, 0.06, PLASTIC, BLK2, r=0.02, rz=0.02))
    P.append(cyl((0.04, 1.02, 1.60), (0.40, 1.30, 1.55), 0.010, MATTE, rgb('0a0a0a'), n=6))
    P.append(cyl((0.58, 1.20, 1.50), (0.66, 1.34, 1.34), 0.012, CHROME, CHR))
    P.append(rbox(0.68, 1.36, 1.30, 0.02, 0.10, 0.13, PLASTIC, BLK2, r=0.006, rz=0.02))
    info = dict(pivot=(0.0, 0.85), width=1.46, center_z=0.85, cam=dict(dist=7.6, h=2.2, ty=0.78))
    return P, G, info


# =========================================================== traffic vehicles
def _wheel_pair(P, xs, zs, r, wd):
    prof = [(-wd / 2, r * 0.82), (-wd / 2 + 0.015, r * 0.96), (-wd * 0.3, r), (wd * 0.3, r),
            (wd / 2 - 0.015, r * 0.96), (wd / 2, r * 0.82)]
    for x in xs:
        for z in zs:
            P.append(tube_profile((1, 0, 0), (x, r, z), prof, RUBBER, rgb('161616'), n=26))
            for sg in (-1, 1):
                P.append(disc((x + sg * (wd / 2 + 0.003), r, z), (sg, 0, 0), r * 0.6, METAL, rgb('8e9298'), n=18))


def _plate(P, x, y, z, w=0.5, h=0.12):
    P.append(rbox(x, y, z, w, h, 0.03, PAINT, PLATE, r=0.015, rz=0.01))
    for k in range(6):
        P.append(rbox(x - w * 0.36 + k * (w * 0.145), y, z - 0.015, w * 0.07, h * 0.6, 0.012, MATTE, rgb('1a1a1a'), r=0.005, rz=0.004))


def build_sedan(taxi=False):
    P, G = [], []
    P.append(lofted([
        (-0.95, 0, 0.62, 1.60, 0.46, 0.14), (-0.88, 0, 0.64, 1.72, 0.56, 0.18),
        (-0.45, 0, 0.68, 1.78, 0.62, 0.20), (1.5, 0, 0.70, 1.78, 0.62, 0.20),
        (3.45, 0, 0.64, 1.70, 0.50, 0.18)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 0.28, 1.3, 1.55, 0.10, 3.5, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    P.append(rbox(0, 1.20, 1.4, 1.40, 0.40, 1.6, MATTE, rgb('0b0c0e'), r=0.05, rz=0.05))
    G.append(panel((-0.66, 0.97, -0.10), (0.66, 0.97, -0.10), (0.58, 1.42, 0.58), (-0.58, 1.42, 0.58), GLASS, GLASSC))
    P.append(rbox(0, 1.445, 1.35, 1.48, 0.07, 1.55, BODY, NEUTRAL, r=0.03, rz=0.05))
    for s in (-1, 1):
        P.append(cyl((s * 0.71, 0.96, -0.10), (s * 0.63, 1.43, 0.56), 0.055, BODY, NEUTRAL, n=8))
        P.append(rbox(s * 0.66, 0.80, -0.935, 0.36, 0.14, 0.05, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
        P.append(rbox(s * 0.40, 0.80, -0.945, 0.12, 0.08, 0.04, LIGHT, rgb('fff2d0'), r=0.02, rz=0.01, emissive=0.3))
    _plate(P, 0, 0.62, -0.955)
    P.append(rbox(0, 0.37, -0.90, 1.70, 0.20, 0.14, PLASTIC, rgb('1d1e21'), r=0.05, rz=0.05))
    _wheel_pair(P, (-0.80, 0.80), (0.0, 2.65), 0.32, 0.20)
    P.append(rbox(0, 0.995, -0.93, 0.5, 0.03, 0.02, CHROME, CHR, r=0.01, rz=0.008))  # trunk chrome strip
    if taxi:
        P.append(rbox(0, 1.55, 1.35, 0.52, 0.14, 0.24, LIGHT, rgb('ffd54a'), r=0.04, rz=0.04, emissive=0.35))
        P.append(rbox(0, 0.90, -0.93, 1.70, 0.04, 0.02, PAINT, rgb('101010'), r=0.01, rz=0.008))
    info = dict(pivot=(0.0, 1.3), width=1.82, center_z=1.3, cam=dict(dist=7.6, h=2.55, ty=0.85))
    return P, G, info


def build_microbus():
    P, G = [], []
    P.append(lofted([
        (-1.02, 0, 1.18, 1.70, 1.84, 0.17), (-0.95, 0, 1.18, 1.84, 1.96, 0.20),
        (0.0, 0, 1.19, 1.88, 2.02, 0.22), (3.8, 0, 1.19, 1.88, 2.02, 0.22)], BODY, NEUTRAL, nc=4))
    P.append(panel((-0.66, 1.30, -1.045), (0.66, 1.30, -1.045), (0.66, 2.00, -1.045), (-0.66, 2.00, -1.045), MATTE, rgb('0b0c0e')))
    G.append(panel((-0.66, 1.30, -1.06), (0.66, 1.30, -1.06), (0.66, 2.00, -1.06), (-0.66, 2.00, -1.06), GLASS, GLASSC))
    P.append(rbox(0, 1.65, -1.045, 0.025, 1.0, 0.02, MATTE, rgb('222222'), r=0.005, rz=0.004))   # door seam
    P.append(rbox(0, 1.22, -1.045, 1.7, 0.02, 0.02, MATTE, rgb('222222'), r=0.005, rz=0.004))
    P.append(rbox(0, 0.92, -1.045, 1.86, 0.10, 0.025, PAINT, rgb('1e5fb8'), r=0.01, rz=0.008))   # stripe
    for s in (-1, 1):
        P.append(rbox(s * 0.80, 1.18, -1.04, 0.13, 0.62, 0.05, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
        P.append(rbox(s * 0.80, 0.80, -1.04, 0.13, 0.10, 0.04, LIGHT, AMBER, r=0.03, rz=0.02, emissive=0.3))
    _plate(P, 0, 0.66, -1.07, 0.52, 0.13)
    P.append(rbox(0, 0.40, -1.00, 1.88, 0.20, 0.15, PLASTIC, rgb('1d1e21'), r=0.05, rz=0.05))
    P.append(rbox(0, 0.26, 1.4, 1.6, 0.10, 4.0, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    _wheel_pair(P, (-0.82, 0.82), (0.0, 2.7), 0.34, 0.22)
    P.append(rbox(0, 2.22, 1.2, 1.0, 0.10, 1.2, PAINT, rgb('d9d9d9'), r=0.04, rz=0.08))  # roof vent
    info = dict(pivot=(0.0, 1.4), width=1.92, center_z=1.4, cam=dict(dist=8.6, h=3.0, ty=1.15))
    return P, G, info


def build_bus():
    P, G = [], []
    P.append(lofted([
        (-1.25, 0, 1.62, 2.30, 2.80, 0.16), (-1.18, 0, 1.62, 2.46, 2.90, 0.20),
        (0.0, 0, 1.62, 2.52, 2.96, 0.22), (7.0, 0, 1.62, 2.52, 2.96, 0.22)], BODY, NEUTRAL, nc=4))
    P.append(panel((-0.98, 1.80, -1.27), (0.98, 1.80, -1.27), (0.98, 2.62, -1.27), (-0.98, 2.62, -1.27), MATTE, rgb('0b0c0e')))
    G.append(panel((-0.98, 1.80, -1.285), (0.98, 1.80, -1.285), (0.98, 2.62, -1.285), (-0.98, 2.62, -1.285), GLASS, GLASSC))
    P.append(rbox(0, 2.82, -1.28, 1.3, 0.22, 0.04, LIGHT, AMBER, r=0.05, rz=0.02, emissive=0.8))   # route sign
    P.append(rbox(0, 1.45, -1.27, 2.5, 0.16, 0.03, PAINT, rgb('f2f2f2'), r=0.02, rz=0.01))
    P.append(rbox(0, 1.70, -1.27, 2.5, 0.05, 0.03, PAINT, rgb('f2f2f2'), r=0.01, rz=0.01))
    P.append(rbox(0, 0.95, -1.27, 1.5, 0.55, 0.04, MATTE, rgb('141416'), r=0.04, rz=0.015))   # engine grille
    for k in range(6):
        P.append(rbox(0, 0.74 + k * 0.08, -1.29, 1.4, 0.02, 0.015, PLASTIC, rgb('3a3c40'), r=0.006, rz=0.005))
    for s in (-1, 1):
        P.append(rbox(s * 1.08, 1.12, -1.26, 0.14, 0.34, 0.05, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
        P.append(rbox(s * 1.08, 0.80, -1.26, 0.14, 0.16, 0.05, LIGHT, AMBER, r=0.04, rz=0.02, emissive=0.3))
        P.append(rbox(s * 1.08, 1.45, -1.26, 0.12, 0.10, 0.04, LIGHT, rgb('fff2d0'), r=0.03, rz=0.02, emissive=0.3))
    _plate(P, 0, 0.45, -1.30, 0.62, 0.15)
    P.append(rbox(0, 0.36, -1.22, 2.45, 0.22, 0.16, PLASTIC, rgb('1d1e21'), r=0.06, rz=0.06))
    P.append(rbox(0, 3.10, 0.0, 1.4, 0.22, 2.2, PAINT, rgb('dedede'), r=0.08, rz=0.12))
    P.append(rbox(0, 0.30, 2.5, 2.2, 0.12, 8.0, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    _wheel_pair(P, (-1.0, 1.0), (0.0,), 0.5, 0.30)
    _wheel_pair(P, (-0.78, 0.78), (0.0,), 0.5, 0.28)
    info = dict(pivot=(0.0, 2.0), width=2.55, center_z=2.0, cam=dict(dist=11.0, h=3.9, ty=1.5))
    return P, G, info


def build_pickup():
    P, G = [], []
    # cab + hood block
    P.append(lofted([
        (0.80, 0, 1.25, 1.74, 1.00, 0.16), (0.88, 0, 1.28, 1.82, 1.06, 0.2),
        (1.6, 0, 1.30, 1.84, 1.10, 0.22), (2.3, 0, 1.02, 1.84, 0.74, 0.2),
        (3.3, 0, 0.96, 1.78, 0.62, 0.18)], BODY, NEUTRAL, nc=4))
    P.append(panel((-0.62, 1.15, 0.78), (0.62, 1.15, 0.78), (0.62, 1.68, 0.78), (-0.62, 1.68, 0.78), MATTE, rgb('0b0c0e')))
    G.append(panel((-0.62, 1.15, 0.765), (0.62, 1.15, 0.765), (0.62, 1.68, 0.765), (-0.62, 1.68, 0.765), GLASS, GLASSC))
    # bed
    P.append(rbox(0, 0.60, -0.1, 1.64, 0.08, 1.95, MATTE, rgb('1c1c1e'), r=0.02, rz=0.02))
    P.append(rbox(0, 0.86, -1.03, 1.84, 0.62, 0.07, BODY, NEUTRAL, r=0.05, rz=0.03))
    for s in (-1, 1):
        P.append(rbox(s * 0.89, 0.92, -0.06, 0.07, 0.60, 2.0, BODY, NEUTRAL, r=0.03, rz=0.03))
    P.append(rbox(0, 0.86, 0.72, 1.84, 0.62, 0.07, BODY, NEUTRAL, r=0.05, rz=0.03))
    # cargo: crates + sacks (fixed colours)
    for k, (x, z, c) in enumerate([(-0.42, -0.45, 'b5793a'), (0.38, -0.45, 'a8692e'), (-0.42, 0.18, 'c0893f'), (0.38, 0.18, 'b5793a')]):
        P.append(rbox(x, 0.98, z, 0.70, 0.32, 0.56, FABRIC, rgb(c), r=0.03, rz=0.03))
    for x, z in [(-0.2, -0.15), (0.2, 0.40)]:
        P.append(rbox(x, 1.28, z, 0.62, 0.26, 0.52, FABRIC, rgb('d9cfae'), r=0.1, rz=0.1))
    for s in (-1, 1):
        P.append(rbox(s * 0.72, 0.75, -1.07, 0.22, 0.12, 0.05, LIGHT, TAIL, r=0.04, rz=0.02, emissive=0.5))
    _plate(P, 0, 0.60, -1.09)
    P.append(rbox(0, 0.38, -1.05, 1.80, 0.16, 0.14, PLASTIC, rgb('1d1e21'), r=0.05, rz=0.05))
    P.append(rbox(0, 0.28, 1.0, 1.5, 0.10, 4.0, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    _wheel_pair(P, (-0.80, 0.80), (0.0, 2.6), 0.36, 0.24)
    info = dict(pivot=(0.0, 1.2), width=1.86, center_z=1.2, cam=dict(dist=8.0, h=2.9, ty=1.0))
    return P, G, info



# ====================================================== "Tuk-tuk Koko": cute classic tuk with a happy face on the back
def build_koko():
    P, G, info = build_tuktuk()
    W_ = rgb('ffffff'); K_ = rgb('15161a'); PINK = rgb('ff5fa2'); YEL = rgb('ffd400'); MOUTH = rgb('7a0f1c')
    # ears (round) + inner pink
    for s in (-1, 1):
        P.append(ellipsoid((s * 0.48, 1.74, 0.05), 0.15, 0.15, 0.07, PAINT, rgb('3a2a22')))
        P.append(ellipsoid((s * 0.48, 1.74, -0.015), 0.095, 0.095, 0.03, PAINT, PINK))
    # antenna with a ball
    P.append(cyl((0, 1.62, 0.10), (0, 1.92, 0.10), 0.014, CHROME, CHR))
    P.append(ellipsoid((0, 1.97, 0.10), 0.06, 0.06, 0.06, PAINT, YEL, emissive=0.25))
    # big eyes on the rear window
    for s in (-1, 1):
        P.append(ellipsoid((s * 0.25, 1.30, -0.52), 0.125, 0.135, 0.035, PAINT, W_))
        P.append(ellipsoid((s * 0.25 + s * -0.015, 1.29, -0.555), 0.060, 0.068, 0.02, PAINT, K_))
        P.append(ellipsoid((s * 0.25 + s * -0.035, 1.325, -0.575), 0.020, 0.022, 0.01, PAINT, W_))
        P.append(ellipsoid((s * 0.25, 1.46, -0.52), 0.13, 0.02, 0.03, PAINT, K_))   # eyebrow
    # smile on the rear wall
    for i in range(11):
        x = -0.30 + i * 0.06
        y = 0.90 + 0.15 * (x / 0.30) ** 2
        P.append(ellipsoid((x, y, -0.575), 0.032, 0.032, 0.016, PAINT, MOUTH))
    # rosy cheeks
    for s in (-1, 1):
        P.append(ellipsoid((s * 0.46, 1.02, -0.575), 0.07, 0.045, 0.012, PAINT, PINK))
    # rainbow stripes on the roof edge
    for k, col in enumerate(('ff3b30', 'ff9500', 'ffd400', '34c759', '0a84ff')):
        P.append(rbox(-0.40 + k * 0.20, 1.665, -0.40, 0.18, 0.02, 0.05, PAINT, rgb(col), r=0.008, rz=0.008))
    return P, G, info


BUILDERS = {'koko': build_koko, 'tuk': build_tuktuk, 'ape': build_ape, 'sedan': lambda: build_sedan(False), 'taxi': lambda: build_sedan(True),
            'microbus': build_microbus, 'bus': build_bus, 'pickup': build_pickup}
