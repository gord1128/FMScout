#!/bin/bash
# 배포본을 만든다 — 빌드 · **ad-hoc 서명** · 검증 · DMG.
#
# **왜 손으로 하지 않고 스크립트인가.** 예전에는 릴리스 서명이 손으로 하는 일이었고 기록이
# 없었다. 그래서 그냥 빌드한 것을 올리면 Xcode 가 붙인 개발 서명이 조용히 나간다 —
# 그 서명에는 `com.apple.security.cs.debugger` 격인 `get-task-allow` 가 들어 있어서
# hardened runtime 의 디버거 차단이 풀린다. 아무 프로세스나 붙어 FMScout 메모리를 읽을 수
# 있다는 뜻이고, **PA 를 절대 노출하지 않는다**는 이 앱의 불변식이 거기서 뚫린다.
# 개발 인증서는 1년마다 만료되기도 한다.
#
# **왜 ad-hoc 인가.** 노터라이즈에는 유료 Apple Developer Program 의 Developer ID 인증서가
# 필요하고 그건 없다. Developer ID 없이 개발 인증서로 서명해 봐야 남의 맥에서 Gatekeeper 를
# 통과하지 못하는 것은 매한가지이고, 대신 만료와 `get-task-allow` 만 떠안는다.
# ad-hoc 은 만료도 팀 종속도 엔타이틀먼트도 없다. 사용자는 어느 쪽이든 한 번 허용해야 한다.
#
# hardened runtime 은 켠 채로 둔다. 노터라이즈가 없어 얻는 것이 적지만, 디버거 차단은
# 그대로 살아 있고 그게 위에서 막으려는 바로 그것이다.
#
#   사용: Tools/release.sh [출력폴더]
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-"$ROOT/build/release"}
DEV=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}

cd "$ROOT"
VERSION=$(awk -F'"' '/MARKETING_VERSION:/{print $2}' project.yml)
[ -n "$VERSION" ] || { echo "project.yml 에서 MARKETING_VERSION 을 못 읽었다" >&2; exit 1; }

# **빌드 번호는 손으로 올리지 않는다.** 손으로 올리는 값이면 아무도 안 올린다 — 릴리스
# 셋(0.1.0 · 0.1.1 · 0.2.1)이 전부 빌드 `1` 이었다. 커밋 수는 저절로 오르고, 되짚어 세면
# 같은 값이 나온다.
DIRTY=$(git status --porcelain 2>/dev/null || true)
if [ -n "$DIRTY" ]; then
    echo "거부: 커밋 안 된 변경이 있다 — 배포본은 어느 커밋에서 나왔는지 말할 수 있어야 한다" >&2
    printf '%s\n' "$DIRTY" | sed 's/^/    /' >&2
    exit 1
fi
BUILD=$(git rev-list --count HEAD)
COMMIT=$(git rev-parse --short HEAD)

echo "· FMScout $VERSION (빌드 $BUILD · $COMMIT)"

# ProbeKit 이 없으면 앱이 설치 기능을 아예 안 낸다. 배포본에 그게 빠지면 쓸모가 없다.
[ -d "$ROOT/Vendor/ProbeKit/game" ] || {
    echo "Vendor/ProbeKit 이 없다 — Tools/make-probekit.sh 를 먼저 돌려라" >&2; exit 1; }

rm -rf "$OUT"; mkdir -p "$OUT"

# **서명을 끄고 빌드한다.** Xcode 가 붙이는 개발 서명을 지우고 다시 하는 것보다,
# 애초에 안 붙이는 편이 낫다 — 인증서가 아예 없는 기계에서도 이 스크립트가 돈다.
echo "· 빌드 (Release, 서명 없음)"
# `-derivedDataPath` 로 완전히 격리한다. 없이 돌렸더니 **평소 개발 빌드 자리를 덮어썼다** —
# 릴리스를 한 번 만들고 나면 평소에 열던 앱이 서명 없는 딴것이 되어 있었다.
DEVELOPER_DIR="$DEV" xcodebuild \
    -project FMScout.xcodeproj -scheme FMScout -configuration Release \
    -derivedDataPath "$OUT/dd" \
    CONFIGURATION_BUILD_DIR="$OUT/build" \
    CURRENT_PROJECT_VERSION="$BUILD" FMSCOUT_COMMIT="$COMMIT" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
    build > "$OUT/build.log" 2>&1 || { tail -30 "$OUT/build.log"; exit 1; }

APP="$OUT/build/FMScout.app"
[ -d "$APP" ] || { echo "앱이 안 나왔다: $APP" >&2; exit 1; }

echo "· ad-hoc 서명"
# `--deep` 은 쓰지 않는다. ProbeKit 의 dylib 들은 앱이 실행하는 코드가 아니라 게임 폴더로
# 복사할 짐이라 리소스로 봉인되면 충분하고, 손대면 doorstop 쪽에서 무엇이 깨질지 모른다.
codesign --force --sign - --options runtime --timestamp=none "$APP"

echo "· 검증"
codesign --verify --strict --verbose=2 "$APP" 2>&1 | sed 's/^/    /'

# **이 검사가 이 스크립트의 존재 이유다.** 개발 서명이 새어 들어가면 여기서 멈춘다.
ENT=$(codesign -d --entitlements - "$APP" 2>/dev/null || true)
if printf '%s' "$ENT" | grep -q 'get-task-allow'; then
    echo "거부: 배포본에 get-task-allow 가 들어 있다 — 디버거가 붙어 메모리를 읽을 수 있다" >&2
    exit 1
fi
if printf '%s' "$ENT" | grep -qi 'entitlement'; then
    echo "참고: 엔타이틀먼트가 비어 있지 않다 —"; printf '%s\n' "$ENT" | sed 's/^/    /'
fi
codesign -dv --verbose=2 "$APP" 2>&1 | grep -E 'flags|Signature|TeamIdentifier' | sed 's/^/    /'

echo "· DMG"
DMG="$OUT/FMScout-$VERSION.dmg"
STAGE="$OUT/stage"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "FMScout $VERSION" -srcfolder "$STAGE" \
    -ov -format ULFO "$DMG"
rm -rf "$STAGE"

echo
echo "됐다: $DMG"
echo "  크기   $(/usr/bin/du -h "$DMG" | cut -f1)"
echo "  SHA256 $(shasum -a 256 "$DMG" | cut -d' ' -f1)"
echo "  커밋   $COMMIT (빌드 $BUILD)"
echo
echo "릴리스 설명에 적을 것: 서명이 ad-hoc 이라 처음 열 때 Gatekeeper 가 막는다."
echo "  시스템 설정 › 개인 정보 보호 및 보안 › 맨 아래 「무시하고 열기」"
