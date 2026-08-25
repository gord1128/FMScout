import SwiftUI
import FMScoutKit

/// 선수단 — 최적 역할과 그 역할에서의 위치.
///
/// 1군 말고 **구단의 아래 팀도 여기서 본다.** 유스는 등번호가 없어 검색에도 스쿼드에도
/// 들어오지 않았고, 그래서 자기 구단 유망주를 확인할 데가 앱에 한 곳도 없었다. 화면을
/// 새로 만들지 않고 이 화면에 팀 전환을 붙인 이유는, 사용자가 찾을 곳이 여기이기 때문이다.
struct SquadView: View {
    let model: AppModel
    /// 어느 팀을 보고 있는가. `nil`이면 1군.
    @State private var side: UInt32?

    private var sides: [AcademySide] { model.academySides }
    private var selected: AcademySide? { sides.first { $0.teamID == side } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !sides.isEmpty { switcher }
                if let selected {
                    academy(selected)
                } else {
                    firstTeam
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
        // 세이브가 바뀌면 팀 번호가 그대로일 이유가 없다. 없는 팀을 고른 채로 두면 빈 표가 뜬다.
        .task(id: model.snapshot?.date) {
            if side != nil && selected == nil { side = nil }
        }
    }

    private var switcher: some View {
        HStack(spacing: 6) {
            Chip(text: "1군 \(model.plan?.entries.count ?? 0)명", selected: side == nil) {
                side = nil
            }
            ForEach(sides) { s in
                Chip(text: "\(s.label) \(s.players.count)명", selected: side == s.teamID) {
                    side = s.teamID
                }
            }
        }
    }

    // ── 1군 ─────────────────────────────────────────────────────────────────

    private var firstTeam: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    UppercaseLabel(text: "#").frame(width: 34, alignment: .leading)
                    UppercaseLabel(text: "선수").frame(maxWidth: .infinity, alignment: .leading)
                    SortHandle(title: "나이", active: sort == .age, alignment: .leading) {
                        sort = .age
                    }
                    .frame(width: 52)
                    UppercaseLabel(text: "역할").frame(width: 150, alignment: .leading)
                    SortHandle(title: "적합도", active: sort == .score) { sort = .score }
                        .frame(width: 92)
                    SortHandle(title: "성장", active: sort == .growth) { sort = .growth }
                        .frame(width: 56)
                    SortHandle(title: "주급", active: sort == .value) { sort = .value }
                        .frame(width: 84)
                }
                .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.dividerStrong).frame(height: 1)
                }
                ForEach(entries, id: \.player.id) { e in
                    SquadRow(model: model, entry: e)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(FM.C.divider).frame(height: 1)
                        }
                }
            }
        }
    }

    /// 어느 열로 세울까. 스탯·검색과 같은 손놀림을 쓴다 — **나이만 오름차순이 기본**이다.
    @State private var sort: AppModel.HitSort = .score

    private var entries: [TransferPlan.Entry] {
        let all = model.plan?.entries ?? []
        switch sort {
        case .score: return all.sorted { $0.percentile > $1.percentile }
        case .age: return all.sorted { ($0.age ?? .max) < ($1.age ?? .max) }
        case .growth: return all.sorted { ($0.growth ?? -.infinity) > ($1.growth ?? -.infinity) }
        case .value: return all.sorted { $0.player.weeklyWage > $1.player.weeklyWage }
        }
    }

    // ── 아래 팀 ──────────────────────────────────────────────────────────────

    private func academy(_ s: AcademySide) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // 이 표를 어떻게 읽어야 하는지 먼저 말한다. 열여섯 살의 오늘 점수는 그 자체로는
            // 아무것도 뜻하지 않아서, 기준을 모르면 전부 "형편없는 선수"로 읽힌다.
            Text("적합도는 오늘, 성장 후는 성장이 끝난 뒤입니다. "
                 + "판정은 그 역할 1군 주전 다음에 언제 닿는지이고, 여섯 해까지만 셉니다.")
                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                .fixedSize(horizontal: false, vertical: true)

            Card(padding: 0) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        UppercaseLabel(text: "선수").frame(maxWidth: .infinity, alignment: .leading)
                        UppercaseLabel(text: "나이").frame(width: 52, alignment: .leading)
                        UppercaseLabel(text: "역할").frame(width: 150, alignment: .leading)
                        UppercaseLabel(text: "적합도").frame(width: 92, alignment: .trailing)
                        UppercaseLabel(text: "성장 후").frame(width: 64, alignment: .trailing)
                        UppercaseLabel(text: "1군 판정").frame(width: 116, alignment: .trailing)
                    }
                    .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 6)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(FM.C.dividerStrong).frame(height: 1)
                    }
                    if s.players.isEmpty {
                        Text("이 팀에서 역할을 잴 수 있는 선수가 없습니다")
                            .font(FM.F.sans(13)).foregroundStyle(FM.C.inkFaint)
                            .padding(20)
                    }
                    ForEach(s.players) { p in
                        AcademyRow(model: model, prospect: p)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(FM.C.divider).frame(height: 1)
                            }
                    }
                }
            }
        }
    }
}

struct SquadRow: View {
    let model: AppModel
    let entry: TransferPlan.Entry
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            Text(entry.player.squadNumber.map { "\($0)" } ?? "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkGhost)
                .frame(width: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.player.displayName)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text(entry.player.nationality ?? "")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.age.map { "\($0)세" } ?? "—")
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 52, alignment: .leading)
            Text(entry.role.koreanName)
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 150, alignment: .leading).lineLimit(1)
            // **숫자와 막대는 다른 값이다** — 숫자는 적합도 원값, 막대는 견주는 무리 안에서의
            // 백분위다. 34pt 막대로는 79.6과 70.7이 같은 길이로 보여서 자리만 차지했다.
            // 스탯 표와 같은 어법으로 맞춘다: 원값 하나 + 그 아래 백분위 트랙.
            VStack(alignment: .trailing, spacing: 4) {
                Text(String(format: "%.1f", entry.score))
                    .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                    .lineLimit(1).fixedSize()
                Bar(value: entry.percentile / 100, height: 4).frame(width: 64)
            }
            .frame(width: 92, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("적합도")
            .accessibilityValue(String(format: "%.1f, 상위 %d 백분위",
                                       entry.score, Int(entry.percentile.rounded())))
            // 잠재 능력이 아니라 성장 여지. 이 컬럼이 디자인의 '잠재'를 대신한다.
            Text(entry.growth.map { String(format: "↗%.1f", $0) } ?? "—")
                .font(FM.F.mono(13))
                .foregroundStyle(entry.growth == nil ? FM.C.neutralBar : FM.C.accent)
                .frame(width: 56, alignment: .trailing)
            Text(model.wage(entry.player.weeklyWage))
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted).lineLimit(1).fixedSize()
                .frame(width: 84, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .onHover { hovering = $0 }
        // 행이 강조까지 되면서 아무 데도 가지 않으면 고장으로 읽힌다. 검색·숏리스트와 같이
        // 상세로 보낸다 — 선수단은 자기 선수를 보는 화면이라 여기가 제일 많이 눌린다.
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = entry.player }
        .help(entry.reasons.joined(separator: "\n"))
    }
}

struct AcademyRow: View {
    let model: AppModel
    let prospect: AcademyProspect
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(prospect.player.displayName)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text(prospect.player.nationality ?? "")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(prospect.age.map { "\($0)세" } ?? "—")
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 52, alignment: .leading)
            Text(prospect.role.koreanName)
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 150, alignment: .leading).lineLimit(1)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Bar(value: prospect.percentile / 100).frame(width: 34)
                Text(String(format: "%.1f", prospect.score))
                    .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                    .lineLimit(1).fixedSize()
            }
            .frame(width: 92, alignment: .trailing)
            // 성장 여지가 아니라 도달점을 적는다. 유스는 오늘 점수가 낮은 것이 정상이라,
            // 얼마 오르는지보다 어디까지 가는지가 판단할 값이다.
            Text(String(format: "%.1f", prospect.grown))
                .font(FM.F.mono(13))
                .foregroundStyle(prospect.growth > 0 ? FM.C.accent : FM.C.inkFaint)
                .frame(width: 64, alignment: .trailing)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                StatusPill(text: prospect.verdict, tone: tone)
            }
            .frame(width: 116, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .onHover { hovering = $0 }
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = prospect.player }
    }

    private var tone: StatusPill.Tone {
        switch prospect.readiness {
        case .now: .ok
        case .afterGrowth: .warn
        case .notSoon, .unknown: .neutral
        }
    }
}
