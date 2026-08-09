import SwiftUI
import FMScoutKit

/// 이적 계획 — 유지 / 재계약 / 로테이션 / 정리.
struct TransferBoardView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                if let plan = model.plan {
                    if plan.needsOutgoingBeforeIncoming {
                        Card {
                            Text("등록 정원이 찼습니다 — 영입하려면 먼저 자리를 비워야 합니다.")
                                .font(FM.F.body).foregroundStyle(FM.C.warn)
                        }
                    }
                    ForEach(TransferPlan.Verdict.allCases, id: \.self) { v in
                        let group = plan.players(v)
                        if !group.isEmpty { VerdictCard(verdict: v, entries: group) }
                    }
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }
}

struct VerdictCard: View {
    let verdict: TransferPlan.Verdict
    let entries: [TransferPlan.Entry]

    private var tone: StatusPill.Tone {
        switch verdict {
        case .keep: .ok
        case .extend: .warn
        case .fringe: .neutral
        case .sell: .danger
        }
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 9) {
                    StatusPill(text: verdict.koreanName, tone: tone)
                    Text("\(entries.count)명").font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                ForEach(entries, id: \.player.id) { e in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 10) {
                            Text(e.player.displayName)
                                .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                            Text(e.age.map { "\($0)세" } ?? "")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            Text(e.role.koreanName)
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            Spacer(minLength: 8)
                            if let g = e.growth {
                                Text(String(format: "↗%.1f", g))
                                    .font(FM.F.mono(12)).foregroundStyle(FM.C.accent)
                            }
                            Text("\(Int(e.percentile))%")
                                .font(FM.F.mono(13, .semibold)).foregroundStyle(FM.C.ink)
                        }
                        // 판정만 있고 사유가 없으면 사용자가 믿을 근거가 없다.
                        ForEach(e.reasons, id: \.self) { r in
                            Text(r).font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }
}
