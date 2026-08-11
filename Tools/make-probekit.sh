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

# FMProbe는 게임 폴더에 설치된 것을 쓴다 — Release 빌드가 없을 수 있다.
[ -e "$PROBE" ] || PROBE="$GAME/BepInEx/plugins/FMProbe/FMProbe.dll"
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

echo "· .NET arm64 런타임"
# 심볼릭 링크로 두면 앱 번들 밖을 가리켜서 배포본에서 끊긴다. 실물로 담는다.
cp -RL "$DOTNET" "$OUT/game/dotnet_arm64"

echo "· FMProbe"
cp "$PROBE" "$OUT/game/BepInEx/plugins/FMProbe/FMProbe.dll"

# 설치본이 무엇인지 앱이 알아야 "설치됨 / 갱신 필요"를 가른다.
BEP=$(strings "$GAME/BepInEx/core/BepInEx.Core.dll" 2>/dev/null \
      | grep -oE '6\.[0-9.]+-be\.[0-9]+' | head -1)
cat > "$OUT/manifest.json" <<JSON
{
  "version": "$(date +%Y%m%d)",
  "bepinex": "${BEP:-unknown}",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
JSON

echo
echo "완성: $OUT  ($(/usr/bin/du -sh "$OUT" | cut -f1))"
cat "$OUT/manifest.json"
