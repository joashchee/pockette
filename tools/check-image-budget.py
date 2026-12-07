#!/usr/bin/env python3
"""Check a Buildroot defconfig against docs/PACKAGES.md (the allow-list) and, given a size, the config's budget.

usage: check-image-budget.py --config stage1|dos [--packages docs/PACKAGES.md] [--defconfig FILE] [--size-bytes N | --target DIR]
Exit 0 when within the list and budget, 1 with one line per problem otherwise. Checks the symbols a defconfig turns on
(the decisions), not what Buildroot selects for them (their dependencies, listed by `make legal-info`).
"""
import argparse, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)


def allow_list(text):
    """{symbol: set of configs} from the table rows: | `BR2_PACKAGE_X` | stage1, dos | why |"""
    out = {}
    for line in text.splitlines():
        m = re.match(r"\|\s*`(BR2_PACKAGE_[A-Z0-9_]+)`\s*\|\s*([a-z0-9, ]+?)\s*\|\s*(.*?)\s*\|\s*$", line)
        if m:
            if not m.group(3):
                raise SystemExit(f"PACKAGES.md: {m.group(1)} has no reason")
            out[m.group(1)] = {c.strip() for c in m.group(2).split(",")}
    return out


def budgets(text):
    """{config: bytes} from the budget table: | `stage1` | **40 MB** | ..."""
    out = {}
    for line in text.splitlines():
        m = re.match(r"\|\s*`([a-z0-9]+)`\s*\|\s*\*\*(\d+)\s*MB\*\*", line)
        if m:
            out[m.group(1)] = int(m.group(2)) * 1000 * 1000
    return out


def enabled(defconfig_text):
    return [m.group(1) for m in re.finditer(r"^(BR2_PACKAGE_[A-Z0-9_]+)=y\s*$", defconfig_text, re.M)]


def tree_bytes(path):
    total = 0
    for root, _dirs, files in os.walk(path):
        for f in files:
            p = os.path.join(root, f)
            if not os.path.islink(p):
                total += os.lstat(p).st_size
    return total


def check(config, packages_text, defconfig_text, size=None):
    problems = []
    allowed = allow_list(packages_text)
    for sym in enabled(defconfig_text):
        ok = allowed.get(sym)
        if not ok or not ({"all", config} & ok):
            problems.append(f"{sym} is on in the {config} defconfig but not allowed for it in docs/PACKAGES.md (add it with a reason)")
    if size is not None:
        b = budgets(packages_text).get(config)
        if b is None:
            problems.append(f"no budget for {config} in docs/PACKAGES.md")
        elif size > b:
            problems.append(f"{config} root file system is {size / 1e6:.1f} MB, over its {b / 1e6:.0f} MB budget (docs/PACKAGES.md)")
    return problems


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", required=True)
    ap.add_argument("--packages", default=os.path.join(REPO, "docs", "PACKAGES.md"))
    ap.add_argument("--defconfig")
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--size-bytes", type=int)
    g.add_argument("--target")
    a = ap.parse_args()
    defconfig = a.defconfig or os.path.join(REPO, "image", "br2-external", "configs", f"pockette_r36s_{a.config}_defconfig")
    size = a.size_bytes if a.size_bytes is not None else (tree_bytes(a.target) if a.target else None)
    with open(a.packages) as f:
        pk = f.read()
    with open(defconfig) as f:
        dc = f.read()
    problems = check(a.config, pk, dc, size)
    for p in problems:
        print("budget: " + p)
    if not problems:
        print(f"budget: {a.config} within the allow-list" + (f" and its budget ({size / 1e6:.1f} MB)" if size is not None else ""))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
