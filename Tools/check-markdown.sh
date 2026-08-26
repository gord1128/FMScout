#!/bin/bash
# 별표(`**`)가 엉뚱한 자리에 들어갔는지 본다.
#
# 두 가지를 막는다.
#
# 1. `Text` 는 **문자열 리터럴일 때만** 마크다운을 읽는다. `+` 로 이어 붙이면 `String`
#    오버로드로 가서 `**전부**` 가 별표째 화면에 찍힌다. 두 번 당한 함정이다.
# 2. 도움말과 접근성 문구는 마크다운을 읽지 않거나, 읽어도 소용이 없다.
#    `.help` 는 이 앱에서 대개 런타임 `String` 을 받고(그러면 별표가 그대로 그려진다),
#    `fmTooltip` 은 `String` 만 받는 데다 그 값을 `accessibilityLabel` 로도 넘긴다 —
#    즉 별표가 **그려지기도 하고 보이스오버가 읽기도** 한다.
#
# 어느 쪽이든 빠져나가는 길은 하나다: `Text(…, markdown:)` 로 명시할 것.
set -u
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re, glob, sys

# 여는 괄호부터 짝이 맞는 닫는 괄호까지. 문자열 안의 괄호는 세지 않는다.
def calls(src, prefix):
    out, i = [], 0
    while True:
        i = src.find(prefix, i)
        if i == -1: return out
        j, depth, instr, esc = i + len(prefix), 1, False, False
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

WATCHED = ["Text(", ".help(", ".fmTooltip(",
           ".accessibilityLabel(", ".accessibilityValue(", ".accessibilityHint("]

bad = []
for f in sorted(glob.glob("App/**/*.swift", recursive=True)):
    # 주석은 규칙 밖이다 — 이 파일의 머리말처럼 별표를 설명에 쓰는 자리가 있다.
    src = re.sub(r'//[^\n]*', '', open(f, encoding="utf-8").read())
    for prefix in WATCHED:
        for pos, call in calls(src, prefix):
            if "**" in call and "markdown:" not in call:
                line = src[:pos].count(chr(10)) + 1
                bad.append((f, line, f"{f}:{line}  {prefix[:-1]}  {' '.join(call.split())[:80]}"))

if bad:
    print("별표가 마크다운으로 읽히지 않는 자리에 있습니다:")
    # 줄 번호는 숫자로 세운다 — 글자로 세우면 10이 5보다 앞에 온다.
    for _, _, b in sorted(bad): print("  " + b)
    print()
    print("화면에는 별표가 그대로 찍히고, 접근성 문구는 보이스오버가 별표를 읽습니다.")
    print("`Text(…, markdown:)` 로 넘기거나 별표를 빼세요.")
    sys.exit(1)
print("마크다운 검사 통과")
PY
