import sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, '/home/claude/tuktuk_game/tools')
from kit3d import *
import models

def composite(outs, tint=(1.0, 0.76, 0.03), skin=(0.78, 0.55, 0.38), shirt=(0.33, 0.42, 0.47), hat=(0.95, 0.95, 0.95), bg=(0.55, 0.62, 0.70)):
    H, W = outs['base'].shape[:2]
    img = np.zeros((H, W, 3)); img[:] = bg
    def over(rgb, a):
        nonlocal img
        img = img * (1 - a) + rgb * a
    b = outs['base']; over(b[..., :3], b[..., 3:4])
    bd = outs['body']; over(bd[..., :3] * np.array(tint), bd[..., 3:4])
    d = outs['drv']
    col = d[..., 0:1] * np.array(skin) + d[..., 1:2] * np.array(shirt) + d[..., 2:3] * np.array(hat)
    over(col, d[..., 3:4])
    t = outs['top']; over(t[..., :3], t[..., 3:4])
    return np.clip(img, 0, 1)

def make_cam(info, W, H, fill=0.50):
    c = info['cam']
    dist, h, ty = c['dist'], c['h'], c['ty']
    cz = info['center_z']
    pos = (0, h, cz - dist)
    fpx = fill * W * dist / info['width']
    return Camera(pos, (0, ty, cz), fpx, W, H)

if __name__ == '__main__':
    yaw = float(sys.argv[1]) if len(sys.argv) > 1 else 0
    W = H = 576
    P, G, info = models.build_tuktuk()
    t0 = time.time()
    P2 = [rot_y(p, yaw, info['pivot']) for p in P]; G2 = [rot_y(p, yaw, info['pivot']) for p in G]
    cam = make_cam(info, W, H)
    outs = render(P2, cam, G2, ss=2)
    print('tris', sum(len(p.T) for p in P), 'time', round(time.time() - t0, 1))
    im = composite(outs)
    Image.fromarray((im * 255).astype(np.uint8)).save(f'/home/claude/work/tuk_{int(yaw)}.png')
