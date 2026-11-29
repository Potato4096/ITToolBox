import io, os, re, sys, glob

# The packs are GBK (code page 936): see tools\enc.py for why.

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
packs = {}
for code in ("zh-CN", "zh-TW", "en"):
    p = os.path.join(root, "i18n", code + ".txt")
    d = {}
    dup = []
    with io.open(p, "r", encoding="gbk") as f:
        for ln in f:
            ln = ln.rstrip("\r\n")
            if not ln.strip() or ln.lstrip().startswith(";"):
                continue
            if "=" not in ln:
                print("BAD LINE in %s: %r" % (code, ln))
                continue
            k, v = ln.split("=", 1)
            k = k.strip()
            if k in d:
                dup.append(k)
            d[k] = v
    packs[code] = d
    print("%-6s keys=%d dup=%s" % (code, len(d), dup if dup else "none"))

base = set(packs["zh-CN"])
for code in ("zh-TW", "en"):
    s = set(packs[code])
    print("  %s missing vs zh-CN: %s" % (code, sorted(base - s)))
    print("  %s extra   vs zh-CN: %s" % (code, sorted(s - base)))

# native names
names = {}
with io.open(os.path.join(root, "i18n", "names.txt"), "r", encoding="gbk") as f:
    for ln in f:
        ln = ln.strip()
        if not ln or ln.startswith(";") or "=" not in ln:
            continue
        k, v = ln.split("=", 1)
        names[k.strip()] = v
print("names:", names)

# collect used keys from scripts
used = {}
for path in glob.glob(os.path.join(root, "*.bat")) + glob.glob(os.path.join(root, "lib", "*.bat")) + glob.glob(os.path.join(root, "modules", "*.bat")):
    with io.open(path, "r", encoding="utf-8") as f:
        txt = f.read()
    for m in re.finditer(r"%(L_[A-Za-z0-9_]+)%", txt):
        used.setdefault(m.group(1), set()).add(os.path.basename(path))
    # same keys referenced through delayed expansion (!L_XXX!)
    for m in re.finditer(r"!(L_[A-Za-z0-9_]+)!", txt):
        used.setdefault(m.group(1), set()).add(os.path.basename(path))
    for m in re.finditer(r"%?(IT_LGN_[0-9])%?", txt):
        used.setdefault(m.group(1), set()).add(os.path.basename(path))

missing = []
for k, where in sorted(used.items()):
    if k.startswith("IT_LGN_"):
        if k not in names:
            missing.append((k, "names.txt", sorted(where)))
        continue
    for code in ("zh-CN", "zh-TW", "en"):
        if k not in packs[code]:
            missing.append((k, code, sorted(where)))

print("used keys:", len(used))
if missing:
    print("MISSING:")
    for k, code, where in missing:
        print("  %-18s %-8s %s" % (k, code, ",".join(where)))
else:
    print("all referenced keys present in every pack")

unused = sorted(base - set(k for k in used if k.startswith("L_")))
print("declared but unreferenced (%d): %s" % (len(unused), unused))
