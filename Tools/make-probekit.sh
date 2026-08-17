#!/bin/sh
# ProbeKit — 앱이 게임 폴더에 설치할 짐을 한 폴더로 모은다.
#
# 결과물(`Vendor/ProbeKit/`)은 **git에 넣지 않는다.** 90MB짜리 남의 바이너리이고,
# 아래 두 곳에서 그대로 복사해 오는 것이라 저장소에 둘 이유가 없다.
#
#   1. 이미 동작하는 게임 설치본  — BepInEx·doorstop·실행 스크립트
#   2. `~/fm26_bep/dotnet_arm64` — arm64 .NET 런타임
#   3. FMProbe 빌드 산출물        — FMProbe.dll
#
# 담지 않는 것: `BepInEx/interop/`(79MB). 첫 실행 때 Cpp2IL이 만든다 —
# 담아도 게임 빌드가 바뀌면 어차피 다시 만들어진다.
#
#   사용: Tools/make-probekit.sh [게임폴더]
set -e

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/Vendor/ProbeKit"
GAME=${1:-"$HOME/Library/Application Support/Steam/steamapps/common/Football Manager 26"}
DOTNET=${DOTNET_ARM64:-"$HOME/fm26_bep/dotnet_arm64"}
PROBE=${FMPROBE_DLL:-"$HOME/Developer/FMProbe/bin/Release/FMProbe.dll"}

need() { [ -e "$1" ] || { echo "없다: $1" >&2; exit 1; }; }
need "$GAME/BepInEx/core"
need "$GAME/libdoorstop.dylib"
need "$GAME/run_bepinex_arm64.sh"
need "$DOTNET"

# Release 빌드와 게임에 깔린 것 중 **새 쪽**을 담는다.
#
# 예전에는 Release를 무조건 먼저 집었다. 그 빌드가 깔린 것보다 오래됐으면 설치기가
# 조용히 다운그레이드시킨다 — 어느 쪽을 담았는지 화면에도 로그에도 안 남으니
# 게임에서 옛 동작이 나올 때까지 아무도 모른다. 고른 쪽을 반드시 찍는다.
INSTALLED="$GAME/BepInEx/plugins/FMProbe/FMProbe.dll"
if [ -e "$PROBE" ] && [ -e "$INSTALLED" ]; then
    [ "$INSTALLED" -nt "$PROBE" ] && PROBE="$INSTALLED"
elif [ ! -e "$PROBE" ]; then
    PROBE="$INSTALLED"
fi
need "$PROBE"

rm -rf "$OUT"
mkdir -p "$OUT/game/BepInEx/plugins/FMProbe"

echo "· BepInEx core·unity-libs·config"
cp -R "$GAME/BepInEx/core" "$OUT/game/BepInEx/core"
cp -R "$GAME/BepInEx/unity-libs" "$OUT/game/BepInEx/unity-libs"
[ -d "$GAME/BepInEx/config" ] && cp -R "$GAME/BepInEx/config" "$OUT/game/BepInEx/config"

echo "· doorstop · 실행 스크립트 · appid"
cp "$GAME/libdoorstop.dylib" "$OUT/game/"
cp "$GAME/run_bepinex_arm64.sh" "$OUT/game/"
[ -f "$GAME/steam_appid.txt" ] && cp "$GAME/steam_appid.txt" "$OUT/game/"
chmod +x "$OUT/game/run_bepinex_arm64.sh"

# LGPL 구성요소(BepInEx·UnityDoorstop)의 고지가 바이너리를 따라가야 한다. 앱 번들에도
# 들어 있지만 짐만 떼어 옮기는 경우가 있어서, 짐 안에도 한 벌 둔다.
echo "· 라이선스 고지"
cp "$ROOT/App/Resources/Licenses/THIRD-PARTY.txt" "$OUT/game/"

echo "· .NET arm64 런타임"
# 심볼릭 링크로 두면 앱 번들 밖을 가리켜서 배포본에서 끊긴다. 실물로 담는다.
cp -RL "$DOTNET" "$OUT/game/dotnet_arm64"

echo "· FMProbe  ←  $PROBE"
cp "$PROBE" "$OUT/game/BepInEx/plugins/FMProbe/FMProbe.dll"

# 설치본이 무엇인지 앱이 알아야 "설치됨 / 갱신 필요"를 가른다.
BEP=$(strings "$GAME/BepInEx/core/BepInEx.Core.dll" 2>/dev/null \
      | grep -oE '6\.[0-9.]+-be\.[0-9]+' | head -1)
# 플러그인의 진짜 버전. `version` 은 날짜라 갱신 여부를 가리는 데는 좋지만 화면에 보여 줄
# 것이 못 된다 — 설정에 "설치됨 · 20260817"이라고 뜨던 것이 그것이다. 버전은 Probe.cs 의
# 상수 하나가 출처다.
PROBE_SRC=${FMPROBE_SRC:-"$HOME/Developer/FMProbe/Probe.cs"}
PROBE_VER=$(grep -oE 'VERSION = "[0-9][0-9.]*"' "$PROBE_SRC" 2>/dev/null \
            | grep -oE '[0-9][0-9.]+' | head -1)
[ -z "$PROBE_VER" ] && echo "· 경고: $PROBE_SRC 에서 버전을 못 읽었다" >&2

cat > "$OUT/manifest.json" <<JSON
{
  "version": "$(date +%Y%m%d)",
  "probe": "${PROBE_VER:-unknown}",
  "bepinex": "${BEP:-unknown}",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
JSON

echo
echo "완성: $OUT  ($(/usr/bin/du -sh "$OUT" | cut -f1))"
cat "$OUT/manifest.json"
