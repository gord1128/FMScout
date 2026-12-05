<img src="Docs/icon.png" width="96" align="right" alt="FMScout 앱 아이콘">

# FMScout

Football Manager 26을 하면서 영입·재계약·전술을 판단하는 macOS 앱. 잠재 능력(PA)과 현재 능력(CA) 원값은 어떤 화면에도 나오지 않는다.

![FMScout 대시보드 — 상단 질의창, AI 브리핑 카드, 스쿼드 약점과 영입 후보](Docs/dashboard.png)

## 무엇을 하나

- **대시보드** — 계약이 얼마 남았는지, 지난 스냅샷 이후 누가 오르내렸는지, 노리던 선수가 이적 명단에 올랐는지
- **선수 검색** — 6만 8천 명. 필터 칩과 자연어 질문이 같은 조건을 만든다. 질문을 받으면 답보다 "해석된 조건"을 먼저 낸다
- **AI 리포트** — 후보 카드와 판단 근거 레일. 무엇이 순위에 들어가고 무엇이 안 들어가는지 레일에 적혀 있다
- **전술** — 공 소유 시 / 미소유 시로 나뉜 역할 68개. 자리마다 두 국면의 역할을 따로 고른다
- **이적 계획** — 유지 / 재계약 / 로테이션 / 정리 / 영입. 계약은 남은 기간이 아니라 대체 가능성으로 급한 순서를 정한다
- 관심 선수 목록, 선수 비교, 선수단, 스냅샷 비교, 구단 재정

순위 산식은 하나다. 한 명이 덮는 자리 전부에서 지금 우리 최고 대비 얻는 개선 폭의 합. 더하는 값이 전부 같은 단위라 가중치가 없다. 나이·예산·성장 여지는 사실로 표시하고 순위에 넣지 않는다.

## 왜 게임 메모리를 읽나

FM에는 선수 목록을 내보내는 기능이 있다. 그걸 쓰려면 잠재 기량 컬럼을 인게임 화면에 띄워야 하고, 그 화면을 한 번 보면 이 앱을 쓸 이유가 없어진다. 그래서 실행 중인 게임 메모리를 읽는다. 세이브 파일은 열지 않는다.

읽는 일은 게임 안에서 도는 BepInEx 플러그인 FMProbe가 하고, 앱은 그 결과 파일을 읽는다. 플러그인 소스는 [FMProbe](https://github.com/gord1128/FMProbe)에 있고, 컴파일된 것이 배포본에 담겨 나간다. 규칙 엔진 전부는 [FMScoutKit](https://github.com/gord1128/FMScoutKit)에 있다.

## 요구 사항

| 항목 | 값 |
| --- | --- |
| macOS | 26 이상 |
| CPU | Apple Silicon |
| 게임 | Football Manager 26 (Steam) |

## 설치

[릴리스](https://github.com/gord1128/FMScout/releases)에서 최신 `.dmg`를 받아 앱을 Applications로 옮긴다. 처음 열 때 "확인되지 않은 개발자" 경고가 뜬다. 시스템 설정 › 개인 정보 보호 및 보안 맨 아래에서 "확인 없이 열기"를 누르거나, 터미널에서 아래를 실행한다.

```bash
xattr -dr com.apple.quarantine /Applications/FMScout.app
```

게임을 읽으려면 설정(⌘,) › 게임 연결 › FMProbe 설치를 누른다. 설치에 필요한 것(BepInEx, UnityDoorstop, .NET 런타임, FMProbe)은 앱 안에 들어 있다. 되돌리려면 같은 자리의 「게임 폴더에서 걷어내기」를 누른다 — 설치 전에 있던 것이 있었으면 도로 놓고, 없었으면 통째로 뺀다.

## 설정

AI 리포트와 질문창만 API 키를 쓴다. 나머지 화면은 키 없이 동작한다. 설정(⌘,) › AI에서 **Google Gemini**와 **xAI Grok** 중 하나를 고른다(기본은 Gemini). 키는 제공자마다 따로 저장되고, 고른 쪽의 키를 두 자리에서 찾으며 환경변수가 먼저다.

| 제공자 | 환경변수 | 파일 | 키 받는 곳 |
| --- | --- | --- | --- |
| Google Gemini | `GEMINI_API_KEY` | `~/.config/fmscout/gemini.key` | [Google AI Studio](https://aistudio.google.com/apikey) — 무료, 하루 한도 |
| xAI Grok | `XAI_API_KEY` | `~/.config/fmscout/xai.key` | [xAI 콘솔](https://console.x.ai) — 선불 크레딧 |

환경변수는 앱이 고칠 수 없어서, 잡혀 있으면 파일보다 우선한다. 파일은 설정 화면이 저장하는 자리이고 본인만 읽도록 `0600`이다. 고른 제공자는 `~/.config/fmscout/provider`에 남아 CLI(`fmscout --ask`)도 같은 쪽을 쓴다. 스쿼드 요약을 밖으로 보내도 되는지는 제공자마다 처음 한 번 묻는다. Grok 요청은 xAI 쪽에 보관하지 않도록(`store: false`) 보낸다.

파일은 **평문이고 파일 권한으로만 보호된다.** 암호화하지 않는 것은 앱이 사용자에게 묻지 않고 스스로 복호화해야 하기 때문이다. 복호화에 필요한 것이 같은 기계에 있으면 같은 계정으로 도는 프로세스는 앱과 똑같이 읽을 수 있다. 그걸 실제로 가르려면 코드 서명에 묶인 키체인 ACL이 필요한데, 배포본이 ad-hoc 서명이라 빌드마다 신원이 바뀌어 매번 승인 창이 뜬다. `aws`나 `kubectl`이 하는 것과 같은 수준이다.

## 알려진 제약

- **경기 기록·평점·다른 구단의 관심을 못 읽는다.** 메모리에서 찾지 못했고, 시즌 시작 전이면 존재하지도 않는다. "최근 6경기" 같은 문장은 이 앱에 없다.
- **이적 가치(`transferValue`)는 DB 전원이 미설정이다.** 금액은 가이드 가치로 표시한다.
- **홈그로운은 정확히 판정하지 못한다.** 15~21세 훈련지 데이터가 덤프에 없다.
- **스카우트 예산은 아직 못 찾았다.** 이적·임금 예산과 잔고는 읽는다.
- **새로 읽으려면 게임이 켜져 있어야 한다.** 한 번 읽어 두면 게임을 꺼도 스냅샷으로 계속 볼 수 있다.
- **FMProbe 설치·갱신은 FM26이 꺼져 있을 때만 된다.** 게임이 파일을 잡고 있다.
- 배포본은 ad-hoc 서명이라 Gatekeeper 경고를 한 번 넘겨야 한다. Developer ID 인증서가 없어 공증할 수 없다.

## 직접 빌드하기

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project FMScout.xcodeproj -scheme FMScout -configuration Debug build
```

`xcode-select`가 Command Line Tools를 가리키고 있으면 앞에 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`를 붙인다. 프로젝트 파일은 git에 없으므로 파일을 더하거나 지운 뒤에는 `xcodegen generate`를 다시 돌려야 한다.

`Vendor/ProbeKit`(게임에 설치할 짐, 80MB)은 남의 바이너리라 저장소에 없다. 게임 폴더가 없어도 받아서 만들 수 있다.

```bash
Tools/make-probekit.sh --fetch
```

`curl`과 `tar`만 있으면 된다. 이미 BepInEx가 깔린 게임 폴더가 있으면 인자 없이 돌려 거기서 가져와도 된다. 짐이 없어도 개발 빌드는 도는데, 그때는 앱이 설치 기능을 아예 내지 않는다.

배포본은 `Tools/release.sh`로 짓는다. 빌드 · ad-hoc 서명 · 검사 · DMG를 한 번에 한다.

```bash
Tools/release.sh
```

**그냥 빌드해서 올리면 안 된다.** Xcode가 개발 서명에 `com.apple.security.get-task-allow`를 붙이는데, 그러면 hardened runtime의 디버거 차단이 풀려 아무 프로세스나 앱 메모리를 읽는다. 스크립트가 그걸 검사해서 막고, 빌드 번호를 커밋 수에서 뽑고, 커밋 안 된 변경이 있으면 거부한다.

Developer ID 인증서가 없어 노터라이즈는 못 한다. ad-hoc 서명은 만료도 팀 종속도 없고, 어느 쪽이든 받는 사람은 처음 한 번 「무시하고 열기」를 눌러야 하는 것이 같다.

## 문서

- [`DESIGN.md`](DESIGN.md) — 색·글꼴·간격 토큰과 화면 규칙
- [`FEATURES.md`](FEATURES.md) — 화면별 기능과 계산의 출처

## 라이선스

코드는 MIT다([`LICENSE`](LICENSE)). 두 가지는 예외다.

- `App/Resources/Fonts/`의 글꼴 세 벌(Pretendard Variable, JetBrains Mono, Archivo)은 SIL Open Font License 1.1이다. 전문은 `App/Resources/Licenses/OFL-1.1.txt`에 있다.
- 역할 점수의 바탕이 되는 FM26 역할표는 게임에서 옮겨 적은 것이라 저작권이 Sports Interactive에 있다. 속성 가중치의 근거인 FM-Arena 실측도 남이 잰 값이다. 원본 표는 이 저장소가 아니라 [FMScoutKit](https://github.com/gord1128/FMScoutKit)에 있다.

앱이 게임 폴더에 설치하는 제3자 소프트웨어(BepInEx, Il2CppInterop, UnityDoorstop, funchook, Harmony, Cpp2IL, Mono.Cecil, MonoMod, Dobby, .NET 런타임 등)는 저장소에 없고 배포본에만 들어간다. 저작권 표시와 라이선스 전문은 `App/Resources/Licenses/THIRD-PARTY.txt`에 담겨 함께 배포되며 앱 안 설정 › 정보에서도 읽을 수 있다.

**BepInEx와 Il2CppInterop은 고쳐진 빌드다.** BepInEx는 macOS arm64 바이너리를 내지 않는다(공식도 개발 빌드도 x64뿐). 여기 담기는 것은 [DadMych/fm26-player-export-macos](https://github.com/DadMych/fm26-player-export-macos)가 arm64로 돌게 고쳐 빌드한 것이고, 고친 내용과 소스 diff가 그 저장소에 공개돼 있다. FMScout이 직접 고친 것은 `run_bepinex_arm64.sh` 하나이며 셸 스크립트라 배포본이 곧 소스다(`Tools/probekit/`에도 같은 파일이 있다).

Unity 엔진 어셈블리는 담지 않는다. BepInEx가 첫 실행에 게임의 Unity 판본에 맞는 것을 스스로 내려받으므로, 처음 한 번은 인터넷이 필요하다.

메모리 오프셋 일부는 공개된 저장소에서 왔다. 오프셋은 사실이지 코드가 아니고, 옮겨 온 코드는 없다. 출처는 설정 › 정보에 적혀 있다.
