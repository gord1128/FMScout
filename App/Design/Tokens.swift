import SwiftUI
import AppKit

/// 핸드오프 디자인 토큰을 그대로 옮긴 것.
///
/// 값을 여기 한 번만 적고 뷰는 이름으로만 부른다 — 화면마다 헥스를 흩뿌리면
/// 디자인이 바뀔 때 어디를 고쳐야 하는지 알 수 없게 된다.
///
/// ## 어두운 테마
///
/// 핸드오프에는 다크 팔레트가 없다. **그래도 색을 지어내지는 않았다** — 이 디자인은
/// 이미 어두운 면을 한 벌 갖고 있다. 등록 상황·브리핑 카드의 `dark`·`darkText`·
/// `darkMuted`·`darkRow`·`lime`, 그리고 전술 화면 잔디의 `Pitch` 한 벌이 그것이다.
/// 특히 잔디 팔레트에는 **어두운 면 위에서 읽히는 좋음·보통·나쁨**이 이미 정해져 있다.
/// 어두운 테마는 그 어휘를 화면 전체로 올린 것이고, 사이를 메우는 몇 단계만 보간했다.
///
/// 그래서 중립색이 순회색이 아니라 초록으로 기울어 있다. 이 앱의 어두운 면은 처음부터
/// 초록이었다 — 회색 다크 테마를 얹으면 잔디와 브리핑 카드만 다른 앱처럼 보인다.
enum FM {

    // ── 색 ──────────────────────────────────────────────────────────────────
    //
    // 값은 전부 `Color(light:dark:)`로 한 쌍씩 묶여 있다. 그리는 순간의 외양으로
    // 풀리므로 **부르는 쪽은 한 글자도 바뀌지 않는다.**
    enum C {
        static let canvas = Color(light: 0xEDEDE9, dark: 0x0B1811)
        static let appBG = Color(light: 0xF6F6F4, dark: 0x101E17)
        static let surface = Color(light: 0xFFFFFF, dark: 0x16291F)
        static let sunken = Color(light: 0xFAFAF8, dark: 0x1B3025)
        static let rowActive = Color(light: 0xFAFCFA, dark: 0x1E3A2C)

        static let border = Color(light: 0xE4E3DE, dark: 0x24382C)
        static let borderSoft = Color(light: 0xE9E8E3, dark: 0x203328)
        static let divider = Color(light: 0xF2F1EC, dark: 0x1F3227)
        static let dividerStrong = Color(light: 0xEFEEE9, dark: 0x24382C)

        // 밝은 면에서는 진한 순으로 어두워지고, 어두운 면에서는 진한 순으로 밝아진다.
        // 다섯 단계의 **순서**가 뜻이므로 값이 아니라 순서를 맞춘다.
        // 다섯 단의 **순서가 뜻이다.** 아래 세 단은 2026-08-25 에 다시 벌렸다 —
        // `inkGhost` 가 흰 바탕에서 3.36:1 이라 11~12px 캡션이 WCAG AA(4.5:1)에 못 미쳤다.
        // 한 단만 내리면 `inkFaint` 와 붙어 사다리가 넷이 되므로 아래 세 단을 함께 옮겼다.
        // 지금 비율은 17.5 / 10.3 / 7.45 / 5.74 / 4.69 로 단 사이가 1.22~1.69배다.
        // **어두운 값은 그대로다** — 어두운 면에서는 이미 5.68 이상이라 고칠 이유가 없다.
        static let ink = Color(light: 0x191A17, dark: 0xEAF1EC)
        static let ink2 = Color(light: 0x3F413B, dark: 0xD8E3DC)
        static let inkMuted = Color(light: 0x54564E, dark: 0xC3D2C9)
        static let inkFaint = Color(light: 0x65675F, dark: 0xA7BAAE)
        static let inkGhost = Color(light: 0x737569, dark: 0x8CA396)
        static let neutralBar = Color(light: 0xC9C8C2, dark: 0x3D5548)
        /// 뜻을 싣지 않은 **채워진 막대** — 선수 상세의 평범한 능력치(10–14) 같은 것.
        ///
        /// 밝은 면에서는 `ink2`와 같은 값이라 예전에는 그냥 `ink2`를 썼는데, 어두운 면에서
        /// 잉크를 따라가면 안 된다. 어두운 테마의 `ink2`는 거의 흰색이라 **뜻 없는 막대가
        /// 강조(15 이상)보다 더 튄다** — 색의 순서가 뒤집힌다. 글자색과 채움색은 여기서
        /// 갈라진다.
        static let barNeutral = Color(light: 0x3F413B, dark: 0x7E9488)
        /// 뜻이 없는 태그·칩·세그먼트 껍데기의 바탕. 상태색과 달리 아무 의미도 싣지 않는다.
        static let neutralTag = Color(light: 0xF1F1EE, dark: 0x1F3227)

        // 어두운 면의 강조는 잔디의 `Pitch.good`이다. 밝은 면의 짙은 초록을 그대로 쓰면
        // 어두운 바탕에 묻혀 링크인지 본문인지 구분되지 않는다.
        // hover는 방향이 뒤집힌다 — 밝은 면에서는 더 어두워지고, 어두운 면에서는 더 밝아진다.
        static let accent = Color(light: 0x14653F, dark: 0x67D19A)
        static let accentHover = Color(light: 0x0E4A2D, dark: 0x86DFB2)
        static let accentSoft = Color(light: 0xE7F2EB, dark: 0x1B3A2B)
        static let accentBorder = Color(light: 0xBDE0CB, dark: 0x2F6046)
        /// 더보기 팝오버·설정창의 연한 초록 바탕. `accentSoft`보다 한 단계 옅다 —
        /// 목록 행처럼 넓은 면을 채우는 자리라 칩과 같은 농도로 칠하면 무거워진다.
        static let tint = Color(light: 0xF4F9F6, dark: 0x173026)
        static let tintHover = Color(light: 0xEEF5F1, dark: 0x1C382B)

        /// 색으로 꽉 채운 **면 위에** 얹는 글자·아이콘 — 강조색 버튼, 파괴 버튼, 선택된
        /// 세그먼트. 밝은 면에서는 짙은 버튼 위의 흰 글자, 어두운 면에서는 밝은 버튼 위의
        /// 짙은 글자다. 강조색·위험색이 두 테마에서 **명도가 뒤집히므로** 글자도 뒤집힌다.
        ///
        /// `.white`를 박아 두면 어두운 테마에서 밝은 민트 위의 흰 글자가 되어 사라진다.
        /// 색 면을 배경으로 깔았다면 글자는 반드시 이것이어야 한다.
        static let onSolid = Color(light: 0xFFFFFF, dark: 0x08170F)
        /// `dark` 패널 위의 제목. 패널이 두 테마에서 다른 값이므로 글자도 따라간다.
        static let onDark = Color(light: 0xFFFFFF, dark: 0xEEF5F0)
        /// 꺼진·잠긴 토글의 손잡이. 켜진 트랙 위의 손잡이는 `onSolid`다 — 그쪽은 강조색
        /// 면이라 같은 규칙을 따른다.
        static let switchKnob = Color(light: 0xFFFFFF, dark: 0xC3D2C9)

        /// 팝오버 테두리. 카드의 `border`보다 진하다 — 카드와 달리 창 위에 떠 있어서
        /// 같은 농도로는 가장자리가 배경에 묻힌다. 어두운 면에서는 반대로 더 밝다.
        static let popoverBorder = Color(light: 0xDAD9D3, dark: 0x3A5F4A)
        /// 꺼진 토글의 트랙.
        static let switchOff = Color(light: 0xD9D8D2, dark: 0x35493E)

        // 등록 상황·브리핑 카드의 어두운 패널.
        //
        // **어두운 테마에서는 방향이 뒤집힌다.** 밝은 앱에서 이 패널은 바닥보다 훨씬 어두워서
        // 눈에 띄었는데, 어두운 앱에서 같은 값을 쓰면 바닥에 녹아 카드가 사라진다.
        // 그래서 어두운 테마에서는 카드보다 한 단 **밝은** 초록으로 띄운다 — 뜻(이 패널은
        // 다른 면이다)은 지키고 방법만 바꾼 것이다.
        static let dark = Color(light: 0x14261D, dark: 0x1E3A2C)
        static let darkLine = Color(light: 0x22392C, dark: 0x2E5240)
        static let darkText = Color(light: 0xD8E3DC, dark: 0xDDE8E1)
        static let darkMuted = Color(light: 0x8CA396, dark: 0x9AB2A4)
        static let darkInactive = Color(hex: 0xC3D2C9)
        static let darkRow = Color(light: 0x1E3A2C, dark: 0x2A4B39)
        /// 어두운 면 위의 유일한 강조. 두 테마 모두 어두운 면에만 얹히므로 값이 하나다.
        static let lime = Color(hex: 0xC6F04B)

        // 의미색도 어두운 면에서는 잔디 팔레트를 쓴다 — 같은 뜻의 다른 값이지
        // 새로 지어낸 색이 아니다.
        static let warn = Color(light: 0xC77E1E, dark: 0xE7B25E)
        static let warnBG = Color(light: 0xFDF2E2, dark: 0x3A2D14)
        static let danger = Color(light: 0xB4432F, dark: 0xE8806E)
        /// 파괴 버튼을 누르기 직전. `accent`/`accentHover`와 같은 관계다.
        static let dangerHover = Color(light: 0x963725, dark: 0xF09B8B)
        static let dangerBG = Color(light: 0xFBEAE6, dark: 0x3A211B)

        /// 대화상자가 뒤 화면을 덮는 막. 어두운 면에서는 더 진해야 한다 —
        /// 같은 알파로는 이미 어두운 바닥 위에서 덮였다는 것이 읽히지 않는다.
        static let scrim = Color(light: 0x191A17, dark: 0x000000,
                                 lightAlpha: 0.32, darkAlpha: 0.58)
        /// 툴팁 바탕. 밝은 면에서는 앱에서 유일하게 어두운 면이라 잉크색을 그대로 쓰지만,
        /// 어두운 앱에서 같은 값을 쓰면 바닥과 구분되지 않는다 — 그래서 띄운다.
        static let tooltipBG = Color(light: 0x191A17, dark: 0x2C4638)
        static let tooltipText = Color(light: 0xF6F6F4, dark: 0xEAF1EC)

        // 그림자. 밝은 면의 값을 그대로 어두운 면에 쓰면 두 가지가 어긋난다 —
        // 알파가 낮아 아무것도 안 보이고, 잉크색을 쓰면(어두운 테마의 잉크는 거의 흰색이다)
        // 그림자가 아니라 후광이 된다. 그래서 색과 진하기를 한 쌍으로 묶어 둔다.
        static let shadowCard = Color(light: 0x191A17, dark: 0x000000,
                                      lightAlpha: 0.05, darkAlpha: 0.34)
        static let shadowPopover = Color(light: 0x191A17, dark: 0x000000,
                                         lightAlpha: 0.16, darkAlpha: 0.48)
        static let shadowTooltip = Color(light: 0x191A17, dark: 0x000000,
                                         lightAlpha: 0.20, darkAlpha: 0.52)
        static let shadowDialog = Color(light: 0x191A17, dark: 0x000000,
                                        lightAlpha: 0.22, darkAlpha: 0.58)

        /// 전술 화면의 잔디 위에서만 쓰는 색.
        ///
        /// 밝은 표면의 상태색을 그대로 얹으면 초록(`accent`)이 잔디에 묻히고 주황이
        /// 탁해진다. 그래서 같은 뜻(좋음·보통·나쁨)을 어두운 면에서 읽히는 다른 값으로
        /// 한 벌 더 둔다 — 색을 지어낸 것이 아니라 디자인이 표로 두 벌을 준 것이다.
        ///
        /// **여기는 테마를 따라가지 않는다.** 잔디는 두 테마 모두 어둡다. 오히려 이 표가
        /// 어두운 테마 전체의 원본이 됐다 — `accent`·`warn`·`danger`의 어두운 면 값이
        /// `good`·`fair`·`poor`다.
        enum Pitch {
            static let top = Color(hex: 0x153021)
            static let bottom = Color(hex: 0x10241A)
            static let edge = Color(hex: 0x0B1811)
            static let marking = Color.white.opacity(0.22)
            static let goalFill = Color.white.opacity(0.05)
            static let goalLine = Color.white.opacity(0.30)
            static let centreSpot = Color.white.opacity(0.40)

            static let good = Color(hex: 0x67D19A)
            static let fair = Color(hex: 0xE7B25E)
            static let poor = Color(hex: 0xE8806E)
            /// 미배정. 뜻이 없는 회색이어야 한다 — 나쁨으로 읽히면 안 된다.
            static let idle = Color(hex: 0x93A29A)

            static let badge = Color(hex: 0xF4F7F5)
            static let badgeSelected = Color(hex: 0xEAF3ED)
            static let badgeInk = Color(hex: 0x12271C)
            static let emptyBadge = Color.white.opacity(0.08)
            static let emptyBadgeInk = Color(hex: 0xB7C4BC)
            static let ring = Color.white.opacity(0.35)

            static let name = Color(hex: 0xEAF0EC)
            static let nameIdle = Color(hex: 0xA9B6AE)
            static let zoneLabel = Color(hex: 0xF0B3A7)
        }
    }

    // ── 글꼴 ────────────────────────────────────────────────────────────────
    //
    // 핸드오프가 정한 세 벌을 번들에 넣었다(`App/Resources/Fonts`, `ATSApplicationFontsPath`).
    // v1 명세의 Instrument Sans는 한글 글리프가 없어서 폐기됐다 — 화면이 거의 한글인 앱이라
    // 한글 얼굴이 본문을 맡는 편이 맞다.
    //
    // - **Pretendard Variable** — 본문. 라틴까지 맡긴다. 라틴만 Archivo로 떼면
    //   한 줄 안에서 두 얼굴이 섞여 글자 높이가 튄다.
    // - **JetBrains Mono** — 숫자·포지션 약어·클럽 코드·날짜·파일 크기.
    // - **Archivo** — 워드마크 전용(`Brand.swift`). 본문에는 쓰지 않는다.
    //
    // 셋 다 가변 폰트라 굵기는 축으로 따라온다.
    enum F {
        private static let sansFamily = "Pretendard Variable"
        private static let monoFamily = "JetBrains Mono"
        /// 워드마크 전용 라틴 얼굴.
        static let displayFamily = "Archivo"

        static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
            // 숫자를 표에서 열로 세우는 것이 이 디자인의 핵심 규칙이라, 본문에도 tnum을 건다.
            .custom(sansFamily, fixedSize: size).weight(weight).monospacedDigit()
        }
        /// 숫자·코드·포지션 약어·파일명 — 디자인이 모노를 요구하는 모든 자리.
        static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
            .custom(monoFamily, fixedSize: size).weight(weight)
        }
        /// 워드마크. 본문 얼굴과 섞지 않으려고 따로 낸다.
        static func display(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
            .custom(displayFamily, fixedSize: size).weight(weight)
        }

        static let screenTitle = sans(26, .semibold)
        static let sectionTitle = sans(17, .semibold)
        static let cardTitle = sans(16, .semibold)
        static let body = sans(14)
        static let meta = sans(12)
        static let caption = sans(13)
        /// 11px 대문자 라벨. `.tracking(0.06 * 11)`과 함께 쓴다.
        static let label = sans(11)
    }

    // ── 간격 · 반경 ─────────────────────────────────────────────────────────
    enum S {
        static let cardPadding: CGFloat = 20
        static let screenH: CGFloat = 24
        static let screenV: CGFloat = 22
        static let gap: CGFloat = 20
    }

    enum R {
        static let pill: CGFloat = 4
        static let chip: CGFloat = 6
        static let button: CGFloat = 8
        static let input: CGFloat = 9
        static let tile: CGFloat = 10
        static let card: CGFloat = 12
    }
}

/// 앱을 밝게 그릴지 어둡게 그릴지.
///
/// 기본은 시스템이다. macOS는 이미 해질 무렵에 스스로 바꿔 주고, 대부분의 사람은 앱마다
/// 다시 고르고 싶어 하지 않는다. 그래도 셋을 두는 것은 **시스템만 따르면 한쪽을 시험할 수
/// 없기 때문**이다 — 어두운 면은 밝은 면과 같은 화면을 다시 그린 것이라, 눈으로 나란히
/// 보지 않으면 어디가 깨졌는지 알 수 없다.
enum Appearance: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }

    var koreanName: String {
        switch self {
        case .system: "시스템"
        case .light: "밝게"
        case .dark: "어둡게"
        }
    }

    /// `nil`이면 시스템을 따른다 — `NSApplication.appearance`에 `nil`을 넣는 것이
    /// "정하지 않음"이다.
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    private static let key = "appearance"

    /// 지난번에 골라 둔 것. 앱이 뜨자마자 창보다 먼저 읽어야 해서 모델 밖에 둔다.
    static var saved: Appearance {
        get { Appearance(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    /// 앱 전체에 건다.
    ///
    /// SwiftUI의 `.preferredColorScheme`이 아니라 이쪽인 이유는 창이 둘이기 때문이다 —
    /// 설정은 별도 씬이라 본 창에 건 수식어가 닿지 않는다. 앱 외양을 바꾸면 두 창과
    /// 그 위에 뜨는 시트·팝오버까지 한 번에 따라온다.
    func apply() {
        NSApplication.shared.appearance = nsAppearance
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }

    /// 밝은 면과 어두운 면의 값을 한 쌍으로 묶는다.
    ///
    /// SwiftUI의 `Color`는 값 하나로 굳어 버려서 테마를 따라가지 못한다. 그래서 `NSColor`의
    /// 동적 제공자로 만들어 감싼다 — **그리는 순간의 외양으로 풀린다.** 덕분에 뷰는 예전처럼
    /// `FM.C.ink`라고만 쓰면 되고, 화면 코드에는 테마 분기가 한 줄도 없다.
    ///
    /// `@Environment(\.colorScheme)`으로 갈랐다면 색을 쓰는 자리마다 환경을 읽어야 하고,
    /// `.shadow(color:)`나 `Card(surface:)`처럼 `Color`를 값으로 받는 자리에서는 그마저 안 된다.
    ///
    /// 알파를 따로 받는 이유는 그림자와 막(`scrim`) 때문이다. 그쪽은 색만이 아니라 **진하기도**
    /// 테마마다 달라야 해서, 나중에 `.opacity()`를 거는 것으로는 표현할 수 없다.
    init(light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(hex: dark, alpha: darkAlpha)
                : NSColor(hex: light, alpha: lightAlpha)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(srgbRed: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

// ── 재사용 조각 ─────────────────────────────────────────────────────────────

extension Text {
    /// `**강조**`가 들어 있는 본문을 그린다.
    ///
    /// `Text`는 **문자열 리터럴일 때만** 마크다운을 읽는다. 리터럴은 `LocalizedStringKey`로
    /// 가지만, 변수로 넘기거나 `+`로 이어 붙인 것은 `String` 오버로드로 가서 별표가 글자
    /// 그대로 찍힌다. AI 리포트의 판단 근거가 실제로 그랬다 — 긴 문단이라 `+`로 이어
    /// 붙였을 뿐인데 화면에는 `**전부**`가 그대로 나왔다. 리터럴이던 두 자리(선수 상세·
    /// 스냅샷)는 멀쩡해서 더 눈에 안 띄었다.
    ///
    /// **모델이 쓴 글에도 이게 필요하다.** 조언자는 시키지 않아도 마크다운을 섞어 보낸다.
    ///
    /// 인라인 문법만 읽고 여백은 그대로 둔다. 본문 한 문단을 그리는 자리라 제목·목록·
    /// 인용을 해석해 봐야 이 디자인에는 얹을 자리가 없다.
    init(markdown: String) {
        let parsed = try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        self.init(parsed ?? AttributedString(markdown))
    }
}

/// 여러 화면이 같이 쓰는 문장.
///
/// **같은 개념을 화면마다 새로 쓰면 조금씩 갈린다.** 나이를 먹인 점수를 설명하는 문장이
/// 세 화면에 세 판본으로 있었고(「추정입니다」·「값입니다」·「정확한 예언이 아닙니다」),
/// 그중 하나는 「예언」이라는 과한 낱말까지 끌어왔다. 낱말표(`DESIGN.md` §2)와 같은 이유로
/// 문장도 한 자리에 둔다.
enum FMCopy {
    /// 나이를 먹여 만든 값에 붙는 단서.
    static let agedEstimate =
        "나이를 먹인 역할 점수와 그 나이·포지션의 평균 잔여 커리어를 함께 본 추정입니다. "
        + "한 시점의 자료로 만든 값입니다."
}

/// 디자인의 대문자 라벨 — 11px, 자간 0.06em, 대문자.
struct UppercaseLabel: View {
    let text: String
    var color: Color = FM.C.inkGhost
    var body: some View {
        Text(text.uppercased())
            .font(FM.F.label)
            .tracking(0.66)
            .foregroundStyle(color)
    }
}

/// 칩을 줄 끝에서 접어 흘려 놓는다.
///
/// `LazyVGrid(.adaptive:)`로는 안 된다 — 격자는 모든 칸을 같은 폭으로 만들어서, 글자
/// 길이가 제각각인 역할 이름("앵커"와 "딥라잉 플레이메이커")을 넣으면 짧은 칩 옆에
/// 빈 공간이 길게 남는다.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > limit {
                x = 0
                y += line + lineSpacing
                line = 0
            }
            x += size.width + spacing
            line = max(line, size.height)
        }
        return CGSize(width: limit.isFinite ? limit : x, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += line + lineSpacing
                line = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}

/// 상태 pill. 디자인의 4종 팔레트를 그대로 쓴다.
struct StatusPill: View {
    enum Tone { case ok, warn, danger, neutral }
    let text: String
    var tone: Tone = .ok

    private var colors: (Color, Color) {
        switch tone {
        case .ok: (FM.C.accent, FM.C.accentSoft)
        case .warn: (FM.C.warn, FM.C.warnBG)
        case .danger: (FM.C.danger, FM.C.dangerBG)
        case .neutral: (FM.C.inkGhost, FM.C.neutralTag)
        }
    }

    var body: some View {
        Text(text)
            .font(FM.F.sans(12, .semibold))
            .foregroundStyle(colors.0)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(colors.1, in: RoundedRectangle(cornerRadius: 5))
            .fixedSize()
    }
}

/// 강조색으로 꽉 채운 기본 버튼.
///
/// 원래 이 세 자리(`ReportView`·`RootView`·`SnapshotsView`)는 `.borderedProminent`에
/// `.tint(FM.C.accent)`를 걸어 시스템에 맡겨 뒀다. 어두운 테마에서 그게 깨진다 —
/// 강조색이 밝은 민트로 뒤집히는데 시스템은 라벨을 흰색으로 그리고, 우리는 그 라벨 색을
/// 잡을 수 없다. 밝은 면 위의 흰 글자가 된다.
///
/// 그래서 직접 그린다. 이 앱이 `Toggle`·`Picker`를 직접 그리는 것과 같은 이유이고,
/// 이제 시스템이 색을 정하는 컨트롤은 앱에 남아 있지 않다.
struct FMButton: View {
    let title: String
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FM.F.sans(13, .semibold))
                .foregroundStyle(FM.C.onSolid)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(hovering ? FM.C.accentHover : FM.C.accent,
                            in: RoundedRectangle(cornerRadius: FM.R.button))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // 비활성은 투명도로만 말한다. 회색으로 칠하면 테마마다 다른 회색이 필요해진다.
        .opacity(enabled ? 1 : 0.45)
        .onHover { hovering = $0 && enabled }
    }
}

/// 진행 막대. 디자인은 높이별로 5·6·7·8px을 쓰고 반경은 항상 절반이다.
struct Bar: View {
    let value: Double            // 0...1
    var height: CGFloat = 5
    var fill: Color = FM.C.accent
    var track: Color = FM.C.dividerStrong

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: height)
    }
}

/// 흰 카드 — 디자인의 기본 표면. 어두운 면(등록 상황 카드)은 `surface`·`border`를 바꿔 쓴다.
/// 표면은 여기서 불투명하게 칠하므로 **바깥에서 `.background`를 걸면 가려진다.**
struct Card<Content: View>: View {
    var padding: CGFloat = FM.S.cardPadding
    var surface: Color = FM.C.surface
    var border: Color = FM.C.border
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(surface)
            .overlay(RoundedRectangle(cornerRadius: FM.R.card).stroke(border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
    }
}
