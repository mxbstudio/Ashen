"""Rüstung des Helden fürs Spiel (30.12.): legt über die feinen Formen aus ar.py leichte Netze und backt deren Oberfläche.
Je Schale ein Bogen assets/look/ruestung/<schale>_{farbe,normal,orm}.png (orm = Verdeckung, Rauheit, Metall) für alle vier
Zonen und je Zone quelle/ruestung/<zone>_<schale>.bin/.json (Bau wie waechter_teile, dieselben Knochen) für waechter_bauen.gd.
Aufruf (Python 3.13): pip install bpy scipy pillow; python3 tools/figur/ruestung/backen.py [leather mail lamellar plate]
Bilder der Werkbank: layers.py (Teile am Helden), bench.py (Werkstücke), props.py (Ringe, Lamelle, Hammer)."""
import os, sys, time
T0 = time.time()
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ar import *
from scipy.spatial import cKDTree
from PIL import Image
OUT = ROOT + '/assets/look/ruestung/'; SRC = ROOT + '/tools/figur/quelle/ruestung/'
os.makedirs(OUT, exist_ok=True); os.makedirs(SRC, exist_ok=True)
SIZE = 1024; BONE = {k: q for q, k in enumerate(i['knochen'])}
TREE = cKDTree(V)
st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def only(P, ok, k=24):
    """Gewichte der nächsten Punkte des Helden, nur Knochen, die ok erlaubt. P in Godot-Achsen."""
    use = np.array([ok(b) for b in i['knochen']]); w0 = BW * use[BI]; good = w0.sum(1) > .5
    t = cKDTree(V[good]); d, q = t.query(P, k); g = 1 / (d + .02) ** 2; W = np.zeros((len(P), len(use)))
    bi, bw = BI[good][q], w0[good][q] * g[..., None]
    np.add.at(W, (np.arange(len(P))[:, None, None].repeat(k, 1).repeat(4, 2), bi), bw); return W


def fixed(n, **b):
    W = np.zeros((n, len(BONE)))
    for k, w in b.items(): W[:, BONE[k]] = w
    return W


def regions(zone, shell_):
    """[Fläche, Raster, Platz im Bogen (x, y, b, h), Gewichte(P, u, v), v von/bis]"""
    if zone == 'chest':
        return [[chest(), (44, 12), (0, 0, 1024, 396), lambda P, u, v: only(P, lambda b: b.startswith(('spine', 'pelvis'))), 0, 1.0]]
    if zone == 'shoulders':
        def w(s):
            c = 'l' if s > 0 else 'r'
            return lambda P, u, v: fixed(len(P), **{'clavicle_' + c: 1 - (.35 + .65 * st(0, .55, v)), 'upperarm_' + c: .35 + .65 * st(0, .55, v)})
        return [[SH(s), (16, 11), (0 if s < 0 else 336, 540, 328, 232), w(s), 0.03, 1.0] for s in (-1, 1)]
    if zone == 'bracer':
        return [[ARM(), (16, 8), (672, 540, 344, 232), lambda P, u, v: fixed(len(P), lowerarm_r=1), 0, 1.0]]
    out = []
    for k, s in enumerate((-1, 1)):
        c = 'l' if s > 0 else 'r'
        out.append([CALF(s), (14, 8), (k * 256, 780, 248, 240), lambda P, u, v, c=c: fixed(len(P), **{'calf_' + c: 1}), 0, 1.0])
        out.append([FOOT(s), (14, 12), (512 + k * 256, 780, 248, 240),
                    lambda P, u, v, c=c: fixed(len(P), **{'ball_' + c: 1 - st(.22, .42, v), 'foot_' + c: st(.22, .42, v)}), 0, 1.0])
    return out


def surface(bvh, R, u, v):
    """Höhe der feinen Form über der Grundfläche: höchste von neun Proben, damit nichts aus der Hülle ragt."""
    H = []
    for du in (-.3, 0, .3):
        for dv in (-.3, 0, .3):
            P, X, Y, Z = R.frame(u + du * .012 / R.Lu, np.clip(v + dv * .02 / R.Lv, 0.001, .999)); h = np.zeros(len(P))
            for q, (p, z) in enumerate(zip(P, Z)):
                r = bvh.ray_cast(Vector(p + z * .09), Vector(-z), .13); h[q] = .09 - r[3] if r[0] else np.nan
            H.append(h)
    H = np.array(H); out = np.nanmax(np.where(np.isnan(H), -1, H), 0); return np.where(out < -.5, .004, out)


def low(zone, m, bvh):
    """Leichtes Netz: Raster je Fläche, oben und unten nach innen umgeschlagen; dazu die hängenden Streifen am Bund."""
    vs, uvs, ws, fs, ts, off = [], [], [], [], [], 0
    def add(P, U, W, f, T):
        nonlocal off
        vs.append(P); uvs.append(U); ws.append(W); fs.append(f + off); ts.append(T); off += len(P)
    for R, (nu, nv), (x, y, w, h), weigh, v0, v1 in regions(zone, m):
        us = np.linspace(0, 1, nu + 1); vv = np.linspace(v0, v1, nv); U, W_ = np.meshgrid(us, vv, indexing='ij'); u, v = U.ravel(), W_.ravel()
        if R.closed: u = np.where(u >= 1, 0, u)
        P, X, Y, Z = R.frame(u, v); hh = surface(bvh, R, u, v).reshape(nu + 1, nv)
        hh = np.minimum(hh, nd.median_filter(hh, 3) + .006)
        E = (P + Z * hh.ravel()[:, None]).reshape(nu + 1, nv, 3); I = (P + Z * -.012).reshape(nu + 1, nv, 3)   # Rand nach innen: keine offene Kante
        if zone == 'shoulders' or zone == 'boots': I = (P + Z * -.004).reshape(nu + 1, nv, 3)
        G = np.concatenate([I[:, :1], E, I[:, -1:]], 1); UU = np.concatenate([U[:, :1], U, U[:, -1:]], 1); VV = np.concatenate([W_[:, :1], W_, W_[:, -1:]], 1)
        T = X.reshape(nu + 1, nv, 3); T = np.concatenate([T[:, :1], T, T[:, -1:]], 1)
        uv = np.stack([(x + UU * w) / SIZE, (y + (VV - v0) / (v1 - v0) * h) / SIZE], -1).reshape(-1, 2)
        G = G.reshape(-1, 3); vg = np.stack([G[:, 0], G[:, 2], -G[:, 1]], -1)
        add(G, uv, weigh(vg, UU.ravel(), VV.ravel()), gridf(nu + 1, nv + 2), T.reshape(-1, 3))
    if zone == 'chest':                      # Streifen: genau die Mittelflächen aus tassets()
        for j, Q in enumerate(STRIPS):
            a, b = Q.shape[:2]; ia, ib = [0, a // 2, a - 1], [0, 4, 8, 11, b - 1]; G = Q[np.ix_(ia, ib)]
            U, W_ = np.meshgrid(np.array(ia) / (a - 1), np.array(ib) / (b - 1), indexing='ij'); w = SIZE / len(STRIPS)
            uv = np.stack([(j * w + 3 + U * (w - 6)) / SIZE, (404 + W_ * 126) / SIZE], -1).reshape(-1, 2); G = G.reshape(-1, 3)
            vg = np.stack([G[:, 0], G[:, 2], -G[:, 1]], -1); f = gridf(3, 5)
            T = np.repeat(unit(Q[-1, 0] - Q[0, 0])[None], len(G), 0)
            W = only(vg, lambda b: b.startswith(('kutte', 'pelvis')))
            add(G, uv, W, f, T)
    return map(np.concatenate, (vs, uvs, ws, fs, ts))


STRIPS = []
def strips_of(objs):
    """tassets() legt zuletzt die äußere Lage: k Netze 'ts' aus 7 × 14 Punkten."""
    STRIPS.clear(); ob = [o for o in objs if o.name.startswith('ts')]; front = [o for o in ob if o.data.materials[0].name.split('.')[0] != 'strap']
    for o in front:
        c = np.zeros(7 * 14 * 3); o.data.vertices.foreach_get('co', c); STRIPS.append(c.reshape(7, 14, 3))


def passes(mats):
    """Je Durchgang geben alle Stoffe den gesuchten Wert als Licht ab."""
    for m in mats:
        t = m.node_tree; p = t.nodes['Principled BSDF']; e = t.nodes.new('ShaderNodeEmission'); o = next(n for n in t.nodes if n.type == 'OUTPUT_MATERIAL')
        def use(sock, t=t, p=p, e=e, o=o):
            for l in list(e.inputs[0].links): t.links.remove(l)
            s = p.inputs[sock]
            if s.links: t.links.new(s.links[0].from_socket, e.inputs[0])
            else: d = s.default_value; e.inputs[0].default_value = tuple(d) if hasattr(d, '__len__') else (d, d, d, 1)
            t.links.new(e.outputs[0], o.inputs[0])
        yield use


def bake(shell_):
    global rng
    imgs = {}
    for k in ('farbe', 'normal', 'rauh', 'metall', 'ao'):
        im = np.zeros((SIZE, SIZE, 4), np.float32); im[...] = {'farbe': (.05, .045, .04, 1), 'normal': (.5, .5, 1, 1), 'rauh': (.7, .7, .7, 1), 'metall': (0, 0, 0, 1), 'ao': (1, 1, 1, 1)}[k]; imgs[k] = im
    for zone in ('chest', 'shoulders', 'bracer', 'boots'):
        M.clear(); s = scene(64, 64, 8); s.cycles.use_denoising = False
        piece(zone, shell_); high = [o for o in bpy.context.scene.objects if o.type == 'MESH']; strips_of(high)
        for o in high:                                             # ar.py dreht diese Flächen nach innen (fürs Bild egal, fürs Relief nicht)
            if o.name.split('.')[0] in ('shell', 'rim', 'lam', 'ts', 'lin'): o.data.flip_normals()
        av, af, o0 = [], [], 0
        for o in high:
            if o.name.startswith('ts'): continue
            me = o.data; c = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('co', c); me.calc_loop_triangles(); t = np.zeros(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get('vertices', t)
            av.append(c.reshape(-1, 3)); af.append(t.reshape(-1, 3) + o0); o0 += len(c) // 3
        bvh = BVHTree.FromPolygons(np.concatenate(av).tolist(), np.concatenate(af).tolist())
        P, uv, W, f, T = low(zone, shell_, bvh)
        me = bpy.data.meshes.new('low'); me.from_pydata(P.tolist(), [], f.tolist()); l = me.uv_layers.new()
        idx = f.ravel(); buv = np.stack([uv[idx, 0], 1 - uv[idx, 1]], -1); l.data.foreach_set('uv', buv.ravel()); me.shade_smooth(); me.update()
        N = np.zeros(len(P) * 3); me.vertices.foreach_get('normal', N); N = N.reshape(-1, 3)
        # gleiche Orte (Naht) gleiche Normale
        key = np.unique(np.round(P, 5), axis=0, return_inverse=True)[1].ravel(); S = np.zeros((key.max() + 1, 3)); np.add.at(S, key, N); N = unit(S[key]); me.normals_split_custom_set_from_vertices(N.tolist())
        lo = bpy.data.objects.new('low', me); bpy.context.collection.objects.link(lo); bm_ = bpy.data.materials.new('low'); bm_.use_nodes = True; me.materials.append(bm_)
        tn = bm_.node_tree.nodes.new('ShaderNodeTexImage'); bm_.node_tree.nodes.active = tn
        with bpy.context.temp_override(active_object=high[0], object=high[0], selected_editable_objects=high, selected_objects=high): bpy.ops.object.join()
        high = [high[0]]; high[0].select_set(True); print('Form', zone, time.time() - T0, flush=True)
        lo.select_set(True); bpy.context.view_layer.objects.active = lo
        def run(k, typ, spp, **kw):
            im = bpy.data.images.new(k, SIZE, SIZE, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(np.zeros(SIZE * SIZE * 4, np.float32)); tn.image = im
            s.cycles.samples = spp; bpy.ops.object.bake(type=typ, use_selected_to_active=True, cage_extrusion=.016, max_ray_distance=.05, margin=6, use_clear=True, **kw)
            a = np.zeros(SIZE * SIZE * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(SIZE, SIZE, 4)[::-1]; 
            for x, y, w, h in [r[2] for r in regions(zone, shell_)] + ([(0, 400, 1024, 134)] if zone == 'chest' else []): imgs[k][y:y + h + 4, x:x + w + 4] = a[y:y + h + 4, x:x + w + 4]
            print(k, time.time() - T0, flush=True)
        run('normal', 'NORMAL', 3, normal_space='TANGENT'); run('ao', 'AO', 12)
        ps = list(passes(list({m for o in high for m in o.data.materials})))
        for k, sock in (('farbe', 'Base Color'), ('rauh', 'Roughness'), ('metall', 'Metallic')):
            for use in ps: use(sock)
            run(k, 'EMIT', 2)
        # Netz schreiben (Godot-Achsen, y oben; Dreiecke im Uhrzeigersinn)
        G = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], -1).astype('<f4')
        Tn = unit(T - N * (T * N).sum(1, keepdims=True)); q = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, q, 1); w /= w.sum(1, keepdims=True)
        tri = np.concatenate([f[:, [0, 2, 1]], f[:, [0, 3, 2]]])
        with open(SRC + f'{zone}_{shell_}.bin', 'wb') as o:
            for a in (G(P), G(N), G(Tn), uv.astype('<f4'), q.astype('<i4'), w.astype('<f4'), tri.astype('<i4')): o.write(a.tobytes())
        json.dump({'punkte': len(P), 'dreiecke': len(tri)}, open(SRC + f'{zone}_{shell_}.json', 'w')); print(zone, shell_, len(P), len(tri), flush=True)
    c = np.clip(imgs['farbe'][..., :3], 0, 1); c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    save = lambda n, a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT + f'{shell_}_{n}.png')
    save('farbe', c); save('normal', imgs['normal'][..., :3]); save('orm', np.stack([imgs['ao'][..., 0], imgs['rauh'][..., 0], imgs['metall'][..., 0]], -1))


if __name__ == '__main__':
    for m in sys.argv[1:] or ('leather', 'mail', 'lamellar', 'plate'): bake(m)
