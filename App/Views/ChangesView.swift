import SwiftUI
import FMScoutKit

/// 변화 — 스냅샷 둘을 견준 결과.
struct ChangesView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                if let d = model.diff {
                    // **어느 두 벌을 견줬는지 화면에 없었다.** 이 화면의 정의가 「스냅샷 두 개
                    // 비교」인데 「성장 10명」밖에 없어서, +1.8이 하루치인지 두 달치인지
                    // 알 수 없었다. 숫자를 읽으려면 기간이 먼저다.
                    if let from = d.from, let to = d.to {
                        HStack(spacing: 8) {
                            Text("\(String(describing: from)) → \(String(describing: to))")
                                .font(FM.F.mono(13)).foregroundStyle(FM.C.ink)
                            if let days = d.daysApart {
                                Text("인게임 \(days)일")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            }
                            Spacer(minLength: 8)
                            Text("기준을 바꾸려면 게임 연결에서 스냅샷을 여세요")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(FM.C.sunken, in: RoundedRectangle(cornerRadius: FM.R.input))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.input)
                            .stroke(FM.C.borderSoft, lineWidth: 1))
                    }
                    if !d.improved.isEmpty { changeCard("성장", d.improved, up: true) }
                    if !d.declined.isEmpty { changeCard("하락", d.declined, up: false) }
                    if !d.arrivals.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("신규 \(d.arrivals.count)명")
                                    .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                                Text("지난 스냅샷에 없던 선수 — 유스 입단이나 뉴젠입니다")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                                ForEach(d.arrivals.prefix(12), id: \.id) { p in
                                    HStack {
                                        Text(p.displayName).font(FM.F.body).foregroundStyle(FM.C.ink2)
                                        Spacer()
                                        // CA 원값은 내지 않는다 — 역할 안에서의 적합도로 말한다.
                                        // 역할을 못 매기면 칸을 0으로 채우지 않고 비운다.
                                        Text(p.bestRole().map { String(format: "%.1f", $0.score) } ?? "—")
                                            .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                                    }
                                }
                            }
                        }
                    }
                    if !d.moves.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("이동 \(d.moves.count)명")
                                    .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                                ForEach(Array(d.moves.enumerated()), id: \.offset) { _, m in
                                    HStack {
                                        Text(m.player.displayName).font(FM.F.body)
                                            .foregroundStyle(FM.C.ink2)
                                        Spacer()
                                        Text("\(m.fromClub ?? "무소속") → \(m.toClub ?? "무소속")")
                                            .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                                    }
                                }
                            }
                        }
                    }
                    if Self.hasUntranslatedName(d) {
                        Text("이름이 한글과 라틴으로 섞여 있는 것은 잘못된 것이 아닙니다 — "
                             + "게임이 만든 선수(유스·뉴젠)에는 한글 표기가 없어 원문 그대로 나옵니다.")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("비교할 스냅샷이 없습니다")
                                .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                            Text("""
                            성장 추적은 서로 다른 인게임 날짜의 스냅샷이 둘 이상 있어야 합니다.
                            게임을 진행한 뒤 덤프를 다시 뜨면 자동으로 쌓입니다.
                            """)
                            .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }

    /// 한글 표기가 없는 선수가 이 화면에 섞여 있는가.
    ///
    /// 게임이 만든 선수는 표기를 지어낼 수 없어 원문 그대로 나온다. 한 목록에서 표기가
    /// 갈리면 자료가 깨진 것처럼 보이므로, **실제로 섞였을 때만** 그 사실을 한 번 말한다.
    private static func hasUntranslatedName(_ d: SnapshotDiff) -> Bool {
        func isLatin(_ name: String) -> Bool {
            !name.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
        }
        let shown = d.improved.prefix(12) + d.declined.prefix(12)
        return shown.contains { isLatin($0.player.displayName) }
    }

    private func changeCard(_ title: String, _ changes: [SnapshotDiff.Change],
                            up: Bool) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(title) \(changes.count)명")
                    .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                ForEach(Array(changes.prefix(12).enumerated()), id: \.offset) { _, c in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 10) {
                            Text(c.player.displayName)
                                .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                            Text(c.age.map { "\($0)세" } ?? "").font(FM.F.meta)
                                .foregroundStyle(FM.C.inkFaint)
                            Spacer(minLength: 8)
                            Text(String(format: "%.1f → %.1f", c.before, c.after))
                                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                            Text(String(format: "%+.1f", c.delta))
                                .font(FM.F.mono(13, .semibold))
                                .foregroundStyle(up ? FM.C.accent : FM.C.danger)
                        }
                        // 대부분의 줄은 왜 움직였는지 말하는데 어떤 줄은 그 줄이 통째로
                        // 없었다. 점수만 바뀌고 능력치는 그대로인 경우인데, 말해 주지
                        // 않으면 자료가 빠진 것처럼 보인다.
                        if c.attributes.isEmpty {
                            Text("능력치는 그대로입니다")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        } else {
                            Text(c.attributes.prefix(4)
                                .map { "\($0.attribute.koreanName) \($0.before)→\($0.after)" }
                                .joined(separator: " · "))
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
