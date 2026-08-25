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
                        if !group.isEmpty {
                            VerdictCard(verdict: v, entries: group,
                                        scope: plan.scope.label)
                        }
                    }
                }
                if let r = model.renewals, !r.toExtend.isEmpty || !r.toCashIn.isEmpty {
                    RenewalCard(renewals: r, model: model)
                }
                if let s = model.succession { SuccessionCard(succession: s, model: model) }
                let unknown = model.lesserKnown
                if !unknown.isEmpty { LesserKnownCard(groups: unknown, model: model) }
                let expiring = model.expiringTargets
                if !expiring.isEmpty { ExpiringTargetsCard(groups: expiring, model: model) }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }
}

struct VerdictCard: View {
    let verdict: TransferPlan.Verdict
    let entries: [TransferPlan.Entry]
    /// 견주는 무리. 줄마다 반복되던 것을 카드 머리에 한 번만 적는다.
    let scope: String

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
                    Spacer(minLength: 8)
                    // 줄마다 반복되던 기준을 여기 한 번만 적는다. 같은 값이 모든 줄에
                    // 있으면 그것은 줄의 정보가 아니라 표의 정보다.
                    Text("\(scope) 안에서의 순위")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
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


/// 3년 뒤 비는 자리.
///
/// 이적 계획 아래에 둔다 — 같은 화면에서 답하는 질문이 다르다. 위는 지금 약한 곳,
/// 여기는 지금은 멀쩡한데 곧 문제가 될 곳이다. 아무것도 안 나오는 것이 흔한 정답이라,
/// 그때는 빈 카드 대신 그렇다고 말한다.
struct SuccessionCard: View {
    let succession: Succession
    let model: AppModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(succession.horizon)년 뒤")
                        .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Text("지금은 괜찮지만 곧 비는 자리")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    Spacer()
                }

                if succession.openings.isEmpty {
                    Text("지금 전술이 쓰는 자리 중 \(succession.horizon)년 안에 비는 곳은 없습니다.")
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                } else {
                    ForEach(succession.openings, id: \.position) { slot in
                        row(slot)
                    }
                }

                Divider().overlay(FM.C.borderSoft)
                Text("나이를 먹인 역할 점수와, 그 나이·포지션의 평균 잔여 커리어를 함께 본 "
                     + "추정입니다. 한 시점의 데이터베이스로 만든 값이라 정확한 예언이 아닙니다.")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ slot: Succession.Slot) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(slot.position.koreanName)
                .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 78, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Button { model.selectedPlayer = slot.starter } label: {
                        Text(slot.starter.displayName)
                            .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                    }
                    .buttonStyle(.plain)
                    Text(slot.age.map { "\($0)세" } ?? "")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    StatusPill(text: slot.needsSigning ? "영입 필요" : "물려받을 사람 있음",
                               tone: slot.needsSigning ? .danger : .warn)
                }
                Text(detail(slot)).font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)

            Text(slot.scoreThen.map { String(format: "%.1f → %.1f", slot.scoreNow, $0) }
                 ?? String(format: "%.1f → —", slot.scoreNow))
                .font(FM.F.mono(13)).foregroundStyle(FM.C.ink2)
                .frame(width: 108, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }

    private func detail(_ slot: Succession.Slot) -> String {
        var bits = [String]()
        bits.append(slot.scoreThen == nil
                    ? "\(succession.horizon)년 뒤에는 이 나이대가 대부분 뛰지 않습니다"
                    : "\(succession.horizon)년 뒤 이 자리를 감당하기 어려워집니다")
        if let h = slot.heir {
            bits.append("물려받을 사람: \(h.player.displayName) "
                        + "\(h.age.map { "\($0)세" } ?? "") \(String(format: "%.1f", h.scoreThen))")
        } else {
            bits.append("우리 안에 물려받을 사람이 없습니다")
        }
        return bits.joined(separator: " · ")
    }
}


/// 계약이 걸린 선수들을 **먼저 손댈 순서로.**
///
/// 위의 `재계약` 딱지는 누가 해당되는지를 말하고, 이 카드는 그중 무엇을 먼저 하느냐를
/// 말한다 — 여름에 넷을 동시에 붙잡을 수는 없다.
struct RenewalCard: View {
    let renewals: Renewals
    let model: AppModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("계약").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Text("2년 안에 만료 — 급한 순서")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    Spacer()
                }
                if !renewals.toExtend.isEmpty {
                    group("먼저 묶을 사람", renewals.toExtend, tone: .ok)
                }
                if !renewals.toCashIn.isEmpty {
                    group("값이 남아 있을 때 정리", renewals.toCashIn, tone: .warn)
                }
            }
        }
    }

    private func group(_ title: String, _ items: [Renewals.Item],
                       tone: StatusPill.Tone) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            UppercaseLabel(text: title)
            ForEach(items, id: \.player.id) { item in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(item.monthsLeft)개월")
                        .font(FM.F.mono(12))
                        .foregroundStyle(item.monthsLeft <= 12 ? FM.C.danger : FM.C.inkMuted)
                        .frame(width: 56, alignment: .leading)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Button { model.selectedPlayer = item.player } label: {
                                Text(item.player.displayName)
                                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                            }
                            .buttonStyle(.plain)
                            Text(item.age.map { "\($0)세" } ?? "")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            Text(item.role.koreanName)
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            if item.cover == nil {
                                StatusPill(text: "대체 없음", tone: .danger)
                            }
                        }
                        Text(item.reasons.joined(separator: " · "))
                            .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text("\(Int(item.percentile))%")
                        .font(FM.F.mono(13, .semibold)).foregroundStyle(FM.C.ink)
                        .frame(width: 44, alignment: .trailing)
                }
                .padding(.vertical, 3)
            }
        }
    }
}


/// 덜 알려진 후보 — 이름값 밖에서 찾은 사람들.
///
/// 위의 영입 후보는 개선 폭으로 줄을 세우므로 맨 위가 늘 아는 이름이다. 이 세이브에서
/// CA 150 이상 255명 중 이적 예산 안에 드는 선수는 17명뿐이라, 아는 이름일수록 살 수 없다.
/// 그래서 반대편을 따로 낸다 — 섞으면 "지금 우리보다 나은 사람"이라는 위 목록의 뜻이 흐려진다.
struct LesserKnownCard: View {
    let groups: [(position: Position, targets: [TransferPlan.Target])]
    let model: AppModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("덜 알려진 선수").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Text("세계 명성 상위 10% 밖에서 찾았습니다. 오늘 우리 최고보다 낫거나, "
                         + "몇 해 뒤에 나을 사람입니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(groups, id: \.position) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.position.koreanName)
                            .font(FM.F.mono(11)).foregroundStyle(FM.C.inkMuted)
                        ForEach(group.targets, id: \.player.id) { t in row(t) }
                    }
                }
            }
        }
    }

    private func row(_ t: TransferPlan.Target) -> some View {
        CandidateRow(target: t, model: model)
    }
}

/// 후보 한 줄. 덜 알려진 후보와 곧 계약이 끝나는 선수가 같은 모양을 쓴다 —
/// 같은 사실을 두 화면이 다르게 적으면 사용자는 어느 쪽을 믿을지 알 수 없게 된다.
struct CandidateRow: View {
    let target: TransferPlan.Target
    let model: AppModel
    /// 계약 개월 수를 앞세울지. 그것 때문에 목록에 올라온 자리에서만 켠다.
    var showsContract = false

    var body: some View {
        let t = target
        return Button { model.selectedPlayer = t.player } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(t.player.displayName)
                            .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                        Text(t.age.map { "\($0)세" } ?? "")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                        if showsContract, let m = t.monthsLeftOnContract {
                            StatusPill(text: "\(m)개월", tone: m <= 6 ? .warn : .neutral)
                        }
                        StatusPill(text: t.fitness.koreanName,
                                   tone: t.fitness == .later ? .neutral : .ok)
                    }
                    HStack(spacing: 6) {
                        Text([t.player.club, t.player.league].compactMap { $0 }
                            .joined(separator: " · "))
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost).lineLimit(1)
                        // 적합도만 보고 서른다섯을 데려오면 한 시즌짜리다. 짧을 때만 적는다 —
                        // 여섯 해 이상이면 할 말이 없는 것이고, 없는 말을 적을 이유도 없다.
                        if let y = t.usefulYears {
                            Text("쓸 수 있는 기간 \(y)년")
                                .font(FM.F.meta)
                                .foregroundStyle(y <= 2 ? FM.C.warn : FM.C.inkFaint)
                        }
                    }
                }
                Spacer(minLength: 8)
                // **이적료가 전부가 아니다.** 유스·아마추어·비계약 선수는 이적료 없이
                // 데려올 여지가 있어서, 예산 비율보다 이쪽이 먼저 눈에 들어와야 한다.
                // 이 세이브에 그런 선수가 2만 3천 명이다.
                if t.player.contractKind?.isFree == true {
                    Text("이적료 없이")
                        .font(FM.F.sans(11, .medium)).foregroundStyle(FM.C.accent)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(FM.C.accentSoft).clipShape(Capsule())
                        .frame(width: 76, alignment: .trailing)
                } else if let share = share(of: t.player.guideValue) {
                    // 값이 없는 칸은 0으로 채우지 않고 통째로 뺀다.
                    Text("예산의 \(share)%")
                        .font(FM.F.mono(12)).foregroundStyle(share <= 100 ? FM.C.accent : FM.C.warn)
                        .frame(width: 76, alignment: .trailing)
                }
                if let g = t.projected.map({ $0 - t.score }), g > 0 {
                    Text(String(format: "↗%.1f", g))
                        .font(FM.F.mono(12)).foregroundStyle(FM.C.accent)
                        .frame(width: 42, alignment: .trailing)
                }
                Text(String(format: "%.1f", t.score))
                    .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                    .frame(width: 44, alignment: .trailing)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func share(of pounds: Int) -> Int? {
        guard pounds > 0, let s = model.budget?.share(ofBudget: pounds) else { return nil }
        return Int(s * 100)
    }
}

/// 곧 계약이 끝나는 선수 — 돈이 없을 때 상단 영입이 열리는 통로.
struct ExpiringTargetsCard: View {
    let groups: [(position: Position, targets: [TransferPlan.Target])]
    let model: AppModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("곧 계약이 끝나는 선수").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Text("우리가 약한 자리에서, 계약이 1년 안에 끝나는 후보입니다. "
                         + "만료일을 모르는 선수는 빠집니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(groups, id: \.position) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.position.koreanName)
                            .font(FM.F.mono(11)).foregroundStyle(FM.C.inkMuted)
                        ForEach(group.targets, id: \.player.id) { t in
                            CandidateRow(target: t, model: model, showsContract: true)
                        }
                    }
                }
            }
        }
    }
}
