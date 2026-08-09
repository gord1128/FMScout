import SwiftUI
import FMScoutKit

/// 대시보드 — 1a 레이아웃의 본문. 좌: 약점 진단 + 추천 테이블 / 우: 348px 레일.
struct DashboardView: View {
    let model: AppModel
    var body: some View {
        ScrollView {
            DashboardBody(model: model)
                .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }
}

/// 대시보드 본문. 스크롤과 여백을 바깥에 맡겨, 답변 패널 아래에 그대로 얹을 수 있게 한다.
struct DashboardBody: View {
    let model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: FM.S.gap) {
                VStack(spacing: FM.S.gap) {
                    squadGapCard
                    recommendationCard
                }
                VStack(spacing: FM.S.gap) {
                    registrationCard
                    changesCard
                }
                .frame(width: 348)
        }
    }

    // ── 스쿼드 약점 진단 ────────────────────────────────────────────────────

    private var squadGapCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("스쿼드 약점 진단").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    // 디자인의 "최근 12경기 반영"은 뺐다 — 경기 데이터가 없다.
                    // 대신 실제 비교 대상을 적는다. 무엇과 견줬는지가 판정의 절반이다.
                    Text(subtitle).font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                if let reports = model.analysis?.concerns.prefix(4), !reports.isEmpty {
                    // 고정 4열은 창이 좁아지면 타일을 짓눌러 글자가 세로로 접힌다.
                    // 폭에 맞춰 열 수가 줄도록 둔다.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 168), spacing: 12)],
                              spacing: 12) {
                        ForEach(Array(reports), id: \.position) { GapTile(report: $0) }
                    }
                } else {
                    Text("눈에 띄는 약점이 없습니다.")
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                }
            }
        }
    }

    private var subtitle: String {
        guard let snapshot = model.snapshot, let plan = model.plan else { return "" }
        return "1군 \(snapshot.squad.count)명 · \(plan.scope.label) 기준"
    }

    // ── 포지션별 영입 추천 ──────────────────────────────────────────────────

    private var recommendationCard: some View {
        Card(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("영입 후보").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Text("전술 적합도 · 성장 여지 · 등록 가능 여부")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 14)

                TargetTable(targets: model.plan?.incoming ?? [])
            }
        }
    }

    // ── 등록 규정 ───────────────────────────────────────────────────────────

    private var registrationCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("등록 규정").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                if let reg = model.registration {
                    Text(reg.rules.league)
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    Text(reg.summary)
                        .font(FM.F.caption).foregroundStyle(FM.C.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(reg.shortfalls, id: \.self) { s in
                        Text("⚠︎ \(s)").font(FM.F.meta).foregroundStyle(FM.C.warn)
                    }
                } else {
                    Text("이 리그의 규정은 아직 수록돼 있지 않습니다 — 제약 없이 평가합니다.")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // 유럽 대회는 국내 등록과 별개 명단이라 따로 보여 준다.
                if let uefa = model.continentalRegistration {
                    Divider().overlay(FM.C.borderSoft)
                    Text("유럽 대회 A리스트 (출전할 경우)")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    Text(uefa.summary)
                        .font(FM.F.caption).foregroundStyle(FM.C.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(uefa.shortfalls, id: \.self) { s in
                        Text("⚠︎ \(s)").font(FM.F.meta).foregroundStyle(FM.C.warn)
                    }
                }
            }
        }
    }

    // ── 변화 ────────────────────────────────────────────────────────────────

    private var changesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("지난 스냅샷 이후").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                if let d = model.diff {
                    Text("\(d.from.map(String.init(describing:)) ?? "?") → "
                         + "\(d.to.map(String.init(describing:)) ?? "?")"
                         + (d.daysApart.map { " · \($0)일" } ?? ""))
                        .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
                    if d.isEmpty {
                        Text("변화 없음").font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    }
                    ForEach(Array(d.improved.prefix(4).enumerated()), id: \.offset) { _, c in
                        HStack(spacing: 8) {
                            Text(c.player.displayName)
                                .font(FM.F.caption).foregroundStyle(FM.C.ink2)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(String(format: "+%.1f", c.delta))
                                .font(FM.F.mono(13, .semibold)).foregroundStyle(FM.C.accent)
                        }
                    }
                    if !d.arrivals.isEmpty {
                        Text("신규 \(d.arrivals.count)명 — \(d.arrivals.prefix(2).map(\.displayName).joined(separator: ", "))")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    // 스냅샷이 하나뿐일 때 빈 칸을 보여주는 대신 무엇을 하면 되는지 말한다.
                    Text("비교하려면 스냅샷이 둘 이상 필요합니다. 게임을 진행한 뒤 덤프를 다시 뜨면 쌓입니다.")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// 약점 타일 — 포지션 코드 + 심각도 pill + 점수 + 막대 + 설명.
struct GapTile: View {
    let report: PositionReport

    private var tone: StatusPill.Tone {
        switch report.verdict {
        case .missing, .weak: .danger
        case .lagging, .adequateButThin, .strongButThin: .warn
        default: .ok
        }
    }
    private var color: Color {
        switch tone { case .danger: FM.C.danger; case .warn: FM.C.warn; default: FM.C.accent }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(report.position.koreanName)
                    .font(FM.F.mono(12, .semibold)).foregroundStyle(FM.C.inkMuted)
                Spacer(minLength: 0)
                StatusPill(text: report.verdict.koreanName, tone: tone)
            }
            Text(report.starter.map { "\(Int($0.percentile))" } ?? "—")
                .font(FM.F.mono(26, .medium)).foregroundStyle(FM.C.ink).lineLimit(1).fixedSize()
            Bar(value: (report.starter?.percentile ?? 0) / 100, fill: color)
            Text(note)
                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: FM.R.tile).stroke(FM.C.borderSoft, lineWidth: 1))
    }

    private var note: String {
        guard let s = report.starter else { return "소화 가능한 선수가 없습니다" }
        return "최고 \(s.player.displayName) · 깊이 \(report.depth)명"
    }
}

/// 영입 후보 표. 디자인의 컬럼에서 **잠재 능력을 빼고 등록 가능 여부를 넣었다.**
struct TargetTable: View {
    let targets: [TransferPlan.Target]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                UppercaseLabel(text: "#").frame(width: 34, alignment: .leading)
                UppercaseLabel(text: "선수").frame(maxWidth: .infinity, alignment: .leading)
                UppercaseLabel(text: "나이").frame(width: 54, alignment: .leading)
                UppercaseLabel(text: "적합도").frame(width: 66, alignment: .trailing)
                UppercaseLabel(text: "향상").frame(width: 60, alignment: .trailing)
                UppercaseLabel(text: "등록").frame(width: 92, alignment: .trailing)
            }
            .padding(.horizontal, 20).padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(FM.C.dividerStrong).frame(height: 1) }

            if targets.isEmpty {
                Text("지금 보강이 필요한 자리가 없거나, 더 나은 선수를 찾지 못했습니다.")
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }

            ForEach(Array(targets.prefix(6).enumerated()), id: \.offset) { i, t in
                TargetRow(rank: i + 1, target: t)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(FM.C.divider).frame(height: 1)
                    }
            }
        }
    }
}

struct TargetRow: View {
    let rank: Int
    let target: TransferPlan.Target
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            Text("\(rank)")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkGhost)
                .frame(width: 34, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(target.player.displayName)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text(subtitle)
                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(target.age.map { "\($0)세" } ?? "—")
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 54, alignment: .leading)

            Text(String(format: "%.1f", target.score))
                .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                .lineLimit(1).fixedSize()
                .frame(width: 66, alignment: .trailing)

            Text(String(format: "+%.1f", target.improvement))
                .font(FM.F.mono(13)).foregroundStyle(FM.C.accent).lineLimit(1).fixedSize()
                .frame(width: 60, alignment: .trailing)

            HStack {
                Spacer(minLength: 0)
                StatusPill(text: target.canRegister ? "가능" : "불가",
                           tone: target.canRegister ? .ok : .danger)
            }
            .frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .onHover { hovering = $0 }
        .help(helpText)
    }

    private var subtitle: String {
        let club = target.player.club ?? "무소속"
        let covers = target.positions.map(\.koreanName).joined(separator: "·")
        let multi = target.positions.count > 1 ? " · 한 명으로 \(target.positions.count)자리" : ""
        return "\(club) · \(covers)\(multi)"
    }

    /// 등록 판정의 사유는 행에 다 못 넣으므로 툴팁으로 붙인다 —
    /// "왜 불가인지"를 말하지 않으면 판정이 쓸모없다.
    private var helpText: String {
        let reasons = target.registration?.reasons ?? []
        return reasons.isEmpty ? subtitle : reasons.joined(separator: "\n")
    }
}
