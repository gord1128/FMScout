import SwiftUI

// 떠 있는 표면 — 툴팁 · 확인 대화상자.
//
// 핸드오프 `2n-floating-surfaces` 그대로다. 시스템이 그리던 것을 앱 컴포넌트로 바꾼다:
// `.help()`는 커서를 따라다니는 회색 태그를 그리고, `.confirmationDialog()`는 **다크
// 머티리얼로 떠서 라이트 팔레트 앱 위에 검은 판을 올린다.** 파괴색도 시스템 빨강이지
// 우리 `danger`가 아니다.
//
// 셋이 공유하는 규칙: 자기 배경을 직접 칠하고, 꼬리를 그리지 않고, 아이콘을 넣지 않는다.
// 위험은 문장과 버튼 색이 말한다 — 경고 삼각형을 붙이지 않는다.

// ── 확인 대화상자 ───────────────────────────────────────────────────────────

/// 확인이 필요한 동작 하나.
///
/// 문면 규칙은 사양이 정했다: 제목은 **대상 이름 + 동사 질문**, 본문은
/// **부수 효과 → 되돌릴 수 없음 → 안전한 것** 순서. 버튼 라벨은 동사다 — `확인`/`OK`는
/// 무엇이 일어나는지 말해 주지 않는다.
struct FMConfirm: Identifiable {
    let id = UUID()
    let title: String
    let message: Text
    /// 실행 버튼. 동사로 적는다.
    let verb: String
    /// 파괴적인가. 버튼이 빨강이 되고, 접근성 라벨에 대상이 붙는다.
    var destructive = true
    /// 접근성 라벨 — "새 목록 목록 지우기"처럼 대상을 포함한다.
    var accessibilityVerb: String?
    let action: () -> Void

    /// `되돌릴 수 없습니다.`를 문단 안에서 붉게·굵게 세운 본문.
    ///
    /// 그 한마디가 이 창의 요점이라, 나머지 문장과 같은 무게로 흘러가면 읽히지 않는다.
    static func message(_ before: String, _ after: String = "") -> Text {
        var text = Text(before.isEmpty ? "" : before + " ")
        text = text + Text("되돌릴 수 없습니다.")
            .foregroundColor(FM.C.danger).fontWeight(.semibold)
        return after.isEmpty ? text : text + Text(" " + after)
    }
}

/// 화면 하나가 확인창을 띄우는 통로.
///
/// 창(window)마다 하나씩 둔다 — 대화상자는 뒤 화면을 통째로 덮어야 하는데, 화면 조각에
/// 붙이면 상단 바가 막 밖으로 남는다. 설정은 별도 창이라 자기 것을 따로 갖는다.
struct ConfirmPresenter {
    let present: (FMConfirm) -> Void
    func callAsFunction(_ request: FMConfirm) { present(request) }
}

extension EnvironmentValues {
    @Entry var confirm = ConfirmPresenter { _ in }
}

// ── 트리거에 붙는 판 (팝오버) ───────────────────────────────────────────────

/// 트리거 옆에 띄우는 판.
///
/// **트리거에 `.overlay`로 붙이면 잘린다.** 스크롤뷰가 자기 경계에서 자르고, 선수 상세는
/// 시트라 그 경계에서 또 자른다. 그래서 판은 창 맨 위에 그리고, 트리거의 자리를 재서
/// 거기에 맞춘다 — 더보기 팝오버(`2b`)가 쓰는 방식과 같다.
struct AnchoredPanel: Identifiable {
    let id: UUID
    /// 창 좌표계에서의 트리거 자리.
    let anchor: CGRect
    let width: CGFloat
    /// 트리거에 **가까운 쪽** 모서리를 맞춘다. 꼬리를 그리지 않는 대신 이것이 관계를 말한다.
    let align: HorizontalAlignment
    let content: () -> AnyView
}

struct PanelPresenter {
    let show: (AnchoredPanel) -> Void
    let hide: () -> Void
}

extension EnvironmentValues {
    @Entry var panel = PanelPresenter(show: { _ in }, hide: {})
    /// 지금 열려 있는 판. 트리거가 자기 것인지 알아보는 데 쓴다.
    @Entry var openPanelID: UUID?
}

enum FMFloating {
    /// 판의 자리를 재는 좌표계. 호스트마다 하나씩 있고, 트리거는 가장 가까운 것을 쓴다 —
    /// 시트 안의 트리거는 시트의 호스트에, 본문의 트리거는 창의 호스트에 붙는다.
    static let space = "fmFloating"
    /// 창 가장자리에서 이만큼은 띄운다.
    static let margin: CGFloat = 16
    /// 트리거와 판 사이.
    static let gap: CGFloat = 8
}

extension View {
    /// 이 창(또는 시트)의 떠 있는 표면 자리. 가장 바깥 뷰에 한 번만 붙인다.
    ///
    /// 시트에도 따로 붙여야 한다. 시트는 자기 뒤의 것을 덮으므로, 창에 붙인 호스트가 그린
    /// 판은 시트 **뒤에** 깔린다.
    func fmFloatingHost() -> some View { modifier(FloatingHost()) }
}

private struct FloatingHost: ViewModifier {
    @State private var request: FMConfirm?
    @State private var panel: AnchoredPanel?

    func body(content: Content) -> some View {
        content
            .environment(\.confirm, ConfirmPresenter { request = $0 })
            .environment(\.panel, PanelPresenter(show: { panel = $0 }, hide: { panel = nil }))
            .environment(\.openPanelID, panel?.id)
            .coordinateSpace(.named(FMFloating.space))
            .overlay { panelLayer }
            .overlay {
                if let request {
                    DialogSurface(request: request) { self.request = nil }
                }
            }
            // 창이 뒤로 물러나도 확인창은 **닫지 않는다.** 결정을 잃어버리게 하지 않는다.
            .animation(.easeOut(duration: 0.12), value: request?.id)
    }

    @ViewBuilder
    private var panelLayer: some View {
        if let panel {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    // 바깥을 누르면 닫힌다.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { self.panel = nil }
                    panel.content()
                        .frame(width: panel.width)
                        // 판은 창 크기를 제안받는 자리에 뜬다. 안에 세로로 늘어나는 것이
                        // 하나라도 있으면 판이 창 높이만큼 자라므로, 제 키만큼만 쓰게 못박는다.
                        .fixedSize(horizontal: false, vertical: true)
                        .offset(x: x(for: panel, in: geo.size),
                                y: panel.anchor.maxY + FMFloating.gap)
                }
                // 확인창이 뜨면 판은 물러난다. 둘이 겹쳐 뜰 일은 없다.
                .onChange(of: request?.id) { if request != nil { self.panel = nil } }
            }
            .onExitCommand { self.panel = nil }
        }
    }

    /// 가까운 쪽 모서리에 맞추되, 창 밖으로 나가면 여백을 확보하도록 밀어 넣는다.
    /// **위로 뒤집지는 않는다** — 트리거 아래는 늘 자리가 있다는 것이 이 배치의 전제다.
    private func x(for panel: AnchoredPanel, in size: CGSize) -> CGFloat {
        let ideal = panel.align == .trailing
            ? panel.anchor.maxX - panel.width
            : panel.anchor.minX
        let limit = max(FMFloating.margin, size.width - panel.width - FMFloating.margin)
        return min(max(FMFloating.margin, ideal), limit)
    }
}

private struct DialogSurface: View {
    let request: FMConfirm
    let dismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // 막을 누르면 취소된다. 뒤 화면은 눌리지 않는다.
                FM.C.scrim
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismiss)
                    .opacity(shown ? 1 : 0)

                sheet
                    .frame(width: 420)
                    // 완전 가운데보다 살짝 위. 눈이 먼저 닿는 자리다.
                    .position(x: geo.size.width / 2, y: 0)
                    .offset(y: geo.size.height * 0.38)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown || reduceMotion ? 0 : 8)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { shown = true; return }
            withAnimation(.timingCurve(0.22, 0.7, 0.2, 1, duration: 0.14)) { shown = true }
        }
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(request.title)
                    .font(FM.F.sans(16, .semibold)).foregroundStyle(FM.C.ink)
                    .lineSpacing(16 * 0.45)
                    .fixedSize(horizontal: false, vertical: true)
                request.message
                    .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                    .lineSpacing(13 * 0.72)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 26).padding(.top, 24).padding(.bottom, 20)

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                // **처음 포커스는 취소다.** 열자마자 Return을 눌러도 아무것도 사라지지
                // 않아야 한다. Esc도 같은 곳으로 간다.
                DialogButton(title: "취소", kind: .secondary, action: dismiss)
                    .keyboardShortcut(.cancelAction)
                    .keyboardShortcut(.defaultAction)
                DialogButton(title: request.verb,
                             kind: request.destructive ? .destructive : .proceed) {
                    request.action()
                    dismiss()
                }
                .accessibilityLabel(request.accessibilityVerb ?? request.verb)
            }
            .padding(.horizontal, 26).padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(FM.C.sunken)
            .overlay(alignment: .top) { Rectangle().fill(FM.C.divider).frame(height: 1) }
        }
        .background(FM.C.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FM.C.popoverBorder, lineWidth: 1))
        .shadow(color: FM.C.shadowDialog, radius: 30, y: 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

private struct DialogButton: View {
    enum Kind { case secondary, destructive, proceed }
    let title: String
    let kind: Kind
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FM.F.sans(13, .semibold))
                .foregroundStyle(kind == .secondary ? FM.C.ink2 : FM.C.onSolid)
                .padding(.horizontal, 18).padding(.vertical, 8)
                .background(fill, in: RoundedRectangle(cornerRadius: FM.R.button))
                .overlay {
                    if kind == .secondary {
                        RoundedRectangle(cornerRadius: FM.R.button)
                            .stroke(FM.C.popoverBorder, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    private var fill: Color {
        switch kind {
        case .secondary:   hovering ? FM.C.divider : FM.C.surface
        case .destructive: hovering ? FM.C.dangerHover : FM.C.danger
        case .proceed:     hovering ? FM.C.accentHover : FM.C.accent
        }
    }
}

// ── 툴팁 ────────────────────────────────────────────────────────────────────

extension View {
    /// 아이콘 전용 버튼의 이름표.
    ///
    /// **라벨이 이미 보이는 요소에는 붙이지 않는다.** 그리고 툴팁에만 있는 정보를 만들지
    /// 않는다 — 툴팁은 아이콘의 이름을 말할 뿐이다. 문장이 필요하면 그것은 툴팁이 아니라
    /// 빈 상태 문구나 부제로 갈 내용이다.
    ///
    /// **정밀도는 예외다.** 화면에 이미 있는 값을 더 정확히 말하는 것은 「툴팁에만 있는
    /// 정보」가 아니다. 스탯 표의 칸이 그 자리다 — 백분위는 트랙으로 이미 보이고, 툴팁은
    /// 그 모양에 숫자를 붙일 뿐이다. 숫자를 상시로 두면 기각된 「숫자 둘」 디자인으로
    /// 되돌아간다(어느 쪽이 순위를 정하는지 안 보인다). 대신 **음성에는 늘 실어** 보내는
    /// 것을 잊지 않는다 — hover 가 없는 입력에서 정밀도가 통째로 사라지면 그건 예외가
    /// 아니라 위반이다.
    ///
    /// 접근성 이름은 따로 붙는다. 툴팁은 눈으로 보는 보조일 뿐이라, 이것만 두면
    /// VoiceOver 사용자에게 그 버튼은 이름이 없다.
    func fmTooltip(_ text: String) -> some View {
        modifier(Tooltip(text: text)).accessibilityLabel(text)
    }
}

private struct Tooltip: ViewModifier {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                hovering = inside
                guard inside else { shown = false; return }
                // 스쳐 지나가는 커서마다 뜨면 화면이 깜빡인다. 머무를 때만 뜬다.
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    if hovering { shown = true }
                }
            }
            .overlay(alignment: .top) {
                if shown {
                    Text(text)
                        .font(FM.F.sans(12, .medium))
                        .foregroundStyle(FM.C.tooltipText)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(FM.C.tooltipBG,
                                    in: RoundedRectangle(cornerRadius: FM.R.chip))
                        .shadow(color: FM.C.shadowTooltip, radius: 8, y: 6)
                        // 트리거 **아래** 8px. 커서를 따라다니지 않는다.
                        .alignmentGuide(.top) { $0[.bottom] + 8 }
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: shown)
            .zIndex(shown ? 1 : 0)
    }
}
