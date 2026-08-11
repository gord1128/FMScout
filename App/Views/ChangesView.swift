import SwiftUI
import FMScoutKit

/// 변화 — 스냅샷 둘을 견준 결과.
struct ChangesView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                if let d = model.diff {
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
                        if !c.attributes.isEmpty {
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
