import SwiftUI
import FMScoutKit

/// 선수단 — 최적 역할과 그 역할에서의 위치.
struct SquadView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            Card(padding: 0) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        UppercaseLabel(text: "#").frame(width: 34, alignment: .leading)
                        UppercaseLabel(text: "선수").frame(maxWidth: .infinity, alignment: .leading)
                        UppercaseLabel(text: "나이").frame(width: 52, alignment: .leading)
                        UppercaseLabel(text: "역할").frame(width: 150, alignment: .leading)
                        UppercaseLabel(text: "적합도").frame(width: 92, alignment: .trailing)
                        UppercaseLabel(text: "성장").frame(width: 56, alignment: .trailing)
                        UppercaseLabel(text: "주급").frame(width: 84, alignment: .trailing)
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
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }

    private var entries: [TransferPlan.Entry] {
        (model.plan?.entries ?? []).sorted { $0.percentile > $1.percentile }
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
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Bar(value: entry.percentile / 100).frame(width: 34)
                Text(String(format: "%.1f", entry.score))
                    .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                .lineLimit(1).fixedSize()
            }
            .frame(width: 92, alignment: .trailing)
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
