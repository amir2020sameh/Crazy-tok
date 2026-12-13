"""Render the launcher icon (Egyptian tuk-tuk at sunset, pyramids behind) and write Android mipmaps."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kit3d import *
import models
from preview import make_cam

ROOT = os.path.dirname(HERE)
S = 1024


def hexc(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def render_tuk():
    P, G, info = models.build_tuktuk()
    yaw = -28
    P2 = [rot_y(p, yaw, info['pivot']) for p in P]; G2 = [rot_y(p, yaw, info['pivot']) for p in G]
    cam = make_cam(info, 1024, 1024, fill=0.50)
    outs = render(P2, cam, G2, ss=2)
    tint = hexc('ffc107'); skin = hexc('c68642'); shirt = hexc('546e7a'); hat = hexc('ffffff')
    H, W = outs['base'].shape[:2]
    rgb = np.zeros((H, W, 3)); a = np.zeros((H, W, 1))

    def over(c, al):
        nonlocal rgb, a
        rgb = c * al + rgb * (1 - al); a = al + a * (1 - al)
    b = outs['base']; over(b[..., :3], b[..., 3:4])
    bd = outs['body']; over(bd[..., :3] * tint, bd[..., 3:4])
    d = outs['drv']; over(d[..., 0:1] * skin + d[..., 1:2] * shirt + d[..., 2:3] * hat, d[..., 3:4])
    t = outs['top']; over(t[..., :3], t[..., 3:4])
    rgba = np.concatenate([np.where(a > 1e-4, rgb / np.maximum(a, 1e-4), 0), a], axis=2)
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), 'RGBA')
    return img.crop(img.getbbox())


def background():
    y = np.linspace(0, 1, S)[:, None, None]
    top = hexc('1a237e'); mid = hexc('ff7043'); hor = hexc('ffcc80'); sand1 = hexc('e8b56a'); sand2 = hexc('b9803f')
    img = np.zeros((S, S, 3))
    horizon = 0.60
    t1 = np.clip(y / horizon, 0, 1)
    sky = np.where(t1 < 0.55, top + (mid - top) * (t1 / 0.55), mid + (hor - mid) * ((t1 - 0.55) / 0.45))
    t2 = np.clip((y - horizon) / (1 - horizon), 0, 1)
    ground = sand1 + (sand2 - sand1) * t2
    img = np.where(y < horizon, sky, ground) * np.ones((1, S, 1))
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), 'RGB').convert('RGBA')
    d = ImageDraw.Draw(im, 'RGBA')
    # sun with glow
    glow = Image.new('RGBA', (S, S), (0, 0, 0, 0)); gd = ImageDraw.Draw(glow)
    cx, cy, r = int(S * 0.70), int(S * 0.40), int(S * 0.13)
    gd.ellipse([cx - r * 2, cy - r * 2, cx + r * 2, cy + r * 2], fill=(255, 213, 79, 120))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.04)); im = Image.alpha_composite(im, glow)
    d = ImageDraw.Draw(im, 'RGBA')
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 224, 130, 255))
    # pyramids
    h0 = int(S * horizon)
    def pyr(cx_, base_w, height, col):
        d.polygon([(cx_ - base_w // 2, h0), (cx_, h0 - height), (cx_ + base_w // 2, h0)], fill=col)
    pyr(int(S * 0.22), int(S * 0.34), int(S * 0.20), (146, 78, 52, 255))
    pyr(int(S * 0.40), int(S * 0.26), int(S * 0.15), (170, 96, 60, 255))
    pyr(int(S * 0.12), int(S * 0.22), int(S * 0.11), (120, 62, 44, 255))
    # palm silhouettes
    for px, hh in ((int(S * 0.86), int(S * 0.26)), (int(S * 0.94), int(S * 0.18))):
        d.line([(px, h0 + 6), (px - 6, h0 - hh)], fill=(60, 36, 28, 255), width=int(S * 0.012))
        for ang in (-150, -115, -80, -40, -10):
            ex = px - 6 + int(np.cos(np.radians(ang)) * S * 0.07); ey = h0 - hh + int(np.sin(np.radians(ang)) * S * 0.04) + int(S * 0.02)
            d.line([(px - 6, h0 - hh), (ex, ey)], fill=(40, 90, 40, 255), width=int(S * 0.012))
    # road
    d.polygon([(int(S * 0.0), int(S * 0.86)), (int(S * 1.0), int(S * 0.80)), (S, S), (0, S)], fill=(60, 60, 64, 255))
    return im


def main():
    tuk = render_tuk()
    bg = background()
    scale = (S * 0.84) / tuk.width
    tuk = tuk.resize((int(tuk.width * scale), int(tuk.height * scale)), Image.LANCZOS)
    x = (S - tuk.width) // 2; y = int(S * 0.90) - tuk.height
    sh = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sd = ImageDraw.Draw(sh)
    sd.ellipse([x + tuk.width * 0.05, y + tuk.height * 0.80, x + tuk.width * 0.95, y + tuk.height * 1.04], fill=(0, 0, 0, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(S * 0.012))
    bg = Image.alpha_composite(bg, sh)
    bg.alpha_composite(tuk, (x, y))
    # rounded square mask
    mask = Image.new('L', (S, S), 0); ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * 0.22), fill=255)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0)); out.paste(bg, (0, 0), mask)
    os.makedirs(os.path.join(ROOT, 'assets', 'icon'), exist_ok=True)
    out.save(os.path.join(ROOT, 'assets', 'icon', 'icon.png'))
    for name, px in (('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)):
        d = os.path.join(ROOT, 'android_res', f'mipmap-{name}'); os.makedirs(d, exist_ok=True)
        out.resize((px, px), Image.LANCZOS).save(os.path.join(d, 'ic_launcher.png'))
    print('icon done')


if __name__ == '__main__':
    main()
