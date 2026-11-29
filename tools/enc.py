#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Switch the text packs between UTF-8 (editing) and GBK (shipping).

Why GBK is the shipping encoding
--------------------------------
The console code page is 936, because Windows 8.1 and older reject non-ASCII
output at 65001: their console picks a raster font that cannot render UTF-8,
and every write fails with "The system cannot write to the specified device".
GBK works on XP through 11 without touching any console setting, and it can
still encode Simplified Chinese, Traditional Chinese and ASCII, so all three
language packs fit in it.

The drawback: GBK files look like mojibake in UTF-8-only editors (including
the editor used to maintain this project). So the normal loop is

    python tools\\enc.py --utf8        # GBK -> UTF-8, edit freely
    python tools\\enc.py               # UTF-8 -> GBK, commit this

Both directions rewrite in place and abort on the first character the target
encoding cannot store, so nothing is ever silently replaced by '?'.

Files handled by default: i18n\\*.txt and data\\*.txt (not the gbk
subdirectories, none should exist). Pass explicit paths to override.
"""

import io
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

DEFAULT_FILES = [
    "i18n/zh-CN.txt",
    "i18n/zh-TW.txt",
    "i18n/en.txt",
    "i18n/names.txt",
    "data/os-labels.txt",
    "data/classroom-apps.txt",
]


def decode(data, source):
    if source == "utf-8":
        return data.decode("utf-8")
    return data.decode("gbk")


def convert(path, target):
    with io.open(path, "rb") as fh:
        raw = fh.read()

    source = "gbk" if target == "utf-8" else "utf-8"
    try:
        text = decode(raw, source)
    except UnicodeDecodeError as exc:
        print("  !! %s is not valid %s: %s" % (path, source, exc))
        return False

    # CRLF everywhere: cmd's for /f and the repo style both want it.
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\n", "\r\n")

    try:
        out = text.encode(target)
    except UnicodeEncodeError as exc:
        bad = text.split("\r\n")
        line_no = text[:exc.start].count("\r\n") + 1
        print("  !! %s line %d cannot be stored in %s: %r"
              % (path, line_no, target, bad[line_no - 1][:60]))
        return False

    if out != raw:
        with io.open(path, "wb") as fh:
            fh.write(out)
        print("  ok %-24s -> %s" % (os.path.relpath(path, ROOT), target))
    else:
        print("  -- %-24s already %s" % (os.path.relpath(path, ROOT), target))
    return True


def main(argv):
    target = "gbk"
    paths = []

    for arg in argv:
        if arg == "--utf8":
            target = "utf-8"
        elif arg in ("-h", "--help"):
            print(__doc__)
            return 0
        else:
            paths.append(arg)

    if not paths:
        paths = [os.path.join(ROOT, p.replace("/", os.sep)) for p in DEFAULT_FILES]

    ok = True
    for path in paths:
        if not os.path.exists(path):
            print("  -- %s missing, skipped" % path)
            continue
        if not convert(path, target):
            ok = False

    print("")
    print("done: %s" % target if ok else "FAILED: fix the lines above")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
