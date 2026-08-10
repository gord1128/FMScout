import SwiftUI
import FMScoutKit

/// 1a 레이아웃의 232px 사이드바.
///
/// 디자인의 "세이브 파일 카드"는 **연결 상태 카드**로 바꿨다. 이 앱은 파일을 여는 앱이
/// 아니라 실행 중인 게임에 붙는 앱이라, 거기 들어갈 사실이 다르다.
/// 설계에 있던 스카우트 예산은 여전히 없다 — 이적·임금 예산은 읽지만 스카우트 예산은
/// 아직 못 찾았고, 없는 숫자를 자리만 채우려고 지어내지 않는다.
struct Sidebar: View {
    let model: AppModel
    @Binding var section: Section

    enum Section: String, CaseIterable, Identifiable {
        case dashboard = "대시보드"
        case search = "선수 검색"
        case report = "AI 리포트"
        case shortlist = "숏리스트"
        case compare = "선수 비교"
        case tactic = "전술"
        case squad = "선수단"
        case transfers = "이적 계획"
        case changes = "변화"
        case snapshots = "게임 연결"
        var id: String { rawValue }

        /// 1b의 가로 상단 바에 늘 보이는 것들. 사이드바는 열 개를 세로로 다 세울 수 있지만
        /// 가로 바는 그럴 수 없어서, 질문에서 곧장 이어지는 다섯만 남기고 나머지는 더보기로
        /// 내린다. 골라낸 기준은 "무엇을 찾고 계신가요"에 답한 다음 손이 가는 곳이다.
        static let primary: [Section] = [.dashboard, .search, .report, .transfers, .tactic]

        var isPrimary: Bool { Section.primary.contains(self) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            Text("SCOUT//26")
                .font(FM.F.mono(15, .semibold))
                .tracking(0.6)
                .foregroundStyle(FM.C.lime)

            connectionCard

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Section.allCases) { s in
                    navRow(s)
                }
            }

            Spacer(minLength: 0)

            if let budget = model.budget {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().overlay(FM.C.darkLine)
                    UppercaseLabel(text: "예산", color: FM.C.darkMuted)
                        .padding(.top, 10)
                    HStack(alignment: .firstTextBaseline) {
                        Text("이적").font(FM.F.sans(11)).foregroundStyle(FM.C.darkMuted)
                        Spacer()
                        Text(model.money(budget.transfer))
                            .font(FM.F.mono(15)).foregroundStyle(.white)
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text("임금").font(FM.F.sans(11)).foregroundStyle(FM.C.darkMuted)
                        Spacer()
                        Text(model.wage(budget.wage))
                            .font(FM.F.mono(13)).foregroundStyle(FM.C.darkText)
                    }
                }
            }

            if let snapshot = model.snapshot {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().overlay(FM.C.darkLine)
                    UppercaseLabel(text: "데이터베이스", color: FM.C.darkMuted)
                        .padding(.top, 10)
                    Text("\(snapshot.players.count.formatted())명")
                        .font(FM.F.mono(19))
                        .foregroundStyle(.white)
                    Text("클럽 \(Set(snapshot.players.compactMap(\.club)).count.formatted())개")
                        .font(FM.F.sans(11))
                        .foregroundStyle(FM.C.darkMuted)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 22)
        // 폭을 최소·최대 모두로 고정한다. `.frame(width:)` 뒤에 `.frame(maxHeight:)`를
        // 따로 걸면 두 번째 frame이 폭 제안을 다시 받아 옆의 greedy한 본문에게 밀린다.
        .frame(minWidth: 232, maxWidth: 232, maxHeight: .infinity, alignment: .top)
        .background(FM.C.dark)
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                UppercaseLabel(text: "게임 연결", color: FM.C.darkMuted)
                Spacer()
                Button(model.isReadingFromGame ? "읽는 중…" : "새로 읽기") {
                    Task { await model.readFromGame() }
                }
                .buttonStyle(.plain)
                .font(FM.F.sans(11))
                .foregroundStyle(model.isReadingFromGame ? FM.C.darkMuted : FM.C.lime)
                .disabled(model.isReadingFromGame)
            }
            Text(model.snapshot?.me.club ?? "—")
                .font(FM.F.sans(13, .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(model.snapshot?.date.map(String.init(describing:)) ?? "날짜 불명")
                .font(FM.F.mono(11))
                .foregroundStyle(FM.C.darkMuted)
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)
                Text(model.connection.koreanName)
                    .font(FM.F.sans(11))
                    .foregroundStyle(FM.C.darkMuted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: FM.R.input).stroke(FM.C.darkLine, lineWidth: 1))
    }

    private var dotColor: Color {
        switch model.connection {
        case .live: FM.C.lime
        case .offline: FM.C.warn
        case .none: FM.C.neutralBar
        }
    }

    private func navRow(_ s: Section) -> some View {
        let active = section == s
        return Button { section = s } label: {
            HStack {
                Text(s.rawValue)
                    .font(FM.F.sans(14, active ? .semibold : .regular))
                    .foregroundStyle(active ? .white : FM.C.darkInactive)
                Spacer()
                if let n = count(for: s) {
                    Text("\(n)")
                        .font(FM.F.mono(11))
                        .foregroundStyle(Color(hex: 0x7E9488))
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(active ? FM.C.darkRow : .clear,
                        in: RoundedRectangle(cornerRadius: FM.R.button))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 세는 숫자는 실제로 있는 것만 붙인다. 디자인의 "AI 리포트 (3)"처럼
    /// 근거 없는 숫자를 띄우면 사용자가 그걸 믿는다.
    private func count(for s: Section) -> Int? {
        switch s {
        case .squad: model.snapshot?.squad.count
        case .transfers: model.plan?.incoming.count
        case .changes: model.diff.map { $0.improved.count + $0.arrivals.count }
        case .snapshots: model.snapshots.count
        case .shortlist: model.shortlists.reduce(0) { $0 + $1.entries.count }
        case .compare: model.comparing.isEmpty ? nil : model.comparing.count
        case .tactic: model.tactic?.slots.count
        case .dashboard, .search, .report: nil
        }
    }
}
