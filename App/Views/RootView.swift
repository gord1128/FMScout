import SwiftUI
import FMScoutKit

struct RootView: View {
    @Bindable var model: AppModel
    @State private var section: Region = .dashboard
    @State private var question = ""
    /// 창의 크기. **시트를 여기에 묶는다** — 시트는 창을 볼 수 없어서, 창이 재서
    /// 알려 주지 않으면 자기 이상 크기를 그대로 쓴다.
    @State private var windowSize: CGSize = .zero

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
        .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
        // 구역을 아는 것은 여기뿐이다. 화면 안에서 다른 구역으로 건너갈 길을 열어 둔다.
        .environment(\.goToRegion, RegionRouter { section = $0 })
        // 확인창은 창을 통째로 덮어야 한다 — 화면 조각에 붙이면 상단 바가 막 밖에 남는다.
        // 설정은 별도 창이라 자기 것을 따로 갖는다.
        .fmFloatingHost()
        // 어느 화면에서 이름을 누르든 상세가 열린다.
        .sheet(item: Binding(get: { model.selectedPlayer.map(PlayerBox.init) },
                             set: { model.selectedPlayer = $0?.player })) { box in
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("닫기") { model.selectedPlayer = nil }
                        .buttonStyle(.plain).font(FM.F.sans(13, .medium))
                        .foregroundStyle(FM.C.accent).padding(14)
                        // Esc로도 닫힌다.
                        .keyboardShortcut(.cancelAction)
                }
                // 시트도 팝오버와 같다 — 바탕을 직접 칠하지 않으면 시스템 재질이 비쳐서
                // 밝은 팔레트의 강조색이 어두운 바탕 위에 얹힌다.
                .background(FM.C.surface)
                Divider().overlay(FM.C.border)
                PlayerDetailView(model: model, player: box.player)
            }
            // **창보다 큰 시트를 두지 않는다.** 1080×760은 최소 창(1100×700)의 내용
            // 높이보다 60pt 높아서, 창을 줄여 둔 상태에서 열면 아래가 화면 밖에 남는다 —
            // 안이 스크롤되어도 잘린 것은 뷰포트라 그 부분에 닿을 수가 없다.
            //
            // 유연한 프레임(`idealHeight`)으로는 안 된다. 시트는 자기 이상 크기를 그대로
            // 쓰므로 창을 재서 **그 안에 묶어** 줘야 한다.
            .frame(width: sheetSize.width, height: sheetSize.height)
            // 시트는 뒤의 것을 덮으므로 창의 호스트가 그린 판은 여기 가려진다.
            // 시트 안에서 뜨는 팝오버는 시트가 직접 들고 있어야 잘리지 않는다.
            .fmFloatingHost()
        }
    }

    /// 시트가 쓸 크기. 설계 크기(1080×760)를 넘지 않고, 창보다 크지도 않다.
    /// 창을 아직 못 쟀으면 설계 크기를 쓴다 — 첫 프레임에 찌그러져 보이지 않게.
    private var sheetSize: CGSize {
        guard windowSize.width > 0, windowSize.height > 0 else {
            return CGSize(width: 1080, height: 760)
        }
        return CGSize(width: min(1080, max(720, windowSize.width - 20)),
                      height: min(760, max(520, windowSize.height - 20)))
    }
}

/// 구역 열 개의 본문. **대시보드도 여기를 지난다.**
///
/// 예전에는 대시보드만 셸이 직접 그리는 특례였다. 화면을 그리는 길이 두 벌이 되면 한쪽만
/// 손보게 되고, 실제로 상단 탭이 밑줄만 옮기고 본문은 그대로인 기간이 있었다.
/// 특례를 없애 길을 하나로 둔다 — 새 구역을 더할 때 고칠 자리도 여기 하나다.
struct SectionContent: View {
    let model: AppModel
    let section: Region
    @Binding var question: String
    /// ⌘F 가 켜 두는 깃발. 검색 화면이 받아서 입력칸에 초점을 주고 되돌린다.
    @Binding var focusSearch: Bool

    var body: some View {
        switch section {
        case .dashboard: DashboardBody(model: model, question: $question)
        case .search: SearchView(model: model, focusRequest: $focusSearch)
        case .report: ReportView(model: model)
        case .shortlist: ShortlistView(model: model)
        case .compare: CompareView(model: model)
        case .tactic: TacticView(model: model)
        case .squad: SquadView(model: model)
        case .stats: StatsView(model: model)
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
///
/// 보관본을 읽는 동안에도 여기가 뜬다. 그때 "데이터가 없다"고 적으면 거짓말이 되므로 —
/// 있는데 아직 못 읽었을 뿐이다 — 읽는 중에는 읽는 중이라고 말한다.
struct EmptyStateView: View {
    let model: AppModel
    var body: some View {
        VStack(spacing: 14) {
            if model.isLoading {
                ProgressView().controlSize(.small)
                Text("스냅샷을 읽는 중…").font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
                Text("선수 6만 명이 넘는 세이브라 몇 초 걸립니다.")
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            } else {
                Text("아직 읽어 온 데이터가 없습니다")
                    .font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
                Text("""
                FM26에서 세이브를 불러온 뒤 아래를 누르면 읽어 옵니다.
                한 번 읽어 두면 게임을 꺼도 계속 볼 수 있습니다.
                """)
                .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                FMButton(title: "게임에서 읽기") { Task { await model.readFromGame() } }
                    .disabled(model.isReadingFromGame)
                if let e = model.loadError {
                    Text(e).font(FM.F.caption).foregroundStyle(FM.C.danger)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(40).frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FM.C.appBG)
    }
}
