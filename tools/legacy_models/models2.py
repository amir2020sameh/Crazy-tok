"""Extra vehicles: bicycle (bread-tray rider), motorcycle, scooter, tractor, semi-trailer, hatchback, SUV, Fiat-128 style.
Rear view, Z forward. Rider/driver parts use SKIN/SHIRT/HAT materials so they recolour like the tuk drivers."""
import numpy as np
from kit3d import *
from models import *
from models import _wheel_pair, _plate

JEANS = rgb('2b3a55'); SHOE = rgb('1a1a1c'); WOOD = rgb('b88a4a'); BREAD = rgb('d9a85a'); BREAD2 = rgb('c48f45')


def _tire(P, x, y, z, r, wd, rim_col=None, rim_mat=None):
    prof = [(-wd / 2, r * 0.80), (-wd / 2 + 0.01, r * 0.94), (-wd * 0.3, r), (wd * 0.3, r), (wd / 2 - 0.01, r * 0.94), (wd / 2, r * 0.80)]
    P.append(tube_profile((1, 0, 0), (x, y, z), prof, RUBBER, rgb('161616'), n=30))
    for sg in (-1, 1):
        if rim_mat is None:
            P.append(disc((x + sg * (wd / 2 + 0.002), y, z), (sg, 0, 0), r * 0.62, METAL, rgb('8c9096'), n=20))
        else:
            P.append(disc((x + sg * (wd / 2 + 0.002), y, z), (sg, 0, 0), r * 0.62, rim_mat, rim_col, n=20))


def _limb(P, a, b, r, mat, col):
    P.append(cyl(a, b, r, mat, col, n=10))


def build_bicycle():
    """Egyptian bread-delivery bike: rider balancing a tray of aish on his head."""
    P, G = [], []
    r = 0.34
    _tire(P, 0, r, 0.0, r, 0.045)
    _tire(P, 0, r, 1.02, r, 0.04)
    # rear fender (tint) + rack + lights
    arch = tube_profile((1, 0, 0), (0, r, 0.0), [(-0.035, r + 0.03), (-0.03, r + 0.05), (0.03, r + 0.05), (0.035, r + 0.03)], BODY, NEUTRAL, n=36, cap0=False, cap1=False)
    P.append(filter_tris(arch, lambda c: c[1] > 0.42))
    P.append(rbox(0, 0.62, -0.10, 0.26, 0.02, 0.40, METAL, MGRAY, r=0.008, rz=0.01))
    P.append(rbox(0, 0.52, -0.33, 0.07, 0.07, 0.03, LIGHT, TAIL, r=0.02, rz=0.01, emissive=0.7))
    P.append(rbox(0, 0.40, -0.325, 0.05, 0.035, 0.02, PAINT, rgb('ffffff'), r=0.01, rz=0.005))
    # frame (tint)
    for s in (-1, 1):
        P.append(cyl((s * 0.045, 0.34, -0.01), (s * 0.012, 0.86, 0.24), 0.017, BODY, NEUTRAL, n=8))
        P.append(cyl((s * 0.05, 0.34, 1.02), (s * 0.02, 0.98, 0.92), 0.016, METAL, MGRAY, n=8))
    P.append(cyl((0, 0.84, 0.22), (0, 0.90, 0.88), 0.021, BODY, NEUTRAL, n=8))
    P.append(cyl((0, 0.34, 0.42), (0, 0.86, 0.22), 0.021, BODY, NEUTRAL, n=8))
    P.append(cyl((0, 0.98, 0.92), (0, 1.08, 0.88), 0.018, METAL, MGRAY, n=8))
    P.append(cyl((-0.27, 1.07, 0.88), (0.27, 1.07, 0.88), 0.013, CHROME, CHR, n=8))
    for s in (-1, 1):
        P.append(cyl((s * 0.255, 1.07, 0.88), (s * 0.30, 1.07, 0.88), 0.020, FABRIC, rgb('151515'), n=8))
    P.append(rbox(0, 0.93, 0.12, 0.17, 0.05, 0.26, FABRIC, rgb('1d1d1f'), r=0.02, rz=0.05))
    # pedals + shoes
    for s in (-1, 1):
        P.append(cyl((s * 0.12, 0.32, 0.50), (s * 0.12, 0.32, 0.50), 0.02, METAL, MGRAY, n=6))
        P.append(rbox(s * 0.15, 0.30 if s < 0 else 0.55, 0.50, 0.09, 0.07, 0.22, FABRIC, SHOE, r=0.02, rz=0.04))
    # legs (jeans)
    _limb(P, (-0.09, 0.98, 0.16), (-0.15, 0.66, 0.55), 0.058, FABRIC, JEANS)
    _limb(P, (-0.15, 0.66, 0.55), (-0.15, 0.36, 0.50), 0.048, FABRIC, JEANS)
    _limb(P, (0.09, 0.98, 0.16), (0.15, 0.86, 0.60), 0.058, FABRIC, JEANS)
    _limb(P, (0.15, 0.86, 0.60), (0.15, 0.60, 0.50), 0.048, FABRIC, JEANS)
    # torso, arms, head
    P.append(ellipsoid((0, 1.28, 0.34), 0.20, 0.30, 0.14, SHIRT, NEUTRAL))
    P.append(ellipsoid((0, 1.50, 0.38), 0.24, 0.09, 0.12, SHIRT, NEUTRAL))
    for s in (-1, 1):
        _limb(P, (s * 0.22, 1.50, 0.40), (s * 0.27, 1.10, 0.88), 0.042, SHIRT, NEUTRAL)
        P.append(ellipsoid((s * 0.275, 1.07, 0.88), 0.035, 0.035, 0.04, SKIN, NEUTRAL))
    P.append(cyl((0, 1.55, 0.44), (0, 1.66, 0.46), 0.05, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.74, 0.47), 0.10, 0.12, 0.11, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.775, 0.465), 0.112, 0.085, 0.12, HAT, NEUTRAL, cut=lambda p: (p[1] > 1.76) or (p[2] < 0.43 and p[1] > 1.70)))
    # bread tray on the head
    P.append(rbox(0, 1.90, 0.47, 0.74, 0.035, 0.62, FABRIC, WOOD, r=0.012, rz=0.02))
    for row in range(3):
        for k in range(5):
            x = -0.28 + k * 0.14
            P.append(ellipsoid((x, 1.97 + row * 0.055, 0.30 + row * 0.0), 0.062, 0.028, 0.075, FABRIC, BREAD if (k + row) % 2 == 0 else BREAD2))
            P.append(ellipsoid((x, 1.97 + row * 0.055, 0.50), 0.062, 0.028, 0.075, FABRIC, BREAD2 if (k + row) % 2 == 0 else BREAD))
            P.append(ellipsoid((x, 1.97 + row * 0.055, 0.68), 0.062, 0.028, 0.075, FABRIC, BREAD if (k + row) % 2 else BREAD2))
    info = dict(pivot=(0.0, 0.5), width=0.80, center_z=0.5, fill=0.27, cam=dict(dist=7.5, h=2.7, ty=0.95))
    return P, G, info


def build_motorcycle():
    P, G = [], []
    r = 0.31
    _tire(P, 0, r, 0.0, r, 0.15)
    _tire(P, 0, r, 1.32, r, 0.10)
    # tail section (tint) + side covers
    P.append(lofted([(-0.34, 0, 0.70, 0.16, 0.12, 0.05), (-0.26, 0, 0.71, 0.22, 0.17, 0.07),
                     (0.10, 0, 0.73, 0.28, 0.20, 0.08), (0.55, 0, 0.74, 0.30, 0.20, 0.08)], BODY, NEUTRAL, nc=4))
    for s in (-1, 1):
        P.append(rbox(s * 0.16, 0.60, 0.40, 0.045, 0.30, 0.60, BODY, NEUTRAL, r=0.02, rz=0.05))
    # rear fender + plate + lights
    arch = tube_profile((1, 0, 0), (0, r, 0.0), [(-0.09, r + 0.025), (-0.08, r + 0.04), (0.08, r + 0.04), (0.09, r + 0.025)], PLASTIC, rgb('1d1e21'), n=36, cap0=False, cap1=False)
    P.append(filter_tris(arch, lambda c: c[1] > 0.40 and c[2] < 0.05))
    P.append(rbox(0, 0.73, -0.345, 0.17, 0.065, 0.035, LIGHT, TAIL, r=0.02, rz=0.012, emissive=0.7))
    for s in (-1, 1):
        P.append(cyl((s * 0.10, 0.66, -0.20), (s * 0.15, 0.68, -0.34), 0.012, METAL, MGRAY, n=6))
        P.append(rbox(s * 0.16, 0.68, -0.355, 0.055, 0.035, 0.03, LIGHT, AMBER, r=0.012, rz=0.01, emissive=0.5))
    _plate(P, 0, 0.55, -0.31, 0.30, 0.095)
    # seat + grab rail + swingarm + shocks + exhaust
    P.append(rbox(0, 0.84, 0.50, 0.30, 0.10, 0.80, FABRIC, rgb('1b1b1d'), r=0.04, rz=0.06))
    P.append(cyl((-0.12, 0.88, -0.10), (0.12, 0.88, -0.10), 0.014, CHROME, CHR, n=8))
    for s in (-1, 1):
        P.append(cyl((s * 0.12, 0.88, -0.10), (s * 0.12, 0.86, 0.22), 0.014, CHROME, CHR, n=8))
        P.append(cyl((s * 0.10, 0.34, 0.0), (s * 0.08, 0.42, 0.62), 0.028, METAL, MGRAY, n=8))
        P.append(cyl((s * 0.15, 0.36, 0.05), (s * 0.13, 0.70, 0.28), 0.020, CHROME, CHR, n=8))
        P.append(cyl((s * 0.15, 0.40, 0.05), (s * 0.13, 0.66, 0.26), 0.032, METAL, rgb('c9a227') if s > 0 else rgb('c9a227'), n=8))
    P.append(cyl((0.19, 0.27, 0.62), (0.21, 0.33, -0.46), 0.05, CHROME, CHR, n=12))
    P.append(disc((0.21, 0.33, -0.46), (0, 0, -1), 0.03, MATTE, rgb('050505')))
    # front end
    for s in (-1, 1):
        P.append(cyl((s * 0.07, 0.31, 1.32), (s * 0.075, 1.02, 1.16), 0.022, CHROME, CHR, n=8))
    P.append(ellipsoid((0, 1.00, 1.34), 0.10, 0.10, 0.08, LIGHT, rgb('fff6d6'), emissive=0.5))
    P.append(ellipsoid((0, 0.95, 0.95), 0.17, 0.13, 0.30, BODY, NEUTRAL))      # tank
    # rider
    for s in (-1, 1):
        _limb(P, (s * 0.13, 0.92, 0.50), (s * 0.27, 0.80, 0.98), 0.065, FABRIC, JEANS)
        _limb(P, (s * 0.27, 0.80, 0.98), (s * 0.27, 0.40, 0.90), 0.052, FABRIC, JEANS)
        P.append(rbox(s * 0.27, 0.34, 0.97, 0.10, 0.07, 0.24, FABRIC, SHOE, r=0.02, rz=0.05))
    P.append(ellipsoid((0, 1.20, 0.60), 0.24, 0.32, 0.16, SHIRT, NEUTRAL))
    P.append(ellipsoid((0, 1.44, 0.66), 0.27, 0.09, 0.13, SHIRT, NEUTRAL))
    for s in (-1, 1):
        _limb(P, (s * 0.25, 1.44, 0.70), (s * 0.38, 1.13, 1.17), 0.046, SHIRT, NEUTRAL)
        P.append(ellipsoid((s * 0.385, 1.12, 1.18), 0.04, 0.04, 0.045, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 1.67, 0.72), 0.135, 0.15, 0.16, HAT, NEUTRAL))          # helmet
    P.append(rbox(0, 1.55, 0.74, 0.20, 0.06, 0.20, SKIN, NEUTRAL, r=0.02, rz=0.04))   # neck
    # handlebar + mirrors
    P.append(cyl((-0.42, 1.12, 1.18), (0.42, 1.12, 1.18), 0.016, CHROME, CHR, n=8))
    for s in (-1, 1):
        P.append(cyl((s * 0.34, 1.13, 1.17), (s * 0.41, 1.36, 1.10), 0.010, CHROME, CHR, n=6))
        P.append(ellipsoid((s * 0.41, 1.385, 1.09), 0.065, 0.045, 0.014, CHROME, CHR))
    info = dict(pivot=(0.0, 0.65), width=0.86, center_z=0.65, fill=0.30, cam=dict(dist=7.2, h=2.6, ty=0.85))
    return P, G, info


def build_scooter():
    P, G = [], []
    r = 0.21
    _tire(P, 0, r, 0.0, r, 0.11)
    _tire(P, 0, r, 1.15, r, 0.09)
    # rear cowl (tint)
    P.append(lofted([(-0.32, 0, 0.56, 0.30, 0.34, 0.12), (-0.26, 0, 0.58, 0.42, 0.44, 0.16),
                     (0.10, 0, 0.62, 0.50, 0.50, 0.19), (0.62, 0, 0.64, 0.46, 0.46, 0.17)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 0.80, -0.29, 0.30, 0.06, 0.03, LIGHT, TAIL, r=0.02, rz=0.01, emissive=0.7))
    for s in (-1, 1):
        P.append(rbox(s * 0.19, 0.72, -0.29, 0.06, 0.04, 0.03, LIGHT, AMBER, r=0.015, rz=0.01, emissive=0.5))
    _plate(P, 0, 0.50, -0.30, 0.26, 0.085)
    P.append(rbox(0, 0.92, 0.28, 0.30, 0.08, 0.60, FABRIC, rgb('1b1b1d'), r=0.03, rz=0.05))
    P.append(cyl((-0.14, 0.97, -0.05), (0.14, 0.97, -0.05), 0.012, CHROME, CHR, n=8))
    P.append(cyl((0.12, 0.25, 0.10), (0.13, 0.26, -0.36), 0.04, CHROME, CHR, n=10))
    # floorboard + leg shield (tint)
    P.append(rbox(0, 0.22, 0.88, 0.40, 0.04, 0.52, PLASTIC, rgb('2a2b2e'), r=0.015, rz=0.02))
    P.append(rbox(0, 0.62, 1.12, 0.34, 0.70, 0.10, BODY, NEUTRAL, r=0.06, rz=0.04))
    P.append(cyl((0, 0.21, 1.15), (0, 0.98, 1.22), 0.022, CHROME, CHR, n=8))
    # rider (upright)
    for s in (-1, 1):
        _limb(P, (s * 0.12, 1.00, 0.20), (s * 0.18, 0.88, 0.80), 0.062, FABRIC, JEANS)
        _limb(P, (s * 0.18, 0.88, 0.80), (s * 0.18, 0.30, 0.86), 0.050, FABRIC, JEANS)
        P.append(rbox(s * 0.18, 0.26, 0.92, 0.10, 0.06, 0.24, FABRIC, SHOE, r=0.02, rz=0.05))
    P.append(ellipsoid((0, 1.32, 0.18), 0.22, 0.32, 0.15, SHIRT, NEUTRAL))
    P.append(ellipsoid((0, 1.56, 0.20), 0.25, 0.09, 0.12, SHIRT, NEUTRAL))
    for s in (-1, 1):
        _limb(P, (s * 0.24, 1.54, 0.24), (s * 0.31, 1.18, 1.26), 0.044, SHIRT, NEUTRAL)
        P.append(ellipsoid((s * 0.315, 1.16, 1.27), 0.038, 0.038, 0.045, SKIN, NEUTRAL))
    P.append(rbox(0, 1.64, 0.22, 0.18, 0.06, 0.18, SKIN, NEUTRAL, r=0.02, rz=0.04))
    P.append(ellipsoid((0, 1.78, 0.24), 0.125, 0.14, 0.15, HAT, NEUTRAL))
    # handlebar cowl + mirrors
    P.append(rbox(0, 1.12, 1.24, 0.46, 0.12, 0.20, BODY, NEUTRAL, r=0.04, rz=0.06))
    P.append(cyl((-0.34, 1.16, 1.27), (0.34, 1.16, 1.27), 0.015, CHROME, CHR, n=8))
    for s in (-1, 1):
        P.append(cyl((s * 0.28, 1.20, 1.24), (s * 0.34, 1.40, 1.17), 0.010, CHROME, CHR, n=6))
        P.append(ellipsoid((s * 0.34, 1.425, 1.16), 0.06, 0.042, 0.014, CHROME, CHR))
    info = dict(pivot=(0.0, 0.62), width=0.70, center_z=0.62, fill=0.30, cam=dict(dist=7.0, h=2.6, ty=0.85))
    return P, G, info


def build_tractor():
    P, G = [], []
    R, WD = 0.80, 0.44
    for s in (-1, 1):
        _tire(P, s * 0.98, R, 0.0, R, WD, rim_col=NEUTRAL, rim_mat=BODY)
        # tread lugs (fixed dark) on the back face of the rear tyres
        for k in range(14):
            a = -np.pi / 2 + (k - 6.5) * 0.22
            P.append(rbox(s * 0.98, R + R * 0.93 * np.cos(a + np.pi) * -1 + 0.0, 0.0, WD * 0.96, 0.05, 0.05, RUBBER, rgb('0f0f10'), r=0.01, rz=0.01)) if False else None
        arch = tube_profile((1, 0, 0), (s * 0.98, R, 0.0), [(-0.29, R + 0.06), (-0.27, R + 0.09), (0.27, R + 0.09), (0.29, R + 0.06)], BODY, NEUTRAL, n=40, cap0=False, cap1=False)
        P.append(filter_tris(arch, lambda c: c[1] > R + 0.25))
        P.append(rbox(s * 0.98, 1.62, 0.05, 0.62, 0.05, 1.05, BODY, NEUTRAL, r=0.02, rz=0.05))
        P.append(rbox(s * 1.22, 1.48, -0.46, 0.10, 0.08, 0.04, LIGHT, TAIL, r=0.02, rz=0.01, emissive=0.7))
        P.append(rbox(s * 0.98, 1.48, -0.48, 0.18, 0.06, 0.04, LIGHT, AMBER, r=0.02, rz=0.01, emissive=0.4))
        # front wheels
        _tire(P, s * 0.66, 0.46, 2.35, 0.46, 0.20, rim_col=NEUTRAL, rim_mat=BODY)
    P.append(cyl((-0.98, 0.80, 0.0), (0.98, 0.80, 0.0), 0.14, METAL, MGRAY, n=12))
    # transmission housing + chassis (tint)
    P.append(lofted([(-0.30, 0, 0.98, 0.64, 0.72, 0.14), (0.0, 0, 1.00, 0.70, 0.80, 0.16), (0.90, 0, 1.08, 0.66, 0.74, 0.14)], BODY, NEUTRAL, nc=4))
    P.append(lofted([(0.85, 0, 1.22, 0.70, 0.62, 0.14), (1.60, 0, 1.28, 0.66, 0.62, 0.16), (2.55, 0, 1.18, 0.56, 0.56, 0.14)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 1.54, 2.64, 0.46, 0.34, 0.06, METAL, MGRAY, r=0.03, rz=0.02))
    # exhaust + air filter
    P.append(cyl((0.18, 1.45, 1.60), (0.18, 2.55, 1.60), 0.045, METAL, rgb('3a3b3e'), n=10))
    P.append(cyl((0.18, 2.55, 1.60), (0.18, 2.62, 1.60), 0.07, METAL, rgb('222324'), n=10))
    # seat + backrest
    P.append(rbox(0, 1.40, 0.18, 0.44, 0.08, 0.42, FABRIC, rgb('1c1c1e'), r=0.03, rz=0.05))
    P.append(rbox(0, 1.58, -0.06, 0.40, 0.30, 0.07, FABRIC, rgb('1c1c1e'), r=0.04, rz=0.03))
    P.append(rbox(0, 1.22, 0.20, 0.16, 0.34, 0.16, METAL, MGRAY, r=0.03, rz=0.03))
    # driver
    for s in (-1, 1):
        _limb(P, (s * 0.12, 1.50, 0.20), (s * 0.16, 1.62, 0.78), 0.07, FABRIC, JEANS)
        _limb(P, (s * 0.16, 1.62, 0.78), (s * 0.18, 1.18, 0.86), 0.055, FABRIC, JEANS)
        P.append(rbox(s * 0.18, 1.12, 0.92, 0.11, 0.07, 0.26, FABRIC, SHOE, r=0.02, rz=0.05))
    P.append(ellipsoid((0, 1.92, 0.28), 0.24, 0.34, 0.16, SHIRT, NEUTRAL))
    P.append(ellipsoid((0, 2.18, 0.30), 0.27, 0.09, 0.13, SHIRT, NEUTRAL))
    for s in (-1, 1):
        _limb(P, (s * 0.26, 2.16, 0.34), (s * 0.20, 1.98, 0.88), 0.048, SHIRT, NEUTRAL)
        P.append(ellipsoid((s * 0.20, 1.96, 0.90), 0.04, 0.04, 0.045, SKIN, NEUTRAL))
    P.append(cyl((0, 2.28, 0.32), (0, 2.38, 0.34), 0.06, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 2.48, 0.35), 0.115, 0.135, 0.125, SKIN, NEUTRAL))
    P.append(ellipsoid((0, 2.53, 0.345), 0.128, 0.10, 0.138, HAT, NEUTRAL, cut=lambda p: (p[1] > 2.51) or (p[2] < 0.30 and p[1] > 2.44)))
    # steering wheel
    P.append(cyl((0, 1.70, 1.10), (0, 1.98, 0.92), 0.025, METAL, MGRAY, n=8))
    P.append(disc((0, 2.00, 0.90), (0, 0.6, -0.8), 0.22, PLASTIC, rgb('1d1e21'), n=20))
    # rear hitch, PTO, plate
    P.append(cyl((0, 0.55, 0.20), (0, 0.55, -0.62), 0.045, METAL, MGRAY, n=8))
    P.append(rbox(0, 0.55, -0.66, 0.16, 0.10, 0.08, METAL, MGRAY, r=0.03, rz=0.02))
    P.append(cyl((0, 0.92, 0.0), (0, 0.92, -0.42), 0.04, METAL, rgb('8c9096'), n=8))
    _plate(P, 0, 1.00, -0.33, 0.40, 0.10)
    info = dict(pivot=(0.0, 1.0), width=2.40, center_z=1.0, fill=0.52, cam=dict(dist=11.5, h=4.6, ty=1.15))
    return P, G, info


def build_trailer():
    P, G = [], []
    CH = 1.20   # chassis top
    # chassis rails + floor
    P.append(rbox(0, 1.00, 6.4, 2.44, 0.30, 13.0, MATTE, rgb('1b1c1f'), r=0.03, rz=0.05))
    P.append(rbox(0, 0.70, 1.5, 1.10, 0.18, 3.0, MATTE, rgb('141416'), r=0.02, rz=0.03))
    # container (tint) with ribs, doors, locking rods
    P.append(rbox(0, CH + 1.35, 3.2, 2.52, 2.70, 6.2, BODY, NEUTRAL, r=0.05, rz=0.04))
    P.append(rbox(0, CH + 1.35, -0.06, 2.46, 2.50, 0.06, BODY, NEUTRAL, r=0.03, rz=0.02))
    for k in range(-5, 6):
        P.append(rbox(k * 0.21, CH + 1.35, -0.10, 0.07, 2.40, 0.05, PAINT, rgb('d8d8d8') if False else NEUTRAL, r=0.01, rz=0.01)) if False else None
    for x in (-0.95, -0.55, 0.55, 0.95):
        P.append(cyl((x, CH + 0.20, -0.14), (x, CH + 2.45, -0.14), 0.022, CHROME, CHR, n=8))
        P.append(rbox(x, CH + 1.20, -0.17, 0.10, 0.20, 0.04, METAL, MGRAY, r=0.02, rz=0.01))
    P.append(rbox(0, CH + 1.35, -0.12, 0.03, 2.45, 0.03, MATTE, rgb('111111'), r=0.008, rz=0.008))
    for k in range(10):
        P.append(rbox(-1.08 + k * 0.24, CH + 2.70, -0.02, 0.10, 0.10, 0.06, BODY, NEUTRAL, r=0.02, rz=0.02))
    # bumper (ICC) with reflective tape + lights + plate + mud flaps
    P.append(rbox(0, 0.62, -0.42, 2.34, 0.26, 0.12, PAINT, rgb('d9d9d9'), r=0.05, rz=0.04))
    for k in range(8):
        P.append(rbox(-1.02 + k * 0.29, 0.62, -0.49, 0.15, 0.20, 0.02, PAINT, rgb('d01818'), r=0.01, rz=0.005))
    for s in (-1, 1):
        P.append(rbox(s * 1.04, 1.06, -0.30, 0.18, 0.22, 0.05, LIGHT, TAIL, r=0.05, rz=0.02, emissive=0.7))
        P.append(rbox(s * 0.82, 1.06, -0.30, 0.10, 0.12, 0.04, LIGHT, AMBER, r=0.03, rz=0.02, emissive=0.4))
        P.append(rbox(s * 0.90, 0.36, 1.9, 0.30, 0.55, 0.04, RUBBER, rgb('111111'), r=0.02, rz=0.01))
    _plate(P, 0, 0.98, -0.34, 0.52, 0.13)
    # three axles of dual wheels
    for z in (1.0, 2.3, 3.6):
        _wheel_pair(P, (-1.02, -0.72, 0.72, 1.02), (z,), 0.50, 0.26)
    # tractor unit ahead (visible above the chassis)
    P.append(lofted([(11.6, 0, 2.00, 2.46, 1.80, 0.20), (12.0, 0, 2.05, 2.50, 2.0, 0.22), (14.0, 0, 2.05, 2.50, 2.0, 0.22), (14.9, 0, 1.55, 2.40, 1.3, 0.2)],
                     PAINT, rgb('d9dde2'), nc=4))
    P.append(rbox(0, 3.20, 12.0, 2.30, 0.40, 1.6, PAINT, rgb('d9dde2'), r=0.1, rz=0.2))
    P.append(rbox(0, 1.35, 12.2, 2.0, 0.30, 4.0, MATTE, rgb('141416'), r=0.03, rz=0.05))
    _wheel_pair(P, (-1.02, 1.02), (12.4, 13.7), 0.52, 0.30)
    info = dict(pivot=(0.0, 2.0), width=2.60, center_z=2.0, fill=0.42, cam=dict(dist=19.0, h=7.6, ty=1.9))
    return P, G, info


def build_hatch():
    P, G = [], []
    P.append(lofted([(-0.82, 0, 0.60, 1.52, 0.46, 0.14), (-0.76, 0, 0.64, 1.64, 0.58, 0.18), (-0.30, 0, 0.70, 1.70, 0.62, 0.20),
                     (1.2, 0, 0.72, 1.70, 0.60, 0.20), (3.0, 0, 0.64, 1.62, 0.48, 0.18)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 0.28, 1.2, 1.5, 0.10, 3.2, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    # cabin: sloped tailgate glass, roof (tint)
    P.append(rbox(0, 1.22, 0.85, 1.46, 0.50, 1.7, MATTE, rgb('0b0c0e'), r=0.05, rz=0.05))
    G.append(panel((-0.64, 0.98, -0.62), (0.64, 0.98, -0.62), (0.56, 1.42, 0.05), (-0.56, 1.42, 0.05), GLASS, GLASSC))
    P.append(rbox(0, 1.455, 0.80, 1.50, 0.07, 1.6, BODY, NEUTRAL, r=0.03, rz=0.06))
    P.append(rbox(0, 1.45, -0.08, 1.40, 0.05, 0.22, BODY, NEUTRAL, r=0.02, rz=0.03))   # roof spoiler
    for s in (-1, 1):
        P.append(cyl((s * 0.74, 0.96, -0.66), (s * 0.66, 1.44, 0.04), 0.055, BODY, NEUTRAL, n=8))
        P.append(rbox(s * 0.68, 0.96, -0.83, 0.14, 0.46, 0.05, LIGHT, TAIL, r=0.05, rz=0.02, emissive=0.5))
        P.append(rbox(s * 0.68, 0.70, -0.84, 0.12, 0.07, 0.04, LIGHT, AMBER, r=0.02, rz=0.01, emissive=0.3))
    P.append(rbox(0, 1.00, -0.84, 0.05, 0.40, 0.04, MATTE, rgb('222222'), r=0.01, rz=0.01)) if False else None
    _plate(P, 0, 0.74, -0.86, 0.46, 0.11)
    P.append(rbox(0, 0.40, -0.80, 1.62, 0.20, 0.14, PLASTIC, rgb('1d1e21'), r=0.05, rz=0.05))
    _wheel_pair(P, (-0.78, 0.78), (0.0, 2.35), 0.31, 0.19)
    info = dict(pivot=(0.0, 1.1), width=1.74, center_z=1.1, fill=0.50, cam=dict(dist=7.4, h=2.5, ty=0.85))
    return P, G, info


def build_suv():
    P, G = [], []
    P.append(lofted([(-0.95, 0, 0.80, 1.72, 0.66, 0.14), (-0.88, 0, 0.84, 1.86, 0.80, 0.18), (-0.3, 0, 0.88, 1.90, 0.84, 0.20),
                     (1.8, 0, 0.90, 1.90, 0.82, 0.20), (3.5, 0, 0.84, 1.80, 0.66, 0.18)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 0.36, 1.3, 1.6, 0.12, 4.0, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    P.append(rbox(0, 1.55, 1.3, 1.62, 0.55, 2.7, MATTE, rgb('0b0c0e'), r=0.06, rz=0.06))
    G.append(panel((-0.72, 1.18, -0.20), (0.72, 1.18, -0.20), (0.66, 1.78, -0.12), (-0.66, 1.78, -0.12), GLASS, GLASSC))
    P.append(rbox(0, 1.84, 1.25, 1.66, 0.08, 2.6, BODY, NEUTRAL, r=0.03, rz=0.06))
    for s in (-1, 1):
        P.append(cyl((s * 0.80, 1.14, -0.20), (s * 0.72, 1.82, -0.10), 0.06, BODY, NEUTRAL, n=8))
        P.append(rbox(s * 0.72, 1.06, -0.98, 0.16, 0.36, 0.05, LIGHT, TAIL, r=0.05, rz=0.02, emissive=0.5))
        P.append(rbox(s * 0.72, 0.78, -0.98, 0.14, 0.08, 0.04, LIGHT, AMBER, r=0.02, rz=0.01, emissive=0.3))
        P.append(cyl((s * 0.62, 1.93, 0.1), (s * 0.62, 1.93, 2.3), 0.025, CHROME, CHR, n=8))   # roof rails
    # spare wheel on the tailgate
    P.append(tube_profile((0, 0, 1), (0, 1.25, -1.10), [(-0.11, 0.30), (-0.10, 0.34), (0.10, 0.34), (0.11, 0.30)], RUBBER, rgb('161616'), n=28))
    P.append(disc((0, 1.25, -1.215), (0, 0, -1), 0.2, METAL, rgb('8c9096'), n=20))
    P.append(disc((0, 1.25, -1.225), (0, 0, -1), 0.07, CHROME, CHR, n=12))
    _plate(P, 0, 0.64, -1.00, 0.5, 0.12)
    P.append(rbox(0, 0.46, -0.98, 1.84, 0.22, 0.14, PLASTIC, rgb('1d1e21'), r=0.05, rz=0.05))
    _wheel_pair(P, (-0.84, 0.84), (0.0, 2.75), 0.40, 0.25)
    info = dict(pivot=(0.0, 1.3), width=1.98, center_z=1.3, fill=0.50, cam=dict(dist=8.4, h=3.0, ty=1.05))
    return P, G, info


def build_fiat():
    """Boxy little 1970s saloon (Fiat 128 style) - very common on Egyptian streets."""
    P, G = [], []
    P.append(lofted([(-0.72, 0, 0.58, 1.40, 0.44, 0.07), (-0.68, 0, 0.60, 1.52, 0.54, 0.09), (-0.30, 0, 0.64, 1.58, 0.58, 0.10),
                     (1.1, 0, 0.66, 1.58, 0.56, 0.10), (2.5, 0, 0.60, 1.52, 0.44, 0.09)], BODY, NEUTRAL, nc=4))
    P.append(rbox(0, 0.26, 1.0, 1.4, 0.10, 2.9, MATTE, rgb('0e0e10'), r=0.02, rz=0.02))
    P.append(rbox(0, 1.12, 0.85, 1.36, 0.50, 1.5, MATTE, rgb('0b0c0e'), r=0.03, rz=0.03))
    G.append(panel((-0.60, 0.92, -0.10), (0.60, 0.92, -0.10), (0.56, 1.34, 0.02), (-0.56, 1.34, 0.02), GLASS, GLASSC))
    P.append(rbox(0, 1.37, 0.85, 1.42, 0.06, 1.5, BODY, NEUTRAL, r=0.02, rz=0.03))
    for s in (-1, 1):
        P.append(cyl((s * 0.67, 0.90, -0.10), (s * 0.62, 1.36, 0.02), 0.05, BODY, NEUTRAL, n=8))
        P.append(ellipsoid((s * 0.58, 0.76, -0.72), 0.10, 0.075, 0.03, LIGHT, TAIL, emissive=0.55))
        P.append(ellipsoid((s * 0.40, 0.76, -0.72), 0.045, 0.045, 0.025, LIGHT, rgb('fff2d0'), emissive=0.3))
    P.append(rbox(0, 0.90, -0.70, 0.30, 0.035, 0.03, CHROME, CHR, r=0.01, rz=0.008))   # trunk handle
    _plate(P, 0, 0.60, -0.745, 0.44, 0.11)
    P.append(rbox(0, 0.40, -0.74, 1.56, 0.07, 0.07, CHROME, CHR, r=0.03, rz=0.03))   # chrome bumper
    P.append(rbox(0, 0.30, -0.70, 1.2, 0.10, 0.06, PLASTIC, rgb('1d1e21'), r=0.03, rz=0.03))
    _wheel_pair(P, (-0.72, 0.72), (0.0, 2.2), 0.29, 0.17)
    info = dict(pivot=(0.0, 0.9), width=1.62, center_z=0.9, fill=0.50, cam=dict(dist=6.6, h=2.3, ty=0.80))
    return P, G, info


BUILDERS = {'bike': build_bicycle, 'moto': build_motorcycle, 'scooter': build_scooter, 'tractor': build_tractor,
            'trailer': build_trailer, 'hatch': build_hatch, 'suv': build_suv, 'fiat': build_fiat}


# ============================================================ aircraft (seen from behind, flying away along +Z)
WHITE_ = rgb('f2f4f7'); NAVY = rgb('1c3d7a'); REDF = rgb('c62828'); GREYM = rgb('7b828a')


def build_airliner():
    P, G = [], []
    L = 34.0
    # fuselage: lofted tube (nose at +z)
    secs = [(-L / 2, 0, 3.2, 0.5, 0.6, 0.25), (-L / 2 + 2.5, 0, 3.4, 2.2, 2.4, 1.0), (-L / 2 + 9, 0, 3.6, 3.7, 3.9, 1.7),
            (L / 2 - 8, 0, 3.6, 3.8, 3.9, 1.7), (L / 2 - 2, 0, 3.5, 2.6, 2.7, 1.2), (L / 2, 0, 3.4, 0.6, 0.7, 0.3)]
    P.append(lofted(secs, PAINT, WHITE_, nc=6))
    P.append(lofted([(-L / 2 + 2.5, 0, 2.2, 2.2, 0.5, 0.1), (L / 2 - 8, 0, 2.0, 3.6, 0.5, 0.1)], PAINT, NAVY, nc=4))   # belly stripe
    # wings (swept back, root at fuselage)
    for s in (-1, 1):
        P.append(rbox(s * 8.0, 2.6, -1.6, 14.0, 0.22, 4.2, PAINT, WHITE_, r=0.08, rz=0.05))
        P.append(rbox(s * 14.6, 3.1, -4.4, 1.0, 1.6, 1.2, PAINT, NAVY, r=0.1, rz=0.05))          # winglet
        # engine nacelle
        P.append(cyl((s * 6.4, 1.7, -3.4), (s * 6.4, 1.7, 1.2), 1.0, METAL, GREYM, n=18))
        P.append(disc((s * 6.4, 1.7, -3.45), (0, 0, -1), 0.72, MATTE, rgb('1a1a1d'), n=18))
    # tail: fin + stabilisers
    P.append(rbox(0, 6.6, -L / 2 + 2.4, 0.35, 5.2, 4.4, PAINT, NAVY, r=0.1, rz=0.06))
    P.append(rbox(0, 9.0, -L / 2 + 2.8, 0.36, 1.4, 2.6, PAINT, REDF, r=0.1, rz=0.05))
    for s in (-1, 1):
        P.append(rbox(s * 3.6, 3.8, -L / 2 + 2.2, 6.6, 0.18, 2.6, PAINT, WHITE_, r=0.06, rz=0.04))
    # APU exhaust and cockpit hint
    P.append(disc((0, 3.3, -L / 2 - 0.05), (0, 0, -1), 0.3, MATTE, rgb('222226'), n=12))
    # landing gear (down)
    for x in (-1.6, 1.6):
        P.append(cyl((x, 2.2, 0.5), (x, 0.7, 0.5), 0.12, METAL, MGRAY, n=8))
        _tire(P, x, 0.55, 0.5, 0.55, 0.40)
    P.append(cyl((0, 2.2, 11.0), (0, 0.7, 11.0), 0.1, METAL, MGRAY, n=8))
    _tire(P, 0, 0.45, 11.0, 0.45, 0.30)
    info = dict(pivot=(0.0, 0.0), width=29.6, center_z=0.0, fill=0.62, cam=dict(dist=52.0, h=30.0, ty=1.5))
    return P, G, info


def build_heli():
    """Light helicopter (rotors are drawn live in the game). Tail boom points at the camera."""
    P, G = [], []
    P.append(ellipsoid((0, 1.5, 0.4), 1.0, 1.0, 1.9, PAINT, WHITE_))                              # cabin
    P.append(ellipsoid((0, 1.75, 1.9), 0.85, 0.85, 1.1, GLASS, rgb('1c2733')))                      # nose glass (fixed dark)
    P.append(lofted([(-6.2, 0, 1.95, 0.30, 0.40, 0.1), (-3.6, 0, 1.95, 0.50, 0.62, 0.2), (-1.0, 0, 1.8, 0.90, 1.05, 0.35), (0.2, 0, 1.65, 1.2, 1.3, 0.45)],
                    PAINT, REDF, nc=5))                                                             # tail boom (tint-like red)
    P.append(rbox(0, 2.55, -6.1, 0.18, 1.5, 0.9, PAINT, REDF, r=0.05, rz=0.05))                    # tail fin
    P.append(rbox(0, 1.95, -6.1, 1.5, 0.12, 0.6, PAINT, WHITE_, r=0.04, rz=0.03))                 # stabiliser
    P.append(cyl((0.25, 2.55, -5.65), (0.25, 2.55, -5.65), 0.02, METAL, MGRAY, n=6))
    P.append(disc((0.28, 2.55, -6.1), (1, 0, 0), 0.55, MATTE, rgb('232327'), n=14))                 # tail rotor disc (dark)
    P.append(cyl((0, 2.75, 0.2), (0, 3.25, 0.2), 0.18, METAL, GREYM, n=10))                         # mast
    P.append(ellipsoid((0, 3.05, -0.5), 0.55, 0.45, 0.95, PAINT, WHITE_))                           # engine cover
    for s in (-1, 1):                                                                              # skids
        P.append(cyl((s * 0.95, 0.35, -1.6), (s * 0.95, 0.35, 2.4), 0.07, METAL, GREYM, n=8))
        P.append(cyl((s * 0.85, 0.40, -0.6), (s * 0.55, 1.0, -0.4), 0.06, METAL, GREYM, n=6))
        P.append(cyl((s * 0.85, 0.40, 1.5), (s * 0.55, 1.0, 1.3), 0.06, METAL, GREYM, n=6))
    P.append(rbox(0, 1.1, -0.2, 1.7, 0.5, 2.2, PAINT, NAVY, r=0.1, rz=0.1))                         # belly stripe
    info = dict(pivot=(0.0, 0.0), width=2.4, center_z=0.0, fill=0.46, cam=dict(dist=30.0, h=4.6, ty=1.7))
    return P, G, info


BUILDERS.update({'airliner': build_airliner, 'heli': build_heli})
