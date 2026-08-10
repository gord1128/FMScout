import SwiftUI
import FMScoutKit

struct RootView: View {
    @Bindable var model: AppModel
    @State private var section: Sidebar.Section = .dashboard
    @State private var question = ""
    /// 1a(사이드바)와 1b(AI 우선) 중 무엇으로 볼지.
    ///
    /// **기본은 1b.** 표를 안 보고 대화로 스쿼드를 꾸리는 것이 이 앱의 원래 목표이고,
    /// 조언자가 실제로 답하게 된 지금은 질의창이 첫 화면 한가운데 있는 편이 맞다.
    /// 둘 다 남겨 두고 토글은 그대로 둔다 — 디자인이 고르라고 남긴 결정이라 되돌릴 수 있어야 한다.
    @AppStorage("layout") private var commandLayout = true

    var body: some View {
        Group {
            if model.snapshot == nil {
                EmptyStateView(model: model)
            } else if commandLayout {
                // 토글은 CommandLayout이 상단 바 안에 그린다. 오버레이로 얹으면
                // 우상단 클럽 상태 칩 위에 겹쳐 앉는다.
                CommandLayout(model: model, section: $section, question: $question,
                              commandLayout: $commandLayout)
            } else {
                sidebarLayout
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // 어느 화면에서 이름을 누르든 상세가 열린다.
        .sheet(item: Binding(get: { model.selectedPlayer.map(PlayerBox.init) },
                             set: { model.selectedPlayer = $0?.player })) { box in
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("닫기") { model.selectedPlayer = nil }
                        .buttonStyle(.plain).font(FM.F.sans(13, .medium))
                        .foregroundStyle(FM.C.accent).padding(14)
                }
                PlayerDetailView(model: model, player: box.player)
            }
            .frame(width: 1080, height: 760)
        }
    }

    private var sidebarLayout: some View {
        HStack(spacing: 0) {
            Sidebar(model: model, section: $section)
            VStack(spacing: 0) {
                header
                Divider().overlay(FM.C.border)
                content
            }
            .background(FM.C.appBG)
        }
    }

    private var layoutToggle: some View {
        Button(commandLayout ? "사이드바 보기" : "AI 우선 보기") { commandLayout.toggle() }
            .buttonStyle(.plain)
            .font(FM.F.sans(12)).foregroundStyle(FM.C.inkFaint)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(FM.C.surface, in: Capsule())
            .overlay(Capsule().stroke(FM.C.border, lineWidth: 1))
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text(section.rawValue)
                .font(FM.F.sectionTitle).foregroundStyle(FM.C.ink).fixedSize()
            AskField(model: model, text: $question) {
                let q = question
                Task { await model.ask(q) }
            }
            .frame(maxWidth: 520)
            Spacer(minLength: 8)
            if model.isLoading { ProgressView().controlSize(.small) }
            if let e = model.loadError {
                Text(e).font(FM.F.meta).foregroundStyle(FM.C.danger).lineLimit(1)
            }
            layoutToggle
            if let s = model.snapshot?.date {
                Text(String(describing: s))
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
            }
        }
        .padding(.horizontal, FM.S.screenH)
        .frame(height: 64)
        .background(FM.C.surface)
    }

    @ViewBuilder private var content: some View {
        if section == .dashboard {
            ScrollView {
                VStack(spacing: FM.S.gap) {
                    if model.askState != .idle { AnswerPanel(model: model) }
                    DashboardBody(model: model)
                }
                .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
            }
            .background(FM.C.appBG)
        } else {
            SectionContent(model: model, section: section)
        }
    }
}

/// 대시보드를 뺀 나머지 구역의 본문.
///
/// 두 셸이 같은 것을 그려야 한다. 사이드바 쪽에만 두었다가 **AI 우선 레이아웃에서는 상단 바
/// 탭이 밑줄만 옮기고 내용은 그대로**인 상태로 한동안 지나갔다 — 1a가 기본일 때는 아무도
/// 그 화면을 보지 않아서 드러나지 않았다.
struct SectionContent: View {
    let model: AppModel
    let section: Sidebar.Section

    var body: some View {
        switch section {
        case .dashboard: DashboardBody(model: model)
        case .search: SearchView(model: model)
        case .report: ReportView(model: model)
        case .shortlist: ShortlistView(model: model)
        case .compare: CompareView(model: model)
        case .tactic: TacticView(model: model)
        case .squad: SquadView(model: model)
        case .transfers: TransferBoardView(model: model)
        case .changes: ChangesView(model: model)
        case .snapshots: SnapshotsView(model: model)
        }
    }
}

/// `sheet(item:)`은 Identifiable을 요구하는데 Player의 id는 UInt32라 그대로 쓸 수 있지만,
/// Optional 바인딩을 만들기 위해 얇게 감싼다.
struct PlayerBox: Identifiable {
    let player: Player
    var id: UInt32 { player.id }
    init(_ player: Player) { self.player = player }
}

/// 데이터가 없을 때. 빈 화면 대신 다음에 할 일을 말한다.
struct EmptyStateView: View {
    let model: AppModel
    var body: some View {
        VStack(spacing: 14) {
            Text("아직 읽어 온 데이터가 없습니다").font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
            Text("""
            게임 실행을 누르면 플러그인이 올라간 채로 FM26이 뜹니다. 세이브를 불러온 뒤
            게임에서 새로 읽기를 누르면 됩니다. 한 번 읽어 두면 게임을 꺼도 계속 볼 수 있습니다.
            """)
            .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if model.isGameUp {
                    Button("게임에서 새로 읽기") { Task { await model.readFromGame() } }
                        .buttonStyle(.borderedProminent).tint(FM.C.accent)
                        .disabled(model.isReadingFromGame)
                } else {
                    Button("게임 실행") { model.launchGame() }
                        .buttonStyle(.borderedProminent).tint(FM.C.accent)
                }
                Button("다시 확인") { model.refresh() }
                    .buttonStyle(.plain)
                    .font(FM.F.sans(13)).foregroundStyle(FM.C.inkFaint)
            }
            if let e = model.loadError {
                Text(e).font(FM.F.caption).foregroundStyle(FM.C.danger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(40).frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FM.C.appBG)
    }
}
