#!/usr/bin/env python3
"""select-modules.py MODDIR ALLOWFILE: delete every .ko under MODDIR/kernel that is not in the allow list or a dependency of one.
The index files (modules.dep, modules.alias, the .bin ones) are kept as they are, so modprobe still finds the modules that remain and skips the rest.
MODDIR is like lib/modules/6.15.6. Standard library only; runs on the build host."""
import os, sys
moddir, allow = sys.argv[1], sys.argv[2]
want = {l.split("#")[0].strip().replace("-", "_") for l in open(allow) if l.split("#")[0].strip()}
dep = {}
for line in open(os.path.join(moddir, "modules.dep")):
    path, _, deps = line.partition(":")
    dep[path.strip()] = deps.split()
name = lambda p: os.path.basename(p).split(".ko")[0].replace("-", "_")
keep, todo = set(), [p for p in dep if name(p) in want]
missing = want - {name(p) for p in dep}
while todo:
    p = todo.pop()
    if p in keep: continue
    keep.add(p); todo += dep.get(p, [])
gone = kept = 0
for root, _, files in os.walk(os.path.join(moddir, "kernel")):
    for f in files:
        full = os.path.join(root, f); rel = os.path.relpath(full, moddir)
        if ".ko" in f and rel not in keep: os.remove(full); gone += 1
        elif ".ko" in f: kept += 1
print(f"select-modules: kept {kept}, removed {gone}; not in this kernel: {sorted(missing) or 'none'}")
