import SwiftUI
import FMScoutKit

/// 선수 상세 — 헤더 + 능력치 + 성장 전망 + 비슷한 선수.
///
/// 디자인의 "예상 CA" 대형 숫자는 **역할 점수 도달 전망**으로 바꿨다. CA 스케일 숫자는
/// 사실상 잠재 능력 공개이고, 이 앱이 어려운 길을 택한 이유가 바로 그걸 안 보는 것이었다.
/// 박스와 신뢰 구간 UI는 그대로 두고 축의 단위만 바뀐다.
struct PlayerDetailView: View {
    let model: AppModel
    let player: Player

    private var rating: RoleRating? { player.bestRole() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().overlay(FM.C.border)
                HStack(alignment: .top, spacing: 0) {
                    attributes
                    Divider().overlay(FM.C.dividerStrong)
                    growth
                    Divider().overlay(FM.C.dividerStrong)
                    rail
                }
            }
        }
        .background(FM.C.surface)
    }

    // ── 헤더 ────────────────────────────────────────────────────────────────

    private var header: some View {
        HStack(alignment: .top, spacing: 22) {
            RoundedRectangle(cornerRadius: FM.R.card)
                .fill(FM.C.accentSoft)
                .frame(width: 76, height: 76)
                .overlay(
                    Text(initials).font(FM.F.mono(22, .semibold)).foregroundStyle(FM.C.accent))
            VStack(alignment: .leading, spacing: 6) {
                Text(player.displayName)
                    .font(FM.F.screenTitle).foregroundStyle(FM.C.ink).lineLimit(1)
                Text(metaLine).font(FM.F.sans(14)).foregroundStyle(FM.C.inkMuted).lineLimit(2)
                Text(player.fullName).font(FM.F.meta).foregroundStyle(FM.C.inkGhost).lineLimit(1)
            }
            Spacer(minLength: 12)
            // 1440px 설계를 1080 시트에 넣은 자리라 이 줄은 늘 빠듯하다. 숫자 칸이 먼저
            // 자리를 잡고 남는 폭을 이름이 쓴다 — 반대로 두면 마지막 지표가 라벨을 잃고
            // 줄 밖으로 밀려난다.
            HStack(alignment: .top, spacing: 22) {
                // 현재 능력(CA 원값)은 내지 않는다. 핸드오프가 CA·PA 원값 노출을 막고 있고,
                // 이 앱이 메모리를 읽는 어려운 길을 택한 이유가 애초에 그 숫자를 안 보는 것이었다.
                // 사용자가 알아야 하는 것은 원값이 아니라 역할 안에서의 적합도다.
                stat("적합도", rating.map { String(format: "%.1f", $0.score) } ?? "—", accent: true)
                stat("이적 가치", player.guideValue > 0
                     ? model.money(player.guideValue) : "—")
                stat("주급", player.weeklyWage > 0 ? model.wage(player.weeklyWage) : "—")
                if let share = budgetShare {
                    stat("이적 예산 대비", "\(Int(share * 100))%")
                }
            }
            .fixedSize()
            .layoutPriority(1)
            VStack(spacing: 8) {
                ShortlistPicker(model: model, player: player) {
                    Text(shortlistLabel)
                        .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.onSolid)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(FM.C.accent, in: RoundedRectangle(cornerRadius: FM.R.button))
                }
                .fixedSize()
                Button("비교에 추가") { model.toggleCompare(player) }
                    .buttonStyle(.plain)
                    .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 24)
    }

    /// 목록이 여럿이면 "빼기"라고 적을 수 없다 — 어느 목록에서 뺄지 고르는 메뉴가 열린다.
    private var shortlistLabel: String {
        let held = model.shortlistsContaining(player)
        if model.shortlists.count <= 1 {
            return held.isEmpty ? "관심 선수에 담기" : "관심 선수에서 빼기"
        }
        return held.isEmpty ? "관심 선수에 담기" : "담긴 목록 \(held.count)개"
    }

    private var initials: String {
        let parts = [player.firstName, player.lastName].filter { !$0.isEmpty }
        return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    private var metaLine: String {
        let pos = player.playablePositions.prefix(3).map(\.koreanName).joined(separator: " / ")
        let age = model.snapshot?.age(of: player).map { "\($0)세" } ?? ""
        return [player.club ?? "무소속", pos, age, player.nationality ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func stat(_ label: String, _ value: String, accent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            UppercaseLabel(text: label)
            // 값이 접히면 "₩5130 / 억"처럼 단위가 다음 줄로 떨어져 한순간 다른 수로 읽힌다.
            Text(value).font(FM.F.mono(22, .medium))
                .foregroundStyle(accent ? FM.C.accent : FM.C.ink)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }
    }

    // ── 능력치 ──────────────────────────────────────────────────────────────

    /// 이 화면이 보여 줄 속성.
    ///
    /// 예전에는 마흔일곱 개를 전부 그렸다. 그러면 공격수 상세에 핸들링·공중장악 같은
    /// 골키핑 속성이 낮은 값으로 붙고, 낮다는 이유로 빨갛게 칠해져 **관련도 없는 항목이
    /// 약점처럼 읽혔다.** 점수는 이미 역할이 지명한 속성으로만 매기고 있으니, 화면도
    /// 같은 목록을 본다 — 매기는 근거와 보여 주는 근거가 다르면 둘 다 못 믿는다.
    ///
    /// 역할을 못 매긴 선수는 골키핑 선을 기준으로만 가른다. 아무것도 못 고르는 것보다 낫다.
    private var shownAttributes: [Attribute] {
        if let role = rating?.role { return role.scoredAttributes }
        let gk = player.isGoalkeeper
        return Attribute.allCases.filter { ($0.group == .goalkeeping) == gk }
    }

    private var attributes: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("능력치").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                // 목록이 짧아진 이유를 화면에 적는다. 적지 않으면 속성이 사라진 것으로 읽힌다.
                if let role = rating?.role {
                    Text("\(role.koreanName)가 보는 속성")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
            }
            ForEach(shownAttributes, id: \.self) { a in
                let v = player.value(a)
                HStack(spacing: 10) {
                    Text(a.koreanName)
                        .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                        .frame(width: 84, alignment: .leading).lineLimit(1)
                    Bar(value: Double(v) / 20, height: 7, fill: color(for: v))
                    Text("\(v)").font(FM.F.mono(13)).foregroundStyle(FM.C.ink2)
                        .frame(width: 22, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func color(for value: Int) -> Color {
        switch value {
        case 15...: FM.C.accent
        // 잉크색이 아니라 막대색이다. 밝은 면에서는 같은 값이지만, 어두운 면에서 잉크를
        // 따라가면 이 "뜻 없음" 막대가 화면에서 가장 밝아져 강조를 이긴다.
        case 10..<15: FM.C.barNeutral
        case 7..<10: FM.C.warn
        default: FM.C.danger
        }
    }

    // ── 성장 전망 ───────────────────────────────────────────────────────────

    private var growth: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("성장 전망").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
            if let projection {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(String(format: "%.1f", projection.to))
                            .font(FM.F.mono(32, .medium)).foregroundStyle(FM.C.accent)
                        Text("\(projection.role) 도달 전망 · 현재 "
                             + String(format: "%.1f", projection.from))
                            .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // 디자인의 신뢰 구간 밴드. 축만 역할 점수로 바뀐다.
                    ZStack(alignment: .leading) {
                        Capsule().fill(FM.C.dividerStrong).frame(height: 8)
                        GeometryReader { geo in
                            let span = 30.0, lo = 50.0
                            let x = (projection.to - lo) / span
                            Capsule().fill(FM.C.accentBorder)
                                .frame(width: geo.size.width * 0.28, height: 8)
                                .offset(x: geo.size.width * max(0, x - 0.14))
                            Rectangle().fill(FM.C.accent)
                                .frame(width: 3, height: 8)
                                .offset(x: geo.size.width * min(max(x, 0), 1))
                        }
                        .frame(height: 8)
                    }
                    HStack {
                        Text("50").font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
                        Spacer()
                        Text("65").font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
                        Spacer()
                        Text("80").font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
                    }
                }
                .padding(16)
                .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
                    .stroke(FM.C.borderSoft, lineWidth: 1))
            } else if let ahead {
                // 성장 구간을 지난 선수에게 "여지 없음"만 말하면 절반이다. 앞으로 어떻게
                // 되는지가 남아 있고, 그건 역할이 요구하는 속성에 따라 다르게 나온다.
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(String(format: "%.1f", ahead.then))
                            .font(FM.F.mono(32, .medium))
                            .foregroundStyle(ahead.then < ahead.now - 2 ? FM.C.warn : FM.C.ink)
                        Text("\(ahead.role) · 3년 뒤 전망 · 현재 "
                             + String(format: "%.1f", ahead.now))
                            .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(ahead.career)
                        .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("나이를 먹인 역할 점수와 그 나이·포지션의 평균 잔여 커리어를 함께 본 "
                         + "추정입니다. 속도를 쓰는 역할일수록 크게 깎입니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
                    .stroke(FM.C.borderSoft, lineWidth: 1))
            } else {
                Text("성장 구간을 지났거나, 이 자리에서 더 오를 여지가 보이지 않습니다.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var projection: (from: Double, to: Double, role: String)? {
        guard let snapshot = model.snapshot, let age = snapshot.age(of: player), age <= 23,
              let curves = model.curves, let rating else { return nil }
        let then = player.projectedRating(for: rating.role, using: curves.growth, age: age).score
        guard then > rating.score else { return nil }
        return (rating.score, then, rating.role.koreanName)
    }

    /// 성장 구간을 지난 선수의 3년 뒤. 커리어가 먼저 끝나면 그렇다고 말한다.
    private var ahead: (now: Double, then: Double, role: String, career: String)? {
        guard let snapshot = model.snapshot, let age = snapshot.age(of: player),
              let curves = model.curves, let rating, projection == nil else { return nil }
        let group = PositionGroup(rating.role.positions[0])
        let left = curves.careers.expectedRemainingYears(at: age, group: group)
        let then = player.projectedRating(for: rating.role, in: 3, age: age,
                                          growth: curves.growth, aging: curves.aging).score
        let career = left >= 6
            ? "이 나이대는 아직 은퇴가 이유가 되지 않습니다."
            : "이 나이·포지션의 평균 잔여 커리어는 \(String(format: "%.0f", left))년입니다."
        return (rating.score, then, rating.role.koreanName, career)
    }

    // ── 비슷한 선수 ─────────────────────────────────────────────────────────

    private var rail: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("비슷한 선수").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
            Text("능력치의 **모양**이 닮은 순서입니다 — 총합이 아니라 무엇을 잘하는가 기준.")
                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(similar, id: \.player.id) { s in
                Button { model.selectedPlayer = s.player } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.player.displayName)
                                .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                            Text(s.player.club ?? "무소속")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                        }
                        Spacer()
                        Text("\(Int(s.score))%")
                            .font(FM.F.mono(13)).foregroundStyle(FM.C.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 22)
        .frame(width: 372, alignment: .leading)
        .background(FM.C.sunken)
    }

    private var similar: [Similarity] {
        model.snapshot?.similar(to: player) ?? []
    }
}


extension PlayerDetailView {
    /// 이 선수의 값이 우리 이적 예산에서 차지하는 몫. 우리 선수이거나 값이 없으면 없다 —
    /// 이미 우리 선수인 사람에게 "예산의 몇 %"는 뜻이 없다.
    var budgetShare: Double? {
        guard player.club != model.snapshot?.me.club,
              let budget = model.budget else { return nil }
        return budget.share(ofBudget: player.guideValue)
    }
}
