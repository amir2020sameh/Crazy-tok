#!/usr/bin/env python3
"""
Exports the ORIGINAL Crazy Tuk-Tuk vehicle meshes (tools/legacy_models/*.py, the same
parametric 3D models that the Flutter game rasterised into 2D sprites) to real glTF (.glb)
files for Godot 4, plus scripts/data/model_meta.gd (wheel positions, sizes).

  python3 tools/export_models.py            # all vehicles
  python3 tools/export_models.py ape tuk    # only some

Conventions (Godot): +Y up, forward = -Z, right = +X, metres, origin = centre of the
vehicle footprint at ground level.  The source models are left-handed (Z forward), so the
export mirrors Z and flips triangle winding.

Material names in the GLB (used by scripts/vehicle/vehicle_visual.gd):
  body  -> tintable paint (player's chosen colour)      skin / shirt / hat -> driver colours
  glass -> translucent                                   light_<hex> -> emissive lamps
  rubber, chrome, metal, plastic, fabric, paint, matte -> fixed materials
Wheels are exported as separate nodes "Wheel_<n>" (mesh centred on the axle) so that the
game can spin / steer them.
"""
import json, os, struct, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'legacy_models'))
import kit3d as K
import models, models2, models3
models.BUILDERS.update(models2.BUILDERS)
models.BUILDERS.update(models3.BUILDERS)

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, 'assets', 'models')
META = os.path.join(ROOT, 'scripts', 'data', 'model_meta.gd')

CAT = {K.BODY: 'body', K.SKIN: 'skin', K.SHIRT: 'shirt', K.HAT: 'hat', K.GLASS: 'glass', K.PLASTIC: 'plastic',
       K.RUBBER: 'rubber', K.CHROME: 'chrome', K.LIGHT: 'light', K.FABRIC: 'fabric', K.METAL: 'metal',
       K.PAINT: 'paint', K.MATTE: 'matte'}
# metallic, roughness
PBR = {'body': (0.25, 0.36), 'skin': (0, 0.8), 'shirt': (0, 0.9), 'hat': (0, 0.9), 'glass': (0, 0.06),
       'plastic': (0, 0.5), 'rubber': (0, 0.92), 'chrome': (1.0, 0.14), 'light': (0, 0.3), 'fabric': (0, 0.95),
       'metal': (0.45, 0.30), 'paint': (0.1, 0.42), 'matte': (0, 1.0)}
TINT_DEFAULT = {'body': (1.0, 0.76, 0.03), 'skin': (0.78, 0.53, 0.26), 'shirt': (0.33, 0.43, 0.48), 'hat': (1, 1, 1)}


def s2l(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def l2s(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(np.maximum(c, 0), 1 / 2.4) - 0.055)


def find_wheels(parts):
    """Tyres = RUBBER parts that are discs around an X axis. Returns list of dict(c, r, w)."""
    out = []
    for i, p in enumerate(parts):
        if p.mat != K.RUBBER:
            continue
        mn, mx = p.V.min(0), p.V.max(0)
        e = mx - mn
        if e[1] < 0.3 or abs(e[1] - e[2]) > 0.06 * max(e[1], e[2]) or e[0] > 0.8 * e[1]:
            continue
        out.append(dict(i=i, c=(mn + mx) / 2, r=float(e[1] / 2), w=float(e[0])))
    return out


def part_group(wheels, p):
    mn, mx = p.V.min(0), p.V.max(0)
    for k, w in enumerate(wheels):
        c, r, wd = w['c'], w['r'], w['w']
        if mn[0] < c[0] - wd / 2 - 0.04 or mx[0] > c[0] + wd / 2 + 0.04:
            continue
        d = np.hypot(p.V[:, 1] - c[1], p.V[:, 2] - c[2])
        if d.max() <= r * 1.012:
            return k
    return -1


def light_name(col, emissive):
    h = ''.join('%02x' % int(round(float(x) * 255)) for x in col)
    return 'light_' + h


class Prim:
    def __init__(self, name):
        self.name = name
        self.V, self.N, self.C, self.T = [], [], [], []
        self.off = 0
        self.alpha = 1.0
        self.emis = None
        self.base = None

    def add(self, V, N, T, col):
        self.V.append(V); self.N.append(N)
        self.C.append(np.tile(col, (len(V), 1)))
        self.T.append(T + self.off); self.off += len(V)

    def arrays(self):
        return (np.vstack(self.V).astype('<f4'), np.vstack(self.N).astype('<f4'),
                np.clip(np.vstack(self.C) * 255 + 0.5, 0, 255).astype('u1'), np.vstack(self.T))


def convert(part, pz, shift=(0, 0)):
    V = part.V.copy(); N = part.N.copy()
    V[:, 2] = pz - V[:, 2]
    N[:, 2] = -N[:, 2]
    return V, N, part.T[:, ::-1].copy()


def build_groups(items, pz, center=None):
    """items: list of (Part, is_glass). returns dict name -> Prim"""
    prims = {}
    for p, is_glass in items:
        cat = CAT[p.mat]
        name = light_name(p.col, p.emissive) if cat == 'light' else cat
        pr = prims.get(name)
        if pr is None:
            pr = prims[name] = Prim(name)
            if cat == 'light':
                pr.base = s2l(p.col)
                pr.emis = s2l(p.col) * max(p.emissive, 0.35)
            elif cat == 'glass':
                pr.base = s2l(p.col); pr.alpha = 0.42
            elif cat in TINT_DEFAULT:
                pr.base = np.array(TINT_DEFAULT[cat])
            else:
                pr.base = np.array([1.0, 1.0, 1.0])
        V, N, T = convert(p, pz)
        if center is not None:
            V = V - center
        if cat in ('body', 'skin', 'shirt', 'hat', 'light', 'glass'):
            col = np.array([1.0, 1.0, 1.0])  # colour comes from the material
            if cat == 'light' or cat == 'glass':
                col = np.array([1.0, 1.0, 1.0])
        else:
            col = s2l(p.col)
        col4 = np.append(col, 1.0)
        pr.add(V, N, T, col4)
    return prims


class GLB:
    def __init__(self):
        self.bin = bytearray()
        self.views, self.accs, self.mats, self.meshes, self.nodes = [], [], [], [], []
        self.matidx = {}

    def _view(self, data, target):
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += data.tobytes()
        self.views.append(dict(buffer=0, byteOffset=off, byteLength=len(data.tobytes()), target=target))
        return len(self.views) - 1

    def _acc(self, data, ctype, atype, target, minmax=False, normalized=False):
        v = self._view(data, target)
        a = dict(bufferView=v, componentType=ctype, count=int(len(data)), type=atype)
        if normalized:
            a['normalized'] = True
        if minmax:
            a['min'] = [float(x) for x in data.min(0)]
            a['max'] = [float(x) for x in data.max(0)]
        self.accs.append(a)
        return len(self.accs) - 1

    def material(self, pr):
        key = pr.name
        if key in self.matidx:
            return self.matidx[key]
        cat = 'light' if key.startswith('light') else key
        met, rough = PBR[cat]
        m = dict(name=key, pbrMetallicRoughness=dict(
            baseColorFactor=[float(pr.base[0]), float(pr.base[1]), float(pr.base[2]), float(pr.alpha)],
            metallicFactor=met, roughnessFactor=rough))
        if pr.emis is not None:
            m['emissiveFactor'] = [float(min(1, x)) for x in pr.emis]
        if key == 'glass':
            m['alphaMode'] = 'BLEND'; m['doubleSided'] = True
        self.mats.append(m)
        self.matidx[key] = len(self.mats) - 1
        return self.matidx[key]

    def mesh(self, name, prims):
        plist = []
        for pr in prims.values():
            V, N, C, T = pr.arrays()
            idx = T.reshape(-1)
            idx = idx.astype('<u2') if len(V) < 65535 else idx.astype('<u4')
            plist.append(dict(attributes=dict(
                POSITION=self._acc(V, 5126, 'VEC3', 34962, minmax=True),
                NORMAL=self._acc(N, 5126, 'VEC3', 34962),
                COLOR_0=self._acc(C, 5121, 'VEC4', 34962, normalized=True)),
                indices=self._acc(idx, 5123 if idx.dtype == np.dtype('<u2') else 5125, 'SCALAR', 34963),
                material=self.material(pr)))
        self.meshes.append(dict(name=name, primitives=plist))
        return len(self.meshes) - 1

    def save(self, path, root_children):
        nodes = self.nodes
        root = dict(name='Model', children=root_children)
        nodes.insert(0, root)
        js = dict(asset=dict(version='2.0', generator='tuktuk3d export_models.py'), scene=0,
                  scenes=[dict(nodes=[0])], nodes=nodes, meshes=self.meshes, materials=self.mats,
                  accessors=self.accs, bufferViews=self.views, buffers=[dict(byteLength=len(self.bin))])
        j = json.dumps(js, separators=(',', ':')).encode()
        j += b' ' * ((4 - len(j) % 4) % 4)
        b = bytes(self.bin) + b'\0' * ((4 - len(self.bin) % 4) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(b)))
            f.write(struct.pack('<II', len(j), 0x4E4F534A)); f.write(j)
            f.write(struct.pack('<II', len(b), 0x004E4942)); f.write(b)


def export(name):
    P, G, info = models.BUILDERS[name]()
    pz = float(info['pivot'][1])
    wheels = find_wheels(P)
    groups = {}
    body_items = []
    for i, p in enumerate(P):
        k = part_group(wheels, p) if wheels else -1
        if k >= 0:
            groups.setdefault(k, []).append((p, False))
        else:
            body_items.append((p, False))
    body_items += [(g, True) for g in G]
    glb = GLB()
    # wheel nodes first (their mesh index must exist before nodes are appended)
    meta_wheels = []
    children = []
    glb.nodes = []
    body_mesh = glb.mesh('BodyMesh', build_groups(body_items, pz))
    glb.nodes.append(dict(name='Body', mesh=body_mesh))
    children.append(1)
    # sort wheels: front first (smallest z in Godot space), then left to right
    order = sorted(range(len(wheels)), key=lambda k: (pz - wheels[k]['c'][2], wheels[k]['c'][0]))
    for n, k in enumerate(order):
        w = wheels[k]
        c = np.array([w['c'][0], w['c'][1], pz - w['c'][2]])
        items = groups.get(k, [])
        # centre the wheel mesh on its axle (convert() already mirrors z, so shift after)
        prims = build_groups(items, pz, center=c)
        mi = glb.mesh('WheelMesh%d' % n, prims)
        glb.nodes.append(dict(name='Wheel_%d' % n, mesh=mi, translation=[float(c[0]), float(c[1]), float(c[2])]))
        children.append(len(glb.nodes))  # +1 because the root node is inserted at index 0 later
        meta_wheels.append((c, w['r'], w['w'], len(items)))
    for node in glb.nodes:
        pass
    path = os.path.join(OUT, name + '.glb')
    glb.save(path, children)
    allv = np.vstack([p.V for p in P + G])
    bmin = [float(allv[:, 0].min()), float(allv[:, 1].min()), float(pz - allv[:, 2].max())]
    bmax = [float(allv[:, 0].max()), float(allv[:, 1].max()), float(pz - allv[:, 2].min())]
    tris = sum(len(p.T) for p in P + G)
    print('%-9s tris=%6d wheels=%d  size=%.0f KB  %s' % (name, tris, len(wheels), os.path.getsize(path) / 1024,
          ' '.join('[%d parts]' % m[3] for m in meta_wheels)))
    return dict(name=name, wheels=meta_wheels, bmin=bmin, bmax=bmax, tris=tris, width=float(info['width']))


def fmt3(v):
    return 'Vector3(%.3f, %.3f, %.3f)' % tuple(v)


def write_meta(all_meta):
    lines = ['# GENERATED by tools/export_models.py - do not edit by hand.',
             '# Wheel layout of every exported vehicle model (Godot space: forward = -Z).',
             'class_name ModelMeta', '',
             'const DATA := {']
    for m in all_meta:
        lines.append('\t"%s": {' % m['name'])
        lines.append('\t\t"bmin": %s, "bmax": %s, "tris": %d,' % (fmt3(m['bmin']), fmt3(m['bmax']), m['tris']))
        lines.append('\t\t"wheels": [')
        for c, r, w, n in m['wheels']:
            lines.append('\t\t\t{"pos": %s, "r": %.3f, "w": %.3f},' % (fmt3(c), r, w))
        lines.append('\t\t],')
        lines.append('\t},')
    lines.append('}')
    open(META, 'w').write('\n'.join(lines) + '\n')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(models.BUILDERS.keys())
    metas = [export(n) for n in names]
    if not sys.argv[1:]:
        write_meta(metas)
