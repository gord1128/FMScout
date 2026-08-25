#!/bin/bash
# 별표가 든 `Text` 가 `markdown:` 을 쓰는지 본다.
#
# `Text` 는 문자열 리터럴일 때만 마크다운을 읽는다. `+` 로 이어 붙이면 `String` 오버로드로
# 가서 `**전부**` 가 별표째 화면에 찍힌다. 두 번 당한 함정이라 기계로 막는다.
set -u
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re, glob, os, sys
def calls(src):
    out, i = [], 0
    while True:
        i = src.find("Text(", i)
        if i == -1: return out
        j, depth, instr, esc = i + 5, 1, False, False
        while j < len(src) and depth:
            c = src[j]
            if esc: esc = False
            elif c == "\\": esc = True
            elif c == '"': instr = not instr
            elif not instr:
                if c == "(": depth += 1
                elif c == ")": depth -= 1
            j += 1
        out.append((i, src[i:j]))
        i = j

bad = []
for f in sorted(glob.glob("App/**/*.swift", recursive=True)):
    src = re.sub(r'//[^\n]*', '', open(f, encoding="utf-8").read())
    for pos, call in calls(src):
        if "**" in call and "markdown:" not in call:
            bad.append(f"{f}:{src[:pos].count(chr(10))+1}  {' '.join(call.split())[:90]}")
if bad:
    print("별표가 든 Text 가 markdown: 을 안 씁니다 — 화면에 별표가 그대로 찍힙니다:")
    for b in bad: print("  " + b)
    sys.exit(1)
print("마크다운 검사 통과")
PY
