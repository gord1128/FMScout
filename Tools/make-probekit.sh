#!/bin/sh
# ProbeKit — 앱이 게임 폴더에 설치할 짐을 한 폴더로 모은다.
#
# 결과물(`Vendor/ProbeKit/`)은 **git에 넣지 않는다.** 90MB짜리 남의 바이너리다.
#
# ## 무엇이 필요한가
#
# 이 스크립트는 세 곳에서 재료를 가져온다. **셋 다 이 저장소 밖에 있다** — 즉 저장소만
# 받아서는 배포본을 만들 수 없다. 그게 이 파일이 길게 설명하는 이유다.
#
#   1. **BepInEx (Unity IL2CPP · macOS arm64) 가 이미 깔린 게임 폴더**
#      BepInEx 의 공식 릴리스는 macOS 를 x64 로만 낸다(`BepInEx-Unity.IL2CPP-macos-x64`).
#      arm64 로 네이티브 실행하려면 BE(bleeding edge) 빌드가 필요하다 — 지금 담긴 것은
#      `6.0.0-be.755` 다. https://builds.bepinex.dev/projects/bepinex_be
#      여기서 가져오는 것: `BepInEx/core` · `BepInEx/config` ·
#      `libdoorstop.dylib` · `steam_appid.txt`
#      (`unity-libs` 는 담지 않는다 — BepInEx 가 첫 실행에 스스로 내려받는다)
#
#   2. **arm64 .NET 런타임** (`$DOTNET`, 기본 `~/fm26_bep/dotnet_arm64`)
#      https://dotnet.microsoft.com/download 의 osx-arm64 런타임을 푼 것.
#
#   3. **FMProbe 빌드 산출물** (`$PROBE`) — 별도 저장소다.
#
# 실행 스크립트(`run_bepinex_arm64.sh`)만은 **이 저장소 것을 쓴다.** 그건 BepInEx 의
# `run_bepinex.sh` 를 우리가 고친 것이라 우리 소스이고, 게임 폴더에만 두면 앱의
# 「걷어내기」가 지울 수 있다. 고친 내용은 그 파일 맨 위 주석에 있다.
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
# 실행 스크립트는 우리 소스다. 게임 폴더가 아니라 저장소에서 가져온다.
SCRIPT="$ROOT/Tools/probekit/run_bepinex_arm64.sh"

# **없을 때 무엇을 해야 하는지 말한다.** 경로만 찍고 끝내면 처음 만드는 사람은
# 그것이 무엇인지도 모른다.
need() {
    [ -e "$1" ] && return 0
    echo "없다: $1" >&2
    [ -n "$2" ] && echo "  → $2" >&2
    exit 1
}
need "$GAME/BepInEx/core" \
     "BepInEx (Unity IL2CPP · macOS arm64) 를 게임 폴더에 먼저 깔 것. 공식 릴리스는 x64 뿐이라 BE 빌드가 필요하다: https://builds.bepinex.dev/projects/bepinex_be"
need "$GAME/libdoorstop.dylib" \
     "BepInEx 배포본에 함께 들어 있다. 위와 같은 곳."
need "$SCRIPT" \
     "이 저장소의 파일이다. git 이 온전한지 확인할 것."
need "$DOTNET" \
     "osx-arm64 .NET 런타임을 풀어 둘 것: https://dotnet.microsoft.com/download  (DOTNET_ARM64 로 자리를 바꿀 수 있다)"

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

echo "· BepInEx core·config"
cp -R "$GAME/BepInEx/core" "$OUT/game/BepInEx/core"
[ -d "$GAME/BepInEx/config" ] && cp -R "$GAME/BepInEx/config" "$OUT/game/BepInEx/config"

# **`unity-libs` 는 담지 않는다.** BepInEx 가 스스로 내려받는다 —
# `BepInEx.cfg` 의 `UnityBaseLibrariesSource` 가 기본값 그대로다:
#   https://unity.bepinex.dev/libraries/{VERSION}.zip
# 담지 않는 이유 둘. 그것은 **Unity 의 어셈블리**라 재배포 조건이 따로 있고, 게임의
# Unity 판본이 바뀌면 어차피 그 판본 것을 다시 받는다 — 담아 두면 낡은 9MB 를 들고
# 다니면서 위험만 진다. 대신 첫 실행에 인터넷이 필요하다.

echo "· doorstop · 실행 스크립트 · appid"
cp "$GAME/libdoorstop.dylib" "$OUT/game/"
cp "$SCRIPT" "$OUT/game/"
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

# 어디서 온 재료로 만들었는지 남긴다. 고지가 대는 판본이 실제와 맞는지 나중에 이걸로 본다.
DOTNET_VER=$(ls "$DOTNET"/../shared/Microsoft.NETCore.App 2>/dev/null | head -1)
[ -z "$DOTNET_VER" ] && DOTNET_VER=$(strings "$DOTNET/libcoreclr.dylib" 2>/dev/null \
    | grep -oE '^[0-9]+\.[0-9]+\.[0-9]+$' | head -1)

cat > "$OUT/manifest.json" <<JSON
{
  "version": "$(date +%Y%m%d)",
  "probe": "${PROBE_VER:-unknown}",
  "bepinex": "${BEP:-unknown}",
  "dotnet": "${DOTNET_VER:-unknown}",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "from": { "game": "$GAME", "dotnet": "$DOTNET", "probe": "$PROBE" }
}
JSON

echo
echo "완성: $OUT  ($(/usr/bin/du -sh "$OUT" | cut -f1))"
cat "$OUT/manifest.json"
