#!/usr/bin/env python3
"""Prüft, ob jedes Config.xxx in scripts/ auch in config.gd steht und ob ein Wert nirgends mehr benutzt wird.
Aufruf im Repo-Ordner: python3 tools/pruefen/config_check.py"""
import glob, re
cfg = open("scripts/config.gd").read()
names = set(re.findall(r"^var (\w+)", cfg, flags=re.M))
funcs = set(re.findall(r"^func (\w+)", cfg, flags=re.M)) | {"get", "set", "wall_fade_"}
files = glob.glob("scripts/**/*.gd", recursive=True)
src = "".join(open(f).read() for f in files) + "".join(open(f).read() for f in glob.glob("scenes/*.tscn"))
missing = sorted({(m, f) for f in files for m in re.findall(r"Config\.(\w+)", open(f).read())
		if m not in names and m not in funcs})
unused = [n for n in sorted(names) if len(re.findall(r"\b" + n + r"\b", src)) <= 1]
print("Fehlt in config.gd:", missing or "nichts")
print("Unbenutzt:", unused or "nichts")
