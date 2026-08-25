import SwiftUI
import FMScoutKit

/// 1b — AI 우선 커맨드 레이아웃.
///
/// 60px 상단 바 + 가운데 840px 질의창 + 세 장 카드. 조언자가 실제로 답을 하게 된 뒤에야
/// 이 배치가 뜻이 있다 — 동작하지 않는 입력창을 화면 한가운데 두면 그건 가구다.
/// 키가 없으면 질의창 대신 그 사실을 적는다.
struct CommandLayout: View {
    let model: AppModel
    @Binding var section: Region
    @Binding var question: String
    @State private var showingMore = false
    /// ⌘F 로 왔을 때 입력칸에 초점을 준다. 화면만 열고 손이 갈 곳을 안 주면 반쪽이다.
    @State private var focusSearch = false
    /// 더보기 버튼의 왼쪽 모서리. 팝오버가 여기에 맞춰 열린다.
    @State private var triggerX: CGFloat = 0
    @Environment(\.controlActiveState) private var windowActive
    @Environment(\.openSettings) private var openSettings

    private static let shell = "shell"

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(FM.C.border)
            // 대시보드도 다른 구역과 똑같이 여기로 내려보낸다. 예전에는 대시보드만 이 셸이
            // 직접 그리는 특례였고, 그래서 화면을 그리는 길이 두 벌이었다 — 한쪽만 손보다가
            // 상단 탭이 밑줄만 옮기고 본문은 그대로인 기간이 실제로 있었다. 길은 하나여야 한다.
            // **화면 하나가 상단 바를 지울 수 없게 한다.** `VStack`은 자식들이 요구하는
            // 최소 높이의 합이 창보다 크면 넘치고, 그 넘침은 위아래로 갈린다 — 상단 바가
            // 창 위로 밀려 통째로 사라진다. AI 리포트에서 실제로 그랬다(오른쪽 레일이
            // 요구하는 높이가 창 높이보다 컸다). `GeometryReader`는 제안받은 크기를 그대로
            // 차지하므로 본문이 아무리 커도 셸은 넘치지 않고, 넘치면 본문 안에서 잘린다.
            GeometryReader { geo in
                SectionContent(model: model, section: section, question: $question,
                               focusSearch: $focusSearch)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
            }
        }
        .coordinateSpace(.named(Self.shell))
        // **더보기 팝오버는 방향키까지 갖췄는데 정작 상단 다섯이 마우스 전용이었다.**
        // 하루에 수십 번 오가는 자리다. 눈에 보이지 않는 단추로 두되 단축키만 단다.
        .background {
            ForEach(Array(Region.primary.enumerated()), id: \.element) { i, r in
                Button("") { section = r }
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .hidden()
            }
            // 이름으로 찾는 것이 이 앱에서 가장 잦은 동작이다.
            Button("") { section = .search; focusSearch = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
        // 팝오버는 오버레이로 얹는다. `ZStack`에 넣으면 본문의 크기 계산에 끼어든다.
        .overlay(alignment: .topLeading) { morePopover }
        // 창이 뒤로 물러나면 닫는다.
        .onChange(of: windowActive) { if windowActive != .key { showingMore = false } }
    }

    @ViewBuilder
    private var morePopover: some View {
        if showingMore {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    // 바깥 클릭으로 닫는다.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { showingMore = false }
                    MoreNavPopover(
                        model: model,
                        section: section,
                        select: { section = $0; showingMore = false },
                        close: { showingMore = false },
                        openSettings: { openSettings() })
                    // 트리거 왼쪽 모서리에 맞추고, 오른쪽으로 넘치면 여백 16px을 확보하도록
                    // 왼쪽으로 밀어낸다. 위로 뒤집지는 않는다 — 상단 바 아래는 늘 비어 있다.
                    .offset(x: min(max(16, triggerX), max(16, geo.size.width - 344 - 16)),
                            y: 60 + 12)
                }
                // 창 폭이 바뀌면 닫는다. 트리거가 움직인 뒤의 위치는 다시 재야 한다.
                .onChange(of: geo.size.width) { showingMore = false }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 28) {
            BrandLockup()
            ForEach(Region.primary) { s in tab(s) }
            overflow
            Spacer()
            HStack(spacing: 9) {
                Circle().fill(model.connection == .live ? FM.C.accent : FM.C.neutralBar)
                    .frame(width: 6, height: 6)
                Text(model.snapshot?.me.club ?? "—")
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                Text(model.snapshot?.date.map(String.init(describing:)) ?? "")
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                .stroke(FM.C.border, lineWidth: 1))
        }
        .padding(.horizontal, 28)
        .frame(height: 60)
        .background(FM.C.surface)
    }

    private func tab(_ s: Region) -> some View {
        Button { section = s } label: {
            Text(s.rawValue)
                .font(FM.F.sans(14, section == s ? .semibold : .regular))
                .foregroundStyle(section == s ? FM.C.ink : FM.C.inkFaint)
                .padding(.vertical, 19)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(section == s ? FM.C.accent : .clear)
                        .frame(height: 2)
                }
        }
        .buttonStyle(.plain)
    }

    /// 상단 바에 자리가 없는 나머지 화면들. 본체는 `MoreNav.swift`.
    ///
    /// 지금 보고 있는 화면이 이 안에 있으면 버튼이 그 이름을 달고 선택된 것으로 보인다 —
    /// 그러지 않으면 선수단을 열어 놓고도 상단 바 어디에도 표시가 없어, 자기가 어디에
    /// 있는지 알 수 없게 된다.
    private var overflow: some View {
        MoreNavTrigger(here: section.isPrimary ? nil : section,
                       isOpen: showingMore) {
            showingMore.toggle()
        }
        // 팝오버를 트리거 왼쪽 모서리에 맞추려면 그 위치를 알아야 한다.
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named(Self.shell)).minX
        } action: { triggerX = $0 }
    }

}
