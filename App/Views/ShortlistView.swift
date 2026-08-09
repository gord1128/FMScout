import SwiftUI
import FMScoutKit

/// 숏리스트 — 248px 목록 사이드바 + 표.
///
/// 디자인의 "스카우팅 진행률" 컬럼은 없다. FM의 스카우트 지식 수준을 메모리에서 찾지
/// 못했고, 늘 같은 값을 보여 주는 칸은 없는 칸보다 나쁘다.
struct ShortlistView: View {
    @Bindable var model: AppModel
    @State private var newListName = ""

    private var list: Shortlist? { model.activeShortlist }

    var body: some View {
        HStack(spacing: 0) {
            lists
            table
        }
        .background(FM.C.appBG)
    }

    private var lists: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("목록").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                .padding(.bottom, 6)
            ForEach(model.shortlists) { l in
                Button { model.activeShortlistID = l.id } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text(l.name)
                            .font(FM.F.sans(13, l.id == list?.id ? .semibold : .regular))
                            .foregroundStyle(l.id == list?.id ? FM.C.accent : FM.C.ink2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        Text("\(l.entries.count)")
                            .font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(l.id == list?.id ? FM.C.accentSoft : .clear,
                                in: RoundedRectangle(cornerRadius: FM.R.button))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 6) {
                TextField("새 목록", text: $newListName)
                    .textFieldStyle(.plain).font(FM.F.sans(13))
                    .onSubmit { model.addShortlist(named: newListName); newListName = "" }
                Button("+") { model.addShortlist(named: newListName); newListName = "" }
                    .buttonStyle(.plain).foregroundStyle(FM.C.accent)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                .stroke(FM.C.border, lineWidth: 1))
            Spacer()
        }
        .padding(20)
        .frame(width: 248)
        .background(FM.C.surface)
        .overlay(alignment: .trailing) { Rectangle().fill(FM.C.border).frame(width: 1) }
    }

    private var table: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(list?.name ?? "—")
                        .font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
                    Text(summary).font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                }
                Spacer()
            }
            .padding(.horizontal, 24).padding(.vertical, 20)
            .background(FM.C.surface)
            .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }

            if let list, !list.entries.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(list.entries) { e in
                            if let p = model.player(id: e.playerID) {
                                ShortlistRow(model: model, player: p, entry: e)
                                    .overlay(alignment: .bottom) {
                                        Rectangle().fill(FM.C.divider).frame(height: 1)
                                    }
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Text("비어 있습니다").font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                    Text("선수 검색이나 영입 후보에서 별을 누르면 여기 담깁니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var summary: String {
        guard let list else { return "" }
        let players = list.entries.compactMap { model.player(id: $0.playerID) }
        let total = players.reduce(0) { $0 + $1.guideValue }
        return "\(list.entries.count)명"
            + (total > 0 ? " · 가이드가 합계 £\(total / 1_000_000)M" : "")
    }
}

struct ShortlistRow: View {
    let model: AppModel
    let player: Player
    let entry: Shortlist.Entry
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text("\(player.club ?? "무소속") · "
                     + (model.snapshot?.age(of: player).map { "\($0)세" } ?? ""))
                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(player.bestPosition?.koreanName ?? "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 92, alignment: .leading)
            Text(player.guideValue > 0 ? "£\(player.guideValue / 1_000_000)M" : "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 84, alignment: .trailing).fixedSize()

            Picker("", selection: Binding(
                get: { entry.stage },
                set: { model.setStage($0, for: entry.playerID) })) {
                ForEach(Shortlist.Stage.allCases, id: \.self) {
                    Text($0.koreanName).tag($0)
                }
            }
            .labelsHidden().frame(width: 130)

            Text(player.bestRole().map { String(format: "%.1f", $0.score) } ?? "—")
                .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                .frame(width: 62, alignment: .trailing).fixedSize()

            Button {
                model.toggleShortlist(player)
            } label: {
                Image(systemName: "star.slash").foregroundStyle(FM.C.neutralBar)
            }
            .buttonStyle(.plain).help("목록에서 빼기")
            .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 24).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = player }
        .onHover { hovering = $0 }
    }
}
