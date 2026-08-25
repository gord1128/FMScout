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
    /// 시즌 기록을 총량으로 볼지 90분당으로 볼지. **기본은 90분당이다** — 총량으로
    /// 줄 세우면 그냥 많이 뛴 선수가 이긴다.
    @State private var seasonBasis = "per90"
    /// 어느 시즌을 보고 있는가. `nil`이면 이번 시즌.
    @State private var pickedSeason: Int?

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
                if player.season?.hasDetail == true {
                    Divider().overlay(FM.C.dividerStrong)
                    seasonTable
                }
            }
        }
        .background(FM.C.surface)
        .task(id: player.id) {
            pickedSeason = nil
            await model.loadSeasons(for: player)
        }
    }

    // ── 헤더 ────────────────────────────────────────────────────────────────

    private var header: some View {
        HStack(alignment: .top, spacing: 22) {
            avatar
            VStack(alignment: .leading, spacing: 6) {
                Text(player.displayName)
                    .font(FM.F.screenTitle).foregroundStyle(FM.C.ink).lineLimit(1)
                HStack(spacing: 7) {
                    EmblemView(model: model, player: player, size: 16)
                    Text(metaLine).font(FM.F.sans(14)).foregroundStyle(FM.C.inkMuted).lineLimit(2)
                }
                // 원문 이름은 **한글 표기가 따로 있을 때만** 뜻이 있다. 게임이 만든 선수는
                // 표기가 없어 표시 이름이 곧 원문이라, 같은 글자가 두 줄로 찍혔다.
                if player.fullName != player.displayName {
                    Text(player.fullName)
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost).lineLimit(1)
                }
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
                stat("가이드 가치", player.guideValue > 0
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
                Button(model.isComparing(player) ? "비교에서 내리기" : "비교에 올리기") {
                    model.toggleCompare(player)
                }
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

    /// 얼굴 사진, 없으면 이름 첫 글자.
    ///
    /// **없을 때가 흔하다** — 이 기계의 팩으로도 열에 하나는 사진이 없고, 팩을 외장에
    /// 두면 디스크를 안 꽂았을 때 통째로 없다. 그래서 사진은 있으면 좋은 것이지
    /// 없으면 빈 칸이 되는 것이 아니다.
    private var avatar: some View {
        RoundedRectangle(cornerRadius: FM.R.card)
            .fill(FM.C.accentSoft)
            .frame(width: 76, height: 76)
            .overlay {
                // 파일을 여기서 열지 않는다 — body 는 여러 번 돌고, 얼굴 팩은 외장에
                // 있을 수 있다. 담아 둔 것을 받아 온다.
                if let img = ImageCache.portraits.image(model.portrait(for: player)) {
                    Image(nsImage: img)
                        .resizable()
                        // 얼굴 팩은 대개 세로가 길다. fill 로 채우고 넘치는 쪽을 잘라야
                        // 사람 얼굴이 눌리지 않는다.
                        .aspectRatio(contentMode: .fill)
                } else {
                    Text(initials).font(FM.F.mono(22, .semibold)).foregroundStyle(FM.C.accent)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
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
                    Text("\(role.koreanName)\(role.koreanName.subjectParticle) 보는 속성")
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
            Divider().overlay(FM.C.divider).padding(.vertical, 4)
            traits
        }
        .padding(.horizontal, 24).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // ── 선호 플레이 ─────────────────────────────────────────────────────────

    /// 능력치가 "무엇을 할 수 있는가"라면 이쪽은 "어떻게 뛰는가"다.
    ///
    /// 능력치 바로 아래 둔다 — 둘이 합쳐져야 어떤 선수인지가 되고, 역할 점수가 같은
    /// 두 선수를 가르는 것도 이쪽이다. 라인을 타는 윙어와 안으로 파고드는 윙어는
    /// 점수로는 구분되지 않는다.
    ///
    /// **알약 태그가 아니라 한 줄씩 나열한다.** 문구가 문장형이라 가장 긴 것이 서른세
    /// 자다("필요 시 상대 페널티 박스에…"). 좁은 칸에서 알약으로 싸면 두세 줄로 접히면서
    /// 경계가 뭉개진다. 게임도 한 줄씩 보여 준다.
    private var traits: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("선호 플레이").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
            if player.traits.isEmpty {
                Text("선호 플레이 없음")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
            } else {
                ForEach(player.traits, id: \.self) { t in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(FM.C.accent).frame(width: 4, height: 4)
                            .padding(.top, 6)
                        Text(t.koreanName)
                            .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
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
                    Text(FMCopy.agedEstimate + " 스피드형 역할일수록 크게 깎임.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
                    .stroke(FM.C.borderSoft, lineWidth: 1))
            } else {
                Text("성장 구간을 지났거나 이 자리에서 더 오를 여지가 없음.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // 앞으로(성장 전망) 다음에 지금(이번 시즌). 한 칸이 시간축을 이룬다.
            Divider().overlay(FM.C.divider).padding(.vertical, 4)
            season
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
            ? "이 나이대는 아직 은퇴를 셈에 넣지 않음."
            : "이 나이·포지션의 평균 잔여 커리어 \(String(format: "%.0f", left))년."
        return (rating.score, then, rating.role.koreanName, career)
    }

    // ── 이번 시즌 ───────────────────────────────────────────────────────────

    /// 능력치가 말하는 것과 실제로 해낸 것을 나란히 놓는다.
    ///
    /// 비교 풀은 **그 선수 자신의 리그**다. 챔피언십의 평점 7.2와 프리미어의 7.2는
    /// 다른 뜻이고, 두 백분위가 같은 풀에서 나와야 나란히 놓을 수 있다.
    private var season: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("이번 시즌").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)

            if let s = player.season {
                HStack(spacing: 22) {
                    stat("출전", "\(s.appearances)")
                    stat("출전 분", "\(s.minutes)")
                    stat("평점", s.averageRating.map { String(format: "%.2f", $0) } ?? "—")
                }
                if let v = verdict {
                    gapBars(v)
                } else {
                    // 표본이 얇으면 판정을 내지 않는다. 여기서 0을 그리면 "못한다"로 읽힌다.
                    Text("아직 견줄 만큼 뛰지 않음")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                }
            } else {
                Text("이번 시즌 출전 기록 없음")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
            }
        }
    }

    /// 격차를 "갈렸다"고 부를 선. 백분위 15%p 아래는 표본 잡음과 구분되지 않는다.
    private static let gapThreshold = 15.0

    private func gapBars(_ v: ProductionVerdict) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            percentileRow("할 수 있는 것", v.abilityPercentile, FM.C.barNeutral)
            // **색과 문구가 같은 선을 쓴다.** 부호만 보고 칠하면 −2%p 에도 경고색이 붙어,
            // "대체로 맞습니다"라고 쓰인 옆에서 막대만 위험을 말하게 된다.
            percentileRow("해낸 것", v.productionPercentile, tone(v))
            Text(gapSentence(v))
                .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
            .stroke(FM.C.borderSoft, lineWidth: 1))
    }

    private func percentileRow(_ label: String, _ pct: Double, _ fill: Color) -> some View {
        HStack(spacing: 10) {
            Text(label).font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .frame(width: 78, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(FM.C.dividerStrong).frame(height: 8)
                    Capsule().fill(fill)
                        .frame(width: geo.size.width * pct / 100, height: 8)
                }
                .frame(height: 8)
            }
            .frame(height: 8)
            Text("\(Int(pct.rounded()))%").font(FM.F.mono(12))
                .foregroundStyle(FM.C.ink).frame(width: 38, alignment: .trailing)
        }
    }

    private func tone(_ v: ProductionVerdict) -> Color {
        if v.gap >= Self.gapThreshold { return FM.C.accent }
        if v.gap <= -Self.gapThreshold { return FM.C.warn }
        return FM.C.barNeutral
    }

    /// 격차를 숫자로만 두면 뜻이 안 온다. 다만 몇 경기짜리 표본인지도 함께 말한다.
    private func gapSentence(_ v: ProductionVerdict) -> String {
        let who = "\(v.role.koreanName) 기준 \(v.sampleSize)명"
        if v.gap >= Self.gapThreshold { return "능력치가 말하는 것보다 잘하고 있음 (\(who))." }
        if v.gap <= -Self.gapThreshold { return "능력치만큼 해내지 못하고 있음 (\(who))." }
        return "능력치와 해낸 것이 대체로 맞음 (\(who))."
    }

    private var verdict: ProductionVerdict? {
        guard let snapshot = model.snapshot,
              let league = player.league,
              let role = rating?.role else { return nil }
        return ProductionVerdict(player: player, role: role,
                                 pool: snapshot.pool(.league(league)))
    }

    // ── 시즌 기록 ───────────────────────────────────────────────────────────

    /// 시즌 동안 실제로 쌓인 경기 데이터.
    ///
    /// **기본이 90분당인 이유**: 총량으로 줄 세우면 그냥 많이 뛴 선수가 이긴다. 스무 경기에
    /// 키패스 40회(90분당 2.0)가 마흔 경기에 60회(90분당 1.5)보다 더 만들어 내는 선수다.
    /// 비율(성공률)은 어느 쪽을 골라도 그대로다 — 원래 나눗셈이라 시간에 안 흔들린다.
    ///
    /// 이벤트 단위 자료는 게임 메모리에 없다. 그래서 **패스맵 같은 것은 만들 수 없고**,
    /// 여기 있는 것은 전부 시즌 누계와 거기서 나온 비율이다.
    private var seasonTable: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("시즌 기록").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                if !pastSeasons.isEmpty {
                    FMSegment(options: [("now", "이번 시즌")]
                              + pastSeasons.map { (String($0.season.startYear), $0.season.label) },
                              selection: seasonSelection)
                }
                Spacer()
                FMSegment(options: [("total", "총량"), ("per90", "90분당")],
                          selection: $seasonBasis)
            }
            if let line = viewedLine {
                // 지난 시즌은 **그 시즌의 마지막으로 읽은 날** 기준이다. 시즌이 끝나기 전에
                // 마지막으로 읽었다면 그 줄은 시즌 전체가 아니고, 그걸 안 적으면
                // 게임 화면과 다른 숫자가 이유 없이 다른 것처럼 보인다.
                Text("\(line.club ?? "무소속") · \(line.readOn.description) 기준")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
            }
            competitionTable
            if let s = viewedSeason {
                let cols = statGroups(s)
                HStack(alignment: .top, spacing: 28) {
                    ForEach(Array(cols.enumerated()), id: \.offset) { _, group in
                        VStack(alignment: .leading, spacing: 7) {
                            UppercaseLabel(text: group.title)
                            ForEach(group.rows, id: \.0) { row in
                                HStack(spacing: 8) {
                                    Text(row.0).font(FM.F.sans(12))
                                        .foregroundStyle(FM.C.inkMuted)
                                        .frame(width: 92, alignment: .leading).lineLimit(1)
                                    Spacer(minLength: 0)
                                    Text(row.1).font(FM.F.mono(12))
                                        .foregroundStyle(FM.C.ink)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // ── 어느 시즌을 보고 있는가 ─────────────────────────────────────────────
    //
    // 게임은 시즌이 끝나면 상세를 안 남긴다. 지난 시즌 줄은 우리가 보관해 둔
    // 스냅샷에서 온 것이라, **우리가 안 본 시즌은 여기 없다.**

    /// 이번 시즌을 뺀 보관된 시즌들.
    private var pastSeasons: [SeasonArchive.Line] {
        guard let today = model.snapshot?.date else { return model.openPlayerSeasons }
        let now = SeasonArchive.season(of: today)
        return model.openPlayerSeasons.filter { $0.season != now }
    }

    private var viewedLine: SeasonArchive.Line? {
        pickedSeason.flatMap { y in pastSeasons.first { $0.season.startYear == y } }
    }

    private var viewedSeason: SeasonStats? { viewedLine?.stats ?? player.season }

    private var viewedByCompetition: [CompetitionKind: SeasonStats] {
        if let line = viewedLine { return line.byCompetition }
        var by = player.seasonByCompetition
        if let s = player.season { by[.club] = s }
        return by
    }

    /// `FMSegment` 는 문자열 하나를 다룬다. 고른 시즌이 없으면 `"now"`.
    private var seasonSelection: Binding<String> {
        Binding(get: { pickedSeason.map(String.init) ?? "now" },
                set: { pickedSeason = $0 == "now" ? nil : Int($0) })
    }

    /// 대회별 한 줄씩. **게임의 시즌 통계 카드와 같은 표**다.
    ///
    /// 아래 90분당 표는 전부 「전체(구단)」 하나를 푼 것이라, 그 숫자가 리그에서 나온
    /// 것인지 컵에서 나온 것인지 알 수가 없었다. 여덟 경기 중 둘이 컵이면 이야기가 달라진다.
    ///
    /// 국가대표와 친선은 전체(구단)에 **들어가지 않는다.** 그래서 합이 안 맞아 보이는데,
    /// 그건 우리가 잘못 더한 게 아니라 게임이 그렇게 센다.
    @ViewBuilder
    private var competitionTable: some View {
        let by = viewedByCompetition
        let order = CompetitionKind.clubCompetitions + [.international, .friendly]
        let lines = order.compactMap { k in by[k].map { (k, $0) } }
        if !lines.isEmpty {
            VStack(spacing: 0) {
                competitionRow("대회", "경기", "골", "도움", "평점", head: true)
                ForEach(lines, id: \.0) { kind, s in
                    competitionRow(kind.koreanName, appearanceText(s),
                                   "\(s.goals)", "\(s.assists)", ratingText(s))
                }
                if let whole = by[.club] {
                    Divider().overlay(FM.C.divider).padding(.vertical, 4)
                    competitionRow(CompetitionKind.club.koreanName, appearanceText(whole),
                                   "\(whole.goals)", "\(whole.assists)", ratingText(whole),
                                   strong: true)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(FM.C.sunken)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(FM.C.borderSoft, lineWidth: 1))
        }
    }

    /// 게임이 쓰는 표기 그대로 — `3 (2)` 는 선발 셋에 교체 둘이다. 교체가 없으면
    /// 괄호를 안 쓴다(게임도 그렇게 쓴다).
    private func appearanceText(_ s: SeasonStats) -> String {
        s.substituteAppearances > 0
            ? "\(s.starts) (\(s.substituteAppearances))"
            : "\(s.starts)"
    }

    /// 평점이 매겨진 경기가 없으면 `—`. 0.00 으로 적으면 "형편없었다"로 읽힌다.
    private func ratingText(_ s: SeasonStats) -> String {
        s.averageRating.map { String(format: "%.2f", $0) } ?? "—"
    }

    private func competitionRow(_ name: String, _ apps: String, _ goals: String,
                                _ assists: String, _ rating: String,
                                head: Bool = false, strong: Bool = false) -> some View {
        HStack(spacing: 0) {
            Text(name)
                .font(head ? FM.F.caption : FM.F.sans(12, strong ? .semibold : .regular))
                .foregroundStyle(head ? FM.C.inkMuted : FM.C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(Array([apps, goals, assists, rating].enumerated()), id: \.offset) { i, v in
                Text(v)
                    .font(head ? FM.F.caption : FM.F.mono(12))
                    .foregroundStyle(head ? FM.C.inkMuted
                                     : (i == 3 ? FM.C.accent : FM.C.ink))
                    .frame(width: i == 0 ? 64 : 52, alignment: .trailing)
            }
        }
        .padding(.vertical, 3)
    }

    /// 화면에 낼 묶음. **값이 없는 줄은 아예 만들지 않는다** — 필드 플레이어에게
    /// 클린시트 0을 그리면 그게 성적으로 읽힌다.
    private func statGroups(_ s: SeasonStats) -> [(title: String, rows: [(String, String)])] {
        let per90 = seasonBasis == "per90"
        func n(_ label: String, _ v: Int) -> (String, String)? {
            v == 0 ? nil : (label, per90 ? f(s.per90(v)) : "\(v)")
        }
        func f(_ v: Double) -> String { String(format: "%.2f", v) }
        func pct(_ label: String, _ v: Double?) -> (String, String)? {
            v.map { (label, String(format: "%.0f%%", $0)) }
        }
        // **소수 값도 같은 잣대로 바꾼다.** 정수만 90분당으로 돌리고 거리·xG 를 총량으로
        // 두면 한 칸에 두 단위가 섞여, 90분당 표에 시즌 총 이동거리가 앉는다.
        func dec(_ label: String, _ v: Double, _ digits: Int = 2) -> (String, String)? {
            guard v != 0 else { return nil }
            return (label, String(format: "%.\(digits)f", per90 ? s.per90(v) : v))
        }

        var general: [(String, String)?] = [
            ("출전", "\(s.appearances)"), ("선발", "\(s.starts)"),
            ("출전 분", "\(s.minutes)"),
            s.averageRating.map { ("평점", String(format: "%.2f", $0)) },
            n("경고", s.yellowCards), n("퇴장", s.redCards), n("POM", s.playerOfTheMatch),
        ]
        // 골키퍼에게만 뜻이 있는 줄.
        if player.isGoalkeeper {
            general += [n("실점", s.goalsConceded), n("클린시트", s.cleanSheets),
                        dec("실점 방어", s.expectedGoalsPrevented)]
        }
        let attack: [(String, String)?] = [
            n("득점", s.goals), n("도움", s.assists),
            n("슈팅", s.shots), n("유효 슈팅", s.shotsOnTarget),
            pct("유효 슈팅%", s.shotAccuracy), pct("슈팅 전환율", s.shotConversion),
            dec("기대 득점", s.expectedGoals), dec("논PK 기대 득점", s.nonPenaltyExpectedGoals),
            // 기대 대비는 시즌 누적의 차이라 90분당으로 나누면 뜻이 흐려진다 — 그대로 둔다.
            s.goalsAboveExpected.map { ("기대 대비", String(format: "%+.2f", $0)) },
            n("박스밖 슈팅", s.shotsFromOutsideBox),
        ]
        let passing: [(String, String)?] = [
            n("패스", s.passesAttempted), pct("패스 성공률", s.passAccuracy),
            n("키 패스", s.keyPasses), n("전진 패스", s.progressivePasses),
            pct("전진 패스 비율", s.progressiveShare),
            dec("기대 도움", s.expectedAssists),
            n("결정적 기회", s.clearCutChancesCreated),
            n("크로스", s.crossesAttempted), pct("크로스 성공률", s.crossAccuracy),
            n("드리블", s.dribbles),
        ]
        let defence: [(String, String)?] = [
            n("태클", s.tacklesAttempted), pct("태클 성공률", s.tackleSuccess),
            n("인터셉트", s.interceptions), n("블록", s.blocks), n("클리어", s.clearances),
            n("헤더", s.headersAttempted), pct("헤더 성공률", s.headerSuccess),
            n("압박", s.pressuresAttempted), pct("압박 성공률", s.pressureSuccess),
            n("파울", s.foulsMade), pct("소유권 유지", s.possessionKept),
        ]
        let physical: [(String, String)?] = [
            dec("이동 거리(km)", s.distanceKM, 1),
            n("스프린트", s.sprints),
            ("경기당 분", "\(s.minutes / max(1, s.appearances))"),
        ]
        return [("일반", general.compactMap { $0 }),
                ("공격", attack.compactMap { $0 }),
                ("패스", passing.compactMap { $0 }),
                ("수비", defence.compactMap { $0 }),
                ("피지컬", physical.compactMap { $0 })]
            .filter { !$0.1.isEmpty }
            .map { (title: $0.0, rows: $0.1) }
    }

    // ── 비슷한 선수 ─────────────────────────────────────────────────────────

    // ── 계약 ────────────────────────────────────────────────────────────────

    /// 이 선수를 데려오는 데 실제로 드는 것.
    ///
    /// **이적료만 보면 절반만 본 것이다.** 재계약 때 한 번에 나가는 충성 보너스와
    /// 계약에 딸린 에이전트 수수료가 따로 있다 — 자카는 충성 보너스만 £116만이다.
    ///
    /// 그리고 **계약 종류가 이적료를 없앨 수 있다.** 유스·아마추어·비계약 선수는
    /// 이적료 없이 데려올 여지가 있고, 이 세이브에 그런 선수가 2만 3천 명이다.
    private var contract: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("계약").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
            if let kind = player.contractKind {
                HStack(spacing: 6) {
                    Text(kind.koreanName).font(FM.F.sans(13)).foregroundStyle(FM.C.ink)
                    if kind.isFree {
                        Text("이적료 없이 가능")
                            .font(FM.F.sans(11, .medium)).foregroundStyle(FM.C.accent)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(FM.C.accentSoft)
                            .clipShape(Capsule())
                    }
                }
            }
            contractRow("만료", player.contractExpiry.map(\.description))
            contractRow("등번호", player.squadNumber.map(String.init))
            contractRow("충성 보너스", player.loyaltyBonus > 0
                        ? model.money(player.loyaltyBonus) : nil)
            contractRow("에이전트 수수료", player.agentFee > 0
                        ? model.money(player.agentFee) : nil)
            if player.internationalCaps > 0 {
                contractRow("A매치", "\(player.internationalCaps)경기 \(player.internationalGoals)골")
            }
            // 통산은 계약과 같은 성격의 사실이다 — 오늘의 능력치가 아니라 이 사람이
            // 지금까지 무엇을 했는가. 기록이 없는 어린 선수에게는 줄이 안 생긴다.
            if let c = player.career, c.appearances > 0 {
                contractRow("통산", "\(c.appearances)경기 \(c.goals)골")
            }
        }
    }

    /// 값이 없으면 줄 자체를 만들지 않는다 — 대부분의 선수에게 충성 보너스가 없고,
    /// 그 자리에 0을 적으면 "0원짜리 보너스"라는 없는 사실이 생긴다.
    @ViewBuilder
    private func contractRow(_ label: String, _ value: String?) -> some View {
        if let value {
            HStack(spacing: 8) {
                Text(label).font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                    .frame(width: 84, alignment: .leading)
                Spacer(minLength: 0)
                Text(value).font(FM.F.mono(12)).foregroundStyle(FM.C.ink)
            }
        }
    }

    private var rail: some View {
        VStack(alignment: .leading, spacing: 16) {
            contract
            Divider().overlay(FM.C.divider)
            Text("비슷한 선수").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
            Text(markdown: "능력치의 **모양**이 닮은 순서 — 총합이 아니라 무엇을 잘하는가 기준.")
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
