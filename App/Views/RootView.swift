import SwiftUI
import FMScoutKit

struct RootView: View {
    let model: AppModel
    @State private var section: Sidebar.Section = .dashboard
    @State private var question = ""
    @State private var asking = false

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model, section: $section)
            VStack(spacing: 0) {
                header
                Divider().overlay(FM.C.border)
                content
            }
            .background(FM.C.appBG)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text(section.rawValue)
                .font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
                .fixedSize()
            // 디자인 1a의 헤더 검색 필드 자리. 남는 폭을 채운다.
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
        if model.snapshot == nil {
            EmptyStateView(model: model)
        } else {
            switch section {
            case .dashboard:
                // 답이 있으면 대시보드 위에 얹는다. 질문했는데 화면이 그대로면
                // 아무 일도 안 일어난 것처럼 보인다.
                ScrollView {
                    VStack(spacing: FM.S.gap) {
                        if model.askState != .idle { AnswerPanel(model: model) }
                        DashboardBody(model: model)
                    }
                    .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
                }
                .background(FM.C.appBG)
            case .squad: SquadView(model: model)
            case .transfers: TransferBoardView(model: model)
            case .changes: ChangesView(model: model)
            case .snapshots: SnapshotsView(model: model)
            }
        }
    }
}

/// 데이터가 없을 때. 빈 화면 대신 다음에 할 일을 말한다.
struct EmptyStateView: View {
    let model: AppModel
    var body: some View {
        VStack(spacing: 14) {
            Text("아직 읽어 온 데이터가 없습니다").font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
            Text("""
            FM26을 실행해 세이브를 불러온 뒤, FMProbe에 `dump` 명령을 보내면
            이 앱이 그 결과를 읽습니다. 한 번 읽어 두면 게임을 꺼도 계속 볼 수 있습니다.
            """)
            .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Button("다시 확인") { model.refresh() }
                .buttonStyle(.borderedProminent).tint(FM.C.accent)
        }
        .padding(40)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FM.C.appBG)
    }
}
