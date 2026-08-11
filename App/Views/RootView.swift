import SwiftUI
import FMScoutKit

struct RootView: View {
    @Bindable var model: AppModel
    @State private var section: Region = .dashboard
    @State private var question = ""

    var body: some View {
        // 셸은 1b 하나뿐이다. 사이드바 워크스페이스(1a)와 둘 사이 토글, 저장된 셸 선호는
        // 디자인에서 폐기됐다 — 고를 수 있게 남겨 두면 두 벌을 나란히 유지해야 하고,
        // 실제로 1a에서만 손보다가 1b의 탭이 한동안 죽어 있던 적이 있다.
        Group {
            if model.snapshot == nil {
                EmptyStateView(model: model)
            } else {
                CommandLayout(model: model, section: $section, question: $question)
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
                // 시트도 팝오버와 같다 — 바탕을 직접 칠하지 않으면 시스템 재질이 비쳐서
                // 밝은 팔레트의 강조색이 어두운 바탕 위에 얹힌다.
                .background(FM.C.surface)
                Divider().overlay(FM.C.border)
                PlayerDetailView(model: model, player: box.player)
            }
            .frame(width: 1080, height: 760)
            // **이 시트는 Esc로 닫히지 않는다.** `.keyboardShortcut(.cancelAction)`,
            // 이스케이프 키 직접 등록, `.onExitCommand` 셋 다 아무 일도 하지 않았다
            // (2026-08-11 실측). 그래서 나가는 길은 위의 `닫기` 하나뿐이고,
            // 그 버튼이 잘 보여야 하는 이유이기도 하다 — 배경을 직접 칠해 둔 것이 그 때문이다.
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
    let section: Region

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
            FM26에서 세이브를 불러온 뒤 아래를 누르면 읽어 옵니다.
            한 번 읽어 두면 게임을 꺼도 계속 볼 수 있습니다.
            """)
            .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Button("게임에서 새로 읽기") { Task { await model.readFromGame() } }
                .buttonStyle(.borderedProminent).tint(FM.C.accent)
                .disabled(model.isReadingFromGame)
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
