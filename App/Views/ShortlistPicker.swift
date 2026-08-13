import SwiftUI
import FMScoutKit

/// 선수를 관심 목록에 담는 자리. 핸드오프 `2n` C절.
///
/// **목록이 하나면 팝오버를 열지 않는다.** 고를 것이 없는데 창을 여는 것은 한 번 더
/// 누르게 하는 일일 뿐이다. 둘 이상일 때만 어디에 담을지 고르게 한다 — 그전에는 보고 있던
/// 목록에 말없이 넣었는데, 검색 화면에서 별을 누르는 사람은 자기가 관심 선수 화면에서
/// 어느 목록을 보고 있었는지 알지 못한다. 담기긴 했는데 어디에 담겼는지 모르는 상태가 된다.
///
/// **`.popover()`도 `Menu`도 쓰지 않는다.** 전자는 꼬리가 붙고 반투명이라 뒤 글자가 판을
/// 뚫고 비친다. 후자는 이 앱 안에서 아무것도 그리지 않는다(`DESIGN.md` §6). 둘 다 오버레이로
/// 직접 그린다 — 더보기 팝오버(`2b`)와 같은 방식이고, 그래서 크롬도 같다.
struct ShortlistPicker<Content: View>: View {
    let model: AppModel
    let player: Player
    /// 팝오버를 트리거의 **오른쪽 모서리**에 맞출지. 표 행의 별처럼 오른쪽 끝에 있는
    /// 트리거는 그쪽이 가깝다. 규칙은 `2b`와 같다 — 트리거에 가까운 쪽 모서리를 맞춘다.
    var alignment: HorizontalAlignment = .trailing
    @ViewBuilder var content: () -> Content

    @Environment(\.panel) private var panel
    @Environment(\.openPanelID) private var openPanelID
    /// 이 트리거의 판을 가리키는 이름표. 다른 별을 누르면 그쪽이 열리고 이쪽은 닫힌다.
    @State private var id = UUID()
    /// 창 좌표계에서 잰 내 자리. 판이 여기에 맞춰 뜬다.
    @State private var frame: CGRect = .zero

    private var isOpen: Bool { openPanelID == id }

    var body: some View {
        if model.shortlists.count <= 1 {
            Button { model.toggleShortlist(player) } label: { content() }
                .buttonStyle(.plain)
                .fmTooltip(model.isShortlisted(player) ? "관심 선수에서 빼기" : "관심 선수에 담기")
        } else {
            Button {
                if isOpen { panel.hide() } else { show() }
            } label: {
                content()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(summary)
            .accessibilityAddTraits(.isButton)
            // 판은 창 맨 위에 그려지므로, 트리거가 어디에 있는지 알려 줘야 한다.
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(FMFloating.space))
            } action: { frame = $0 }
        }
    }

    private func show() {
        let model = self.model, player = self.player
        panel.show(AnchoredPanel(id: id, anchor: frame, width: 260, align: alignment) {
            AnyView(ShortlistChoices(model: model, player: player))
        })
    }

    private var summary: String {
        let names = model.shortlistsContaining(player).map(\.name)
        return names.isEmpty ? "관심 선수에 담기"
            : "담긴 목록: \(names.joined(separator: ", "))"
    }
}

/// 팝오버 속 목록 고르기.
///
/// 크롬은 더보기 팝오버(`2b`)와 같은 값이다 — 폭만 다르다. 나란히 놓았을 때 테두리·반경·
/// 그림자가 어긋나면 같은 앱의 표면으로 보이지 않는다.
private struct ShortlistChoices: View {
    let model: AppModel
    let player: Player

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var naming = false
    @State private var newName = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("담을 목록")
                .font(FM.F.sans(12, .medium)).foregroundStyle(FM.C.inkGhost)
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 6)

            ForEach(model.shortlists) { l in
                ChoiceRow(list: l, held: model.isShortlisted(player, in: l.id)) {
                    // **팝오버는 닫히지 않는다.** 목록 여러 개에 연달아 담는 것이 이
                    // 화면의 정상 동작이다. 더보기 팝오버는 고르면 닫히지만 그쪽은
                    // 이동이고 이쪽은 편집이다.
                    model.toggleShortlist(player, in: l.id)
                }
            }

            footer
        }
        .frame(width: 260)
        .background(FM.C.surface)
        .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
        .overlay(RoundedRectangle(cornerRadius: FM.R.card)
            .stroke(FM.C.popoverBorder, lineWidth: 1))
        .shadow(color: FM.C.ink.opacity(0.16), radius: 18, y: 16)
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : -4)
        .onAppear {
            guard !reduceMotion else { shown = true; return }
            withAnimation(.easeOut(duration: 0.12)) { shown = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("담을 목록")
    }

    /// 새 목록은 여기서 바로 만든다. 대화상자를 하나 더 띄우면, 선수를 담으려던 흐름이
    /// 끊기고 만든 뒤 다시 이 팝오버를 열어야 한다.
    @ViewBuilder
    private var footer: some View {
        Divider().overlay(FM.C.divider)
        if naming {
            TextField("목록 이름", text: $newName)
                .textFieldStyle(.plain).font(FM.F.sans(13))
                .focused($nameFocused)
                .onSubmit(create)
                .onExitCommand { naming = false; newName = "" }
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(FM.C.sunken)
                .onAppear { nameFocused = true }
        } else {
            Button { naming = true } label: {
                Text("+ 새 목록 만들기")
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.accent)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FM.C.sunken)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// 만들자마자 이 선수를 담는다 — 목록을 만들려고 연 창이 아니라 담으려고 연 창이다.
    private func create() {
        model.addShortlist(named: newName)
        if let made = model.shortlists.last { model.toggleShortlist(player, in: made.id) }
        newName = ""
        naming = false
    }
}

private struct ChoiceRow: View {
    let list: Shortlist
    let held: Bool
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Text(list.name)
                    .font(FM.F.sans(14, held ? .semibold : .regular))
                    .foregroundStyle(held ? FM.C.accent : FM.C.ink)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 8)
                // 0을 그리지 않는다. 담긴 것이 없는 목록은 `—`다.
                Text(list.entries.isEmpty ? "—" : "\(list.entries.count)")
                    .font(FM.F.mono(12)).monospacedDigit()
                    .foregroundStyle(held ? FM.C.accent : FM.C.inkGhost)
            }
            // 레일 3px + 간격 12px 만큼 왼쪽을 더 준다. 더보기 팝오버와 같은 값이다.
            .padding(.leading, 31).padding(.trailing, 16).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            // 담긴 표시는 레일과 틴트가 한다 — 체크 기호를 하나 더 늘리지 않는다.
            //
            // **오버레이로 건다.** 형제로 두면 도형이 세로로 무한정 늘어나 행 높이를 자기
            // 마음대로 정한다. 이 팝오버는 창 크기 제안을 받는 자리에 떠서, 형제로 뒀더니
            // 판이 창 높이만큼 자랐다. 더보기 팝오버가 같은 곳에서 한 번 겪은 일이다.
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(held ? FM.C.accent : .clear)
                    .frame(width: 3)
                    .padding(.leading, 16)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("\(list.name), \(list.entries.count)명\(held ? ", 담김" : "")")
    }

    private var background: Color {
        switch (held, hovering) {
        case (true, true):   FM.C.tintHover
        case (true, false):  FM.C.tint
        case (false, true):  FM.C.sunken
        case (false, false): .clear
        }
    }
}
