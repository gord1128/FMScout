import SwiftUI

/// 핸드오프 디자인 토큰을 그대로 옮긴 것.
///
/// 값을 여기 한 번만 적고 뷰는 이름으로만 부른다 — 화면마다 헥스를 흩뿌리면
/// 디자인이 바뀔 때 어디를 고쳐야 하는지 알 수 없게 된다.
///
/// 이 디자인은 라이트 팔레트 하나로 결정돼 있다. 다크 대응은 지금 넣지 않는다.
/// 명세에 없는 색을 지어내는 것보다, 필요할 때 디자인에서 받아오는 편이 낫다.
enum FM {

    // ── 색 ──────────────────────────────────────────────────────────────────
    enum C {
        static let canvas = Color(hex: 0xEDEDE9)
        static let appBG = Color(hex: 0xF6F6F4)
        static let surface = Color(hex: 0xFFFFFF)
        static let sunken = Color(hex: 0xFAFAF8)
        static let rowActive = Color(hex: 0xFAFCFA)

        static let border = Color(hex: 0xE4E3DE)
        static let borderSoft = Color(hex: 0xE9E8E3)
        static let divider = Color(hex: 0xF2F1EC)
        static let dividerStrong = Color(hex: 0xEFEEE9)

        static let ink = Color(hex: 0x191A17)
        static let ink2 = Color(hex: 0x3F413B)
        static let inkMuted = Color(hex: 0x5F6159)
        static let inkFaint = Color(hex: 0x6E7069)
        static let inkGhost = Color(hex: 0x8B8D85)
        static let neutralBar = Color(hex: 0xC9C8C2)
        /// 뜻이 없는 태그·칩·세그먼트 껍데기의 바탕. 상태색과 달리 아무 의미도 싣지 않는다.
        static let neutralTag = Color(hex: 0xF1F1EE)

        static let accent = Color(hex: 0x14653F)
        static let accentHover = Color(hex: 0x0E4A2D)
        static let accentSoft = Color(hex: 0xE7F2EB)
        static let accentBorder = Color(hex: 0xBDE0CB)
        /// 더보기 팝오버·설정창의 연한 초록 바탕. `accentSoft`보다 한 단계 옅다 —
        /// 목록 행처럼 넓은 면을 채우는 자리라 칩과 같은 농도로 칠하면 무거워진다.
        static let tint = Color(hex: 0xF4F9F6)
        static let tintHover = Color(hex: 0xEEF5F1)

        /// 팝오버 테두리. 카드의 `border`보다 진하다 — 카드와 달리 창 위에 떠 있어서
        /// 같은 농도로는 가장자리가 배경에 묻힌다.
        static let popoverBorder = Color(hex: 0xDAD9D3)
        /// 꺼진 토글의 트랙.
        static let switchOff = Color(hex: 0xD9D8D2)

        static let dark = Color(hex: 0x14261D)
        static let darkLine = Color(hex: 0x22392C)
        static let darkText = Color(hex: 0xD8E3DC)
        static let darkMuted = Color(hex: 0x8CA396)
        static let darkInactive = Color(hex: 0xC3D2C9)
        static let darkRow = Color(hex: 0x1E3A2C)
        static let lime = Color(hex: 0xC6F04B)

        static let warn = Color(hex: 0xC77E1E)
        static let warnBG = Color(hex: 0xFDF2E2)
        static let danger = Color(hex: 0xB4432F)
        /// 파괴 버튼을 누르기 직전. `accent`/`accentHover`와 같은 관계다.
        static let dangerHover = Color(hex: 0x963725)
        static let dangerBG = Color(hex: 0xFBEAE6)

        /// 대화상자가 뒤 화면을 덮는 막.
        static let scrim = Color(hex: 0x191A17).opacity(0.32)
        /// 툴팁 바탕. 앱에서 유일하게 어두운 면이라 잉크색을 그대로 쓴다.
        static let tooltipBG = Color(hex: 0x191A17)
        static let tooltipText = Color(hex: 0xF6F6F4)

        /// 전술 화면의 잔디 위에서만 쓰는 색.
        ///
        /// 밝은 표면의 상태색을 그대로 얹으면 초록(`accent`)이 잔디에 묻히고 주황이
        /// 탁해진다. 그래서 같은 뜻(좋음·보통·나쁨)을 어두운 면에서 읽히는 다른 값으로
        /// 한 벌 더 둔다 — 색을 지어낸 것이 아니라 디자인이 표로 두 벌을 준 것이다.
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

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

// ── 재사용 조각 ─────────────────────────────────────────────────────────────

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
