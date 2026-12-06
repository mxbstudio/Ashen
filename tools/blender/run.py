import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib, lib
from lib import *
import held, lost, kiste
OUT = sys.argv[sys.argv.index("--")+1] if "--" in sys.argv else "out"
which = sys.argv[-1].split(",")
jobs = {
 "held_a": (held.held_a, dict(target=(0,0,1.0), dist=4.6)),
 "held_b": (held.held_b, dict(target=(0,0,1.05), dist=4.8)),
 "held_c": (held.held_c, dict(target=(0,0,1.0), dist=4.6)),
 "lost_a": (lost.lost_a, dict(target=(0,0,1.25), dist=6.2)),
 "lost_b": (lost.lost_b, dict(target=(0,0,1.25), dist=6.2)),
 "lost_c": (lost.lost_c, dict(target=(0,0,1.3), dist=6.4)),
 "kiste_a": (kiste.kiste_a, dict(target=(0,0,0.35), dist=2.6, elev=35)),
 "kiste_b": (kiste.kiste_b, dict(target=(0,0,0.35), dist=2.6, elev=35)),
 "kiste_c": (kiste.kiste_c, dict(target=(0,0,0.4), dist=2.8, elev=35)),
}
os.makedirs(OUT, exist_ok=True)
for k in which:
    if k not in jobs: continue
    t=time.time()
    reset(); lib._mats.clear()
    fn, cam = jobs[k]
    stage(); root = fn(); pose(root, **({} if k.startswith('kiste') else {}))  if not k.startswith('kiste') else None
    lights_mood()
    camera(**cam)
    render(os.path.join(OUT, k+".png"))
    # Spielansicht: steil von oben wie im Spiel
    if os.environ.get("SPIEL"): camera(target=cam["target"], dist=cam["dist"]*1.9, elev=55, azim=-20, lens=55)
    if os.environ.get("SPIEL"): render(os.path.join(OUT, k+"_spiel.png"), 480, 480)
    export(root, os.path.join(OUT, k+".glb"))
    print("FERTIG", k, round(time.time()-t,1), "s")
