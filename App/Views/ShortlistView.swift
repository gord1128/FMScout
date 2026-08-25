import SwiftUI
import FMScoutKit

/// 숏리스트 — 248px 목록 사이드바 + 표.
///
/// 디자인의 "스카우팅 진행률" 컬럼은 없다. FM의 스카우트 지식 수준을 메모리에서 찾지
/// 못했고, 늘 같은 값을 보여 주는 칸은 없는 칸보다 나쁘다.
struct ShortlistView: View {
    @Bindable var model: AppModel
    @State private var newListName = ""
    @Environment(\.confirm) private var confirm

    private var list: Shortlist? { model.activeShortlist }

    var body: some View {
        HStack(spacing: 0) {
            lists
            table
        }
        .background(FM.C.appBG)
    }

    /// 지우기 전에 묻는다. **비어 있어도 묻는다** — 되돌릴 수 없는 것은 마찬가지고,
    /// 사양이 그렇게 정했다. 다만 없는 선수를 세지는 않는다.
    private func ask(_ l: Shortlist) {
        // 이름이 길어도 대화상자가 넓어지거나 제목이 세 줄이 되면 안 된다.
        let name = l.name.count > 24 ? l.name.prefix(24) + "…" : l.name[...]
        confirm(FMConfirm(
            title: "「\(name)」 목록을 지울까요?",
            message: l.entries.isEmpty
                ? FMConfirm.message("비어 있는 목록입니다.")
                : FMConfirm.message(
                    "담아 둔 선수 \(l.entries.count)명이 함께 지워집니다.",
                    "선수 자체는 게임에 그대로 있고, 다른 목록에도 담아 두었다면 그쪽은 남습니다."),
            verb: "지우기",
            accessibilityVerb: "\(l.name) 목록 지우기",
            action: { model.deleteShortlist(l.id) }))
    }

    /// 이름이 있을 때만 만든다. 킷이 빈 이름을 「새 목록」으로 채워 주지만,
    /// 그건 이름을 안 지은 것이지 「새 목록」이라고 지은 것이 아니다.
    private func addList() {
        let name = newListName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        model.addShortlist(named: name)
        newListName = ""
    }

    private var lists: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("목록").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                .padding(.bottom, 6)
            // 줄 전체가 Button이면 그 안의 지우기 단추가 눌리지 않는다. 같은 파일의
            // `ShortlistRow`처럼 줄은 탭으로 고르고, 단추는 진짜 단추로 둔다.
            ForEach(model.shortlists) { l in
                ListRow(list: l,
                        selected: l.id == list?.id,
                        canDelete: model.canDeleteShortlist,
                        select: { model.activeShortlistID = l.id },
                        delete: { ask(l) })
            }
            if model.shortlistSaveFailed {
                Text("목록을 저장하지 못했습니다. 앱을 껐다 켜면 최근 변경이 사라집니다.")
                    .font(FM.F.meta).foregroundStyle(FM.C.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            HStack(spacing: 6) {
                TextField("새 목록", text: $newListName)
                    .textFieldStyle(.plain).font(FM.F.sans(13))
                    .onSubmit(addList)
                // 빈 칸으로 눌러도 만들어져서 「새 목록」이라는 이름의 목록이 생겼다 —
                // 이름 칸의 안내 문구와 같은 이름이라 둘을 헷갈리게 만든다.
                // `.buttonStyle(.plain)` 은 비활성을 스스로 그리지 않으므로 투명도로 말한다.
                Button("+", action: addList)
                    .disabled(newListName.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(newListName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.35 : 1)
                    .accessibilityLabel("새 목록 만들기")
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
                                ShortlistRow(model: model, player: p, entry: e,
                                             listID: list.id)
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
                    Text("어느 화면에서든 선수 옆의 별을 누르면 이 목록에 담깁니다.")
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
            + (total > 0 ? " · 가이드 가치 합계 \(model.money(total))" : "")
    }
}

/// 사이드바의 목록 한 줄.
private struct ListRow: View {
    let list: Shortlist
    let selected: Bool
    let canDelete: Bool
    let select: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(list.name)
                .font(FM.F.sans(13, selected ? .semibold : .regular))
                .foregroundStyle(selected ? FM.C.accent : FM.C.ink2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Text("\(list.entries.count)")
                .font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
            // 자리는 늘 잡아 둔다. 마우스가 지날 때만 자리가 생기면 이름과 개수가
            // 그때마다 밀린다.
            Button(action: delete) {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundStyle(canDelete ? FM.C.inkFaint : FM.C.inkGhost)
            }
            .buttonStyle(.plain)
            .disabled(!canDelete)
            .opacity(hovering ? 1 : 0)
            .fmTooltip(canDelete ? "목록 지우기" : "마지막 목록은 지울 수 없습니다")
            .frame(width: 14)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? FM.C.accentSoft : .clear,
                    in: RoundedRectangle(cornerRadius: FM.R.button))
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .onHover { hovering = $0 }
        // 마우스를 올려야만 보이는 것은 오른쪽 단추로도 닿아야 한다.
        .contextMenu {
            Button("목록 지우기", role: .destructive, action: delete).disabled(!canDelete)
        }
    }
}

struct ShortlistRow: View {
    let model: AppModel
    let player: Player
    let entry: Shortlist.Entry
    /// **보고 있는 목록.** 여기서 빼는 것은 이 목록에서 빼는 것이지, 담긴 곳 전부에서
    /// 빼는 것이 아니다 — 한 선수가 여러 목록에 담길 수 있다.
    let listID: UUID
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
            Text(player.guideValue > 0 ? model.money(player.guideValue) : "—")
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
                model.toggleShortlist(player, in: listID)
            } label: {
                Image(systemName: "star.slash").foregroundStyle(FM.C.neutralBar)
            }
            .buttonStyle(.plain).fmTooltip("이 목록에서 빼기")
            .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 24).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = player }
        .onHover { hovering = $0 }
    }
}
