import sys, time
import numpy as np
from PIL import Image
sys.path.insert(0,'/home/claude/tuktuk_game/tools')
from kit3d import *
import models
from preview import composite, make_cam
tints = {'sedan': (0.75,0.12,0.12), 'taxi': (0.95,0.95,0.95), 'microbus': (0.92,0.92,0.92), 'bus': (0.12,0.35,0.75), 'pickup': (0.25,0.55,0.3)}
W=H=384
ims=[]
for name in ['sedan','taxi','microbus','bus','pickup']:
    P,G,info = models.BUILDERS[name]()
    t0=time.time()
    cam = make_cam(info, W, H, fill=0.62)
    outs = render(P, cam, G, ss=2)
    print(name, sum(len(p.T) for p in P), round(time.time()-t0,1))
    ims.append((composite(outs, tint=tints[name])*255).astype(np.uint8))
sheet = np.concatenate(ims[:3],axis=1); row2=np.concatenate(ims[3:]+[np.zeros_like(ims[0])],axis=1)
Image.fromarray(np.concatenate([sheet,row2],axis=0)).save('/home/claude/work/sheet.png')
