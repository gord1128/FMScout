import SwiftUI
import FMScoutKit

/// 전술 — 쓰는 포메이션과 자리별 역할을 직접 적는다.
///
/// FM 안의 전술을 읽어 오지 않는다. 메모리에서 찾지 못했고, 찾더라도 경기마다 바뀌는 것을
/// 따라가기 어렵다. **틀리면 사용자가 고칠 수 있는 쪽**이 조용히 틀린 기본값보다 낫다.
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
                     ? "지금은 포지션마다 표준 역할로 재고 있습니다. 전술을 넣으면 **그 자리에 실제로 시킬 역할**로 선수를 평가하고, 영입 후보도 그 역할 기준으로 찾습니다."
                     : "선수 평가와 영입 후보가 이 전술의 역할 기준으로 계산됩니다. 전술이 쓰지 않는 자리는 진단에서 빠집니다.")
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
                Text("고른 뒤 자리마다 역할을 바꿀 수 있습니다.")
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
                    UppercaseLabel(text: "자리").frame(width: 120, alignment: .leading)
                    UppercaseLabel(text: "역할").frame(width: 220, alignment: .leading)
                    UppercaseLabel(text: "지금 이 자리 최고")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    UppercaseLabel(text: "적합도").frame(width: 70, alignment: .trailing)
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
            Text(slot.position.koreanName)
                .font(FM.F.mono(13)).foregroundStyle(FM.C.ink)
                .frame(width: 120, alignment: .leading)

            Picker("", selection: Binding(
                get: { slot.roleID },
                set: { newID in
                    guard var t = model.tactic else { return }
                    t.slots[index].roleID = newID
                    model.tactic = t
                })) {
                ForEach(Role.roles(for: slot.position), id: \.id) { r in
                    Text(r.koreanName).tag(r.id)
                }
            }
            .labelsHidden().frame(width: 210, alignment: .leading)

            Text(best.map { "\($0.player.displayName)" } ?? "소화 가능한 선수 없음")
                .font(FM.F.sans(13))
                .foregroundStyle(best == nil ? FM.C.danger : FM.C.ink2)
                .frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)

            Text(best.map { String(format: "%.1f", $0.score) } ?? "—")
                .font(FM.F.mono(14, .semibold))
                .foregroundStyle(best == nil ? FM.C.neutralBar : FM.C.ink)
                .frame(width: 70, alignment: .trailing).fixedSize()
        }
        .padding(.horizontal, 20).padding(.vertical, 11)
    }

    /// 이 자리·이 역할에 지금 가장 맞는 우리 선수. 전술을 바꾸면 바로 바뀌므로
    /// 역할 선택의 결과를 즉시 볼 수 있다.
    private func bestPlayer(for slot: Tactic.Slot) -> (player: Player, score: Double)? {
        guard let squad = model.snapshot?.squad else { return nil }
        let role = slot.role
        return squad
            .filter { $0.familiarity(slot.position).isPlayable }
            .map { ($0, $0.rating(for: role).score) }
            .max { $0.1 < $1.1 }
            .map { (player: $0.0, score: $0.1) }
    }
}
