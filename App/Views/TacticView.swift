import SwiftUI
import FMScoutKit

/// 전술 — 쓰는 포메이션과 자리별 역할을 직접 적는다.
///
/// FM 안의 전술을 읽어 오지 않는다. 메모리에서 찾지 못했고, 찾더라도 경기마다 바뀌는 것을
/// 따라가기 어렵다. **틀리면 사용자가 고칠 수 있는 쪽**이 조용히 틀린 기본값보다 낫다.
///
/// FM26은 듀티를 없애고 역할을 **공격 시 / 수비 시** 두 벌로 나눴고 포메이션도 둘이다.
/// 그래서 한 줄이 한 자리가 아니라 **한 사람**이다 — 그 사람이 공을 가졌을 때 어디서 무엇을
/// 하고, 잃었을 때 어디로 내려가 무엇을 하는지를 한 줄에서 본다.
struct TacticView: View {
    @Bindable var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                intro
                if let tactic = model.tactic {
                    editor(tactic)
                } else {
                    presets
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }

    private var intro: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("쓰는 전술을 알려 주세요").font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                Text(model.tactic == nil
                     ? "지금은 자리마다 표준 역할로 재고 있습니다. 전술을 넣으면 그 자리에 실제로 시킬 역할로 선수를 평가하고, 영입 후보도 그 역할 기준으로 찾습니다."
                     : "선수 평가와 영입 후보가 이 전술의 공격 시 역할 기준으로 계산됩니다. 수비 시 역할은 함께 보여 주되 순위에는 넣지 않습니다 — 속성 두셋으로 정의돼 있어 점수가 거칩니다.")
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                if model.tactic != nil {
                    Button("전술 지우기") { model.tactic = nil }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.danger)
                }
            }
        }
    }

    private var presets: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("포메이션 고르기").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text("고른 뒤 자리마다 역할을 바꿀 수 있습니다. 수비 시 형태는 비워 두면 공격 시와 같은 자리로 봅니다.")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                HStack(spacing: 10) {
                    ForEach(Tactic.presets) { p in
                        Button {
                            // 프리셋을 그대로 쓰지 않고 새 id로 복사한다 — 사용자의 전술이지
                            // 프리셋 자체가 아니다.
                            model.tactic = Tactic(name: p.name, slots: p.slots)
                        } label: {
                            Text(p.name)
                                .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.accent)
                                .padding(.horizontal, 18).padding(.vertical, 12)
                                .background(FM.C.accentSoft,
                                            in: RoundedRectangle(cornerRadius: FM.R.button))
                                .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                                    .stroke(FM.C.accentBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func editor(_ tactic: Tactic) -> some View {
        Card(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(tactic.name).font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                    Spacer()
                    Text("\(tactic.slots.count)자리")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)

                HStack(spacing: 0) {
                    UppercaseLabel(text: "공격 시").frame(width: 300, alignment: .leading)
                    UppercaseLabel(text: "수비 시").frame(width: 300, alignment: .leading)
                    UppercaseLabel(text: "이 자리 최고")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    UppercaseLabel(text: "공/수").frame(width: 96, alignment: .trailing)
                }
                .padding(.horizontal, 20).padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.dividerStrong).frame(height: 1)
                }

                ForEach(Array(tactic.slots.enumerated()), id: \.element.id) { i, slot in
                    slotRow(index: i, slot: slot)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(FM.C.divider).frame(height: 1)
                        }
                }
            }
        }
    }

    private func slotRow(index: Int, slot: Tactic.Slot) -> some View {
        let best = bestPlayer(for: slot)
        return HStack(spacing: 0) {
            // ── 공격 시 ──
            HStack(spacing: 8) {
                Text(slot.position.koreanName)
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
                    .frame(width: 72, alignment: .leading)
                RolePicker(title: slot.role(in: .inPossession).koreanName,
                           options: Role.roles(for: slot.position, phase: .inPossession),
                           selected: slot.role(in: .inPossession).id) { newID in
                    // 공격 시 역할은 비울 수 없다 — 전술의 뼈대다.
                    if let newID { edit(index) { $0.roleID = newID } }
                }
            }
            .frame(width: 300, alignment: .leading)

            // ── 수비 시 ──
            HStack(spacing: 8) {
                PositionPicker(position: slot.position(in: .outOfPossession),
                               isInherited: slot.oopPosition == nil) { newPos in
                    edit(index) {
                        $0.oopPosition = newPos == slot.position ? nil : newPos
                        // 자리를 옮기면 이전 자리의 수비 역할은 더 이상 뜻이 없다.
                        $0.oopRoleID = nil
                    }
                }
                RolePicker(title: slot.role(in: .outOfPossession).koreanName,
                           options: Role.roles(for: slot.position(in: .outOfPossession),
                                               phase: .outOfPossession),
                           selected: slot.oopRoleID) { newID in
                    edit(index) { $0.oopRoleID = newID }
                }
            }
            .frame(width: 300, alignment: .leading)

            Text(best.map(\.player.displayName) ?? "소화 가능한 선수 없음")
                .font(FM.F.sans(13))
                .foregroundStyle(best == nil ? FM.C.danger : FM.C.ink2)
                .frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)

            if let best {
                HStack(spacing: 6) {
                    Text(String(format: "%.1f", best.fit.inPossession.score))
                        .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                    Text(String(format: "%.0f", best.fit.outOfPossession.score))
                        .font(FM.F.mono(12))
                        .foregroundStyle(best.fit.defensivelyExposed ? FM.C.warn : FM.C.inkGhost)
                }
                .frame(width: 96, alignment: .trailing)
                .help(best.fit.defensivelyExposed
                      ? "공을 잃었을 때 이 자리가 약해집니다"
                      : "공격 시 / 수비 시 적합도")
            } else {
                Text("—").font(FM.F.mono(14)).foregroundStyle(FM.C.neutralBar)
                    .frame(width: 96, alignment: .trailing)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 11)
    }

    private func edit(_ index: Int, _ change: (inout Tactic.Slot) -> Void) {
        guard var t = model.tactic else { return }
        change(&t.slots[index])
        model.tactic = t
    }

    /// 이 자리에 지금 가장 맞는 우리 선수. 공격 시 역할로 고르고, 두 국면 점수를 함께 낸다 —
    /// 역할을 바꾸면 바로 바뀌므로 선택의 결과를 그 자리에서 볼 수 있다.
    private func bestPlayer(for slot: Tactic.Slot) -> (player: Player, fit: SlotFit)? {
        guard let squad = model.snapshot?.squad else { return nil }
        return squad
            .filter { $0.familiarity(slot.position).isPlayable }
            .map { ($0, $0.fit(in: slot)) }
            .max { $0.1.inPossession.score < $1.1.inPossession.score }
            .map { (player: $0.0, fit: $0.1) }
    }
}

/// 역할 고르개.
///
/// `Picker`는 이 앱 안에서 아무것도 그리지 않는다 — 통화 전환과 상단 바 더보기에서 같은 벽에
/// 부딪혔다. 버튼과 팝오버로 직접 만든다.
struct RolePicker: View {
    let title: String
    let options: [Role]
    /// 지금 고른 역할. `nil`이면 "정하지 않음"(그 자리의 기본값을 쓴다)이 선택된 상태다.
    var selected: String?
    let onPick: (String?) -> Void

    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: 5) {
                Text(title).font(FM.F.sans(13))
                    .foregroundStyle(selected == nil ? FM.C.inkFaint : FM.C.ink)
                    .lineLimit(1)
                Text("▾").font(FM.F.sans(9)).foregroundStyle(FM.C.inkGhost)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FM.C.sunken, in: RoundedRectangle(cornerRadius: FM.R.chip))
            .overlay(RoundedRectangle(cornerRadius: FM.R.chip).stroke(FM.C.border, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                if selected != nil {
                    row(text: "정하지 않음", isOn: false) { onPick(nil); open = false }
                    Divider().overlay(FM.C.borderSoft)
                }
                ForEach(options, id: \.id) { r in
                    row(text: r.koreanName, isOn: r.id == selected) {
                        onPick(r.id); open = false
                    }
                }
            }
            .padding(.vertical, 6)
            .frame(width: 230)
            // 팝오버는 시스템 반투명 위에 그려진다 — 바탕을 칠하지 않으면 글자가 묻힌다.
            .background(FM.C.surface)
        }
    }

    private func row(text: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(text).font(FM.F.sans(13, isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? FM.C.accent : FM.C.ink)
                Spacer(minLength: 16)
            }
            .padding(.horizontal, 14).padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 수비 시 자리 고르개. 공격 시와 같으면 흐리게 둔다 — 대부분은 안 바꾸기 때문이다.
struct PositionPicker: View {
    let position: Position
    let isInherited: Bool
    let onPick: (Position) -> Void

    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            Text(position.koreanName)
                .font(FM.F.mono(12))
                .foregroundStyle(isInherited ? FM.C.inkGhost : FM.C.ink)
                .frame(width: 72, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isInherited ? "공격 시와 같은 자리 — 누르면 바꿉니다" : "수비 시 이 자리로 내려옵니다")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Position.allCases, id: \.self) { p in
                    Button {
                        onPick(p); open = false
                    } label: {
                        HStack {
                            Text(p.koreanName)
                                .font(FM.F.sans(13, p == position ? .semibold : .regular))
                                .foregroundStyle(p == position ? FM.C.accent : FM.C.ink)
                            Spacer(minLength: 16)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
            .frame(width: 150)
            .background(FM.C.surface)
        }
    }
}
