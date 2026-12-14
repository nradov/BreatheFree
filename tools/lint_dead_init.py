#!/usr/bin/env python3
"""Flags initial values that are never read in source/*.mc:
- a local "var x = value;" overwritten unconditionally (at the same
  indentation) before x is read;
- a class member "var x = value;" that initialize() assigns unconditionally.
Prints GitHub Actions warnings; exits 1 if it found any."""
import glob
import re
import sys

found = []
for f in sorted(glob.glob("source/*.mc")):
    text = open(f).read()
    lines = text.split("\n")
    for i, line in enumerate(lines):
        m = re.match(r"(\s*)var (\w+)(?: as [^=;]+)?\s*=\s*.+;", line)
        if not m or len(m.group(1)) <= 4:
            continue
        indent, name = m.group(1), m.group(2)
        for j in range(i + 1, len(lines)):
            code = re.sub(r"//.*", "", lines[j])
            if code.strip() and len(code) - len(code.lstrip()) < len(indent):
                break  # end of the block
            if re.search(r"\b%s\b" % name, code):
                assign = re.match(r"%s%s\s*=([^=].*)" % (indent, name), code)
                if assign and not re.search(r"\b%s\b" % name, assign.group(1)):
                    found.append((f, i + 1, f"initial value of '{name}' is overwritten on line {j + 1} before it is read"))
                break
    for cls in re.finditer(r"\nclass (\w+)[^{]*\{(.*?)\n\}", text, re.S):
        body = cls.group(2)
        start = text[:cls.start(2)].count("\n") + 1
        init = re.search(r"\n    function initialize\([^)]*\)[^{]*\{(.*?)\n    \}", body, re.S)
        if not init:
            continue
        for mm in re.finditer(r"\n    (?:private |protected |public )?var (\w+)(?: as [^=;\n]+)?\s*=\s*[^;\n]+;", body):
            if re.search(r"\n        %s\s*=[^=]" % mm.group(1), init.group(1)):
                line = start + body[:mm.start()].count("\n") + 1
                found.append((f, line, f"member '{mm.group(1)}' is initialized here and again in initialize()"))
for f, line, msg in found:
    print(f"::warning file={f},line={line}::{msg}")
sys.exit(1 if found else 0)
