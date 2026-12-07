"""Exportiert die gewählten Varianten fürs Spiel nach assets/models/ (ohne Bühne, ohne Unterteilung).
Aufruf: SPIELMODELL=1 /tmp/bvenv/bin/python export_spiel.py"""
import os, sys
os.environ["SPIELMODELL"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
import held, lost, kiste
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models")
os.makedirs(OUT, exist_ok=True)
for name, fn in (("held_b", held.held_b), ("verlorener_c", lost.lost_c), ("kiste_b", kiste.kiste_b)):
    reset(); lib._mats.clear()
    root = fn()
    t = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children)
    export(root, os.path.join(OUT, name + ".glb"))
    print("EXPORT", name, t, "Dreiecke")
