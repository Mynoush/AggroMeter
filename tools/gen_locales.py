#!/usr/bin/env python3
"""Regenerate the STRINGS table in AggroMeter.lua from tools/locales.py.

Usage: python3 tools/gen_locales.py
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from locales import LANGS, STRINGS  # noqa: E402

LUA_FILE = os.path.join(HERE, os.pardir, "AggroMeter.lua")
START = "local STRINGS = {\n"
END = "\n}\n\nlocal L = STRINGS.en"


def lua_string(text):
    out = []
    for ch in text:
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ord(ch) < 128:
            out.append(ch)
        else:
            if ord(ch) > 0xFF:
                raise SystemExit("character outside Latin-1 in %r: %r" % (text, ch))
            out.extend("\\%d" % b for b in ch.encode("utf-8"))
    return '"' + "".join(out) + '"'


def build():
    keys = [row[0] for row in STRINGS]
    dupes = {k for k in keys if keys.count(k) > 1}
    if dupes:
        raise SystemExit("duplicate keys: %s" % ", ".join(sorted(dupes)))
    width = max(len(k) for k in keys)
    lines = [START.rstrip("\n")]
    for i, lang in enumerate(LANGS):
        lines.append("    %s = {" % lang)
        for row in STRINGS:
            if len(row) != len(LANGS) + 1:
                raise SystemExit("wrong column count for %s" % row[0])
            lines.append("        %s = %s," % (row[0].ljust(width), lua_string(row[i + 1])))
        lines.append("    },")
    lines.append("}")
    return "\n".join(lines)


def main():
    with open(LUA_FILE, encoding="latin-1", newline="") as fh:
        raw = fh.read()
    # Work on LF internally and write back with the file's own line endings,
    # so a CRLF checkout (core.autocrlf=true on Windows) works too.
    eol = "\r\n" if "\r\n" in raw else "\n"
    src = raw.replace("\r\n", "\n")
    start = src.index(START)
    end = src.index(END, start)
    new = src[:start] + build() + src[end + len("\n}"):]
    with open(LUA_FILE, "w", encoding="latin-1", newline="") as fh:
        fh.write(new.replace("\n", eol))
    print("wrote %d keys x %d languages" % (len(STRINGS), len(LANGS)))


if __name__ == "__main__":
    main()
