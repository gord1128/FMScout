import SwiftUI
import FMScoutKit

/// 2b — 더보기 팝오버.
///
/// 상단 바에 다 들어가지 않는 구역을 담는다. 시스템 `Menu`·`Picker`가 이 앱에서 아무것도
/// 그리지 않고, `.popover`는 화살표와 시스템 재질을 강제하므로 **창 안에 직접 띄운다** —
/// 사양이 요구하는 것(화살표 없음, 트리거 왼쪽 모서리 정렬, 불투명한 흰 바탕, 12px 반경)이
/// 그래야만 나온다.
///
/// 아이콘은 넣지 않는다. 구역 열 개에 각각 뜻이 통하는 기호를 붙이면 절반은 억지가 되고,
/// 부제가 이미 그 일을 한다.

// ── 목록 ────────────────────────────────────────────────────────────────────

struct MoreNavItem: Identifiable {
    let region: Region
    /// 항상 있다. 아이콘 대신 이것이 구역을 설명한다.
    let subtitle: String
    /// `nil`이면 그리지 않는다. **0을 넣지 않는다** — 빈 것과 셀 것이 없는 것은 다르다.
    let count: Int?
    /// 카운트를 소리로 읽을 때의 단위. 숫자만 읽히면 뜻이 없다.
    let unit: String
    var id: String { region.rawValue }
}

struct MoreNavGroup: Identifiable {
    let label: String
    let items: [MoreNavItem]
    var id: String { label }
}

/// 상단 바에서 밀려난 다섯 구역.
///
/// 사양(2b)의 그룹은 `스쿼드 / 계획 / 데이터` 였지만, 이 앱은 **이적 계획을 상단 바로
/// 올리고 전술을 내렸다**(2026-08-11 확정). 그러면 "계획"에 `변화` 하나만 남는다.
/// 전술은 사양이 이미 대안으로 적어 둔 자리(스쿼드)로 보내고, `변화`는 부제가 말하는 그대로
/// 스냅샷을 다루는 일이라 `게임 연결`과 함께 데이터로 묶었다.
@MainActor
func moreNavGroups(_ model: AppModel) -> [MoreNavGroup] {
    // 0은 그리지 않는다. 비교 트레이가 비었을 때 `0`을 달면 셀 것이 있다는 뜻이 된다.
    func positive(_ n: Int?) -> Int? { (n ?? 0) > 0 ? n : nil }

    let changeCount = model.diff.map {
        $0.improved.count + $0.declined.count
            + $0.arrivals.count + $0.departures.count + $0.moves.count
    }

    return [
        MoreNavGroup(label: "스쿼드", items: [
            MoreNavItem(region: .squad, subtitle: "1군과 아래 팀 · 역할과 주급",
                        count: positive(model.plan?.entries.count), unit: "명"),
            MoreNavItem(region: .compare, subtitle: "2–4명 나란히",
                        count: positive(model.comparing.count), unit: "명"),
            MoreNavItem(region: .tactic, subtitle: "역할과 배치 · 모든 점수의 기준",
                        count: nil, unit: ""),
        ]),
        MoreNavGroup(label: "데이터", items: [
            MoreNavItem(region: .stats, subtitle: "성적으로 줄 세우기 · 리그 안 백분위",
                        count: nil, unit: ""),
            MoreNavItem(region: .changes, subtitle: "스냅샷 두 개 비교",
                        count: positive(changeCount), unit: "건"),
            MoreNavItem(region: .snapshots, subtitle: "연결 상태 · 재정 · 스냅샷",
                        count: nil, unit: ""),
        ]),
    ]
}

// ── 트리거 ──────────────────────────────────────────────────────────────────

/// 상단 바의 더보기 버튼.
///
/// 지금 보고 있는 구역이 팝오버 안에 있으면 **버튼이 그 이름을 단다**. `더보기`라는 글자가
/// 남아 있으면 상단 바 어디에도 표시가 없어, 자기가 어디에 있는지 알 수 없게 된다.
struct MoreNavTrigger: View {
    let here: Region?
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        let active = here != nil
        Button(action: action) {
            HStack(spacing: 7) {
                Text(here?.rawValue ?? "더보기")
                    .font(FM.F.sans(14, active ? .semibold : .regular))
                Text("▾").font(FM.F.sans(11))
            }
            .foregroundStyle(active ? FM.C.accent : FM.C.inkFaint)
            .padding(.vertical, 19)
            .padding(.horizontal, active ? 11 : 0)
            .background(active ? FM.C.tint : .clear,
                        in: UnevenRoundedRectangle(topLeadingRadius: FM.R.chip,
                                                   bottomLeadingRadius: 0,
                                                   bottomTrailingRadius: 0,
                                                   topTrailingRadius: FM.R.chip))
            .overlay(alignment: .bottom) {
                Rectangle().fill(active ? FM.C.accent : .clear).frame(height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(here.map { "\($0.rawValue), 더보기 메뉴" } ?? "더보기")
        .accessibilityAddTraits(isOpen ? [.isSelected] : [])
    }
}

// ── 팝오버 ──────────────────────────────────────────────────────────────────

/// 창 안에 직접 그리는 팝오버 본체. 위치는 부모(`CommandLayout`)가 잡아 준다.
struct MoreNavPopover: View {
    let model: AppModel
    let section: Region
    let select: (Region) -> Void
    let close: () -> Void
    let openSettings: () -> Void

    /// 키보드가 짚고 있는 줄. 푸터(`설정`)는 `nil`이 아니라 마지막 자리를 차지한다.
    @State private var focus: String?
    @FocusState private var keyboardFocused: Bool

    private var groups: [MoreNavGroup] { moreNavGroups(model) }
    /// 위아래 화살표가 도는 순서. 그룹 라벨은 건너뛰고 푸터는 포함한다.
    private var order: [String] { groups.flatMap { $0.items.map(\.id) } + [Self.settingsID] }
    private static let settingsID = "__settings"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 0) {
                    Text(group.label)
                        .font(FM.F.sans(12, .medium))
                        .foregroundStyle(FM.C.inkGhost)
                        .padding(.horizontal, 16)
                        .padding(.top, 12).padding(.bottom, 6)
                    ForEach(group.items) { item in row(item) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(group.label)
                // 마지막 그룹에도 선을 둔다 — 푸터와 붙으면 설정이 목록의 일부로 읽힌다.
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.divider).frame(height: 1)
                }
            }
            footer
        }
        .frame(width: 344)
        // 팝오버는 자기 배경을 직접 칠한다. 시스템 재질 위에 그리면 밝은 팔레트의 글자가
        // 어두운 바탕에 얹힌다.
        .background(FM.C.surface)
        .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
        .overlay(RoundedRectangle(cornerRadius: FM.R.card)
            .stroke(FM.C.popoverBorder, lineWidth: 1))
        .shadow(color: FM.C.shadowPopover, radius: 18, y: 16)
        .focusable()
        .focusEffectDisabled()   // 시스템 파란 테두리가 팝오버 테두리를 덮는다.
        .focused($keyboardFocused)
        .onKeyPress(.downArrow) { move(1) }
        .onKeyPress(.upArrow) { move(-1) }
        .onKeyPress(.home) { focus = order.first; return .handled }
        .onKeyPress(.end) { focus = order.last; return .handled }
        .onKeyPress(.return) { activate() }
        .onKeyPress(.space) { activate() }
        .onKeyPress(.escape) { close(); return .handled }
        .onKeyPress(.tab) { close(); return .ignored }
        .onAppear {
            // 열릴 때 초기 위치는 지금 보고 있는 구역, 없으면 첫 줄.
            focus = order.contains(section.rawValue) ? section.rawValue : order.first
            keyboardFocused = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("더보기")
    }

    private func row(_ item: MoreNavItem) -> some View {
        let isCurrent = item.region == section
        return Button { select(item.region) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.region.rawValue)
                        .font(FM.F.sans(14, isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? FM.C.accent : FM.C.ink)
                    Text(item.subtitle)
                        .font(FM.F.sans(12))
                        .foregroundStyle(FM.C.inkGhost)
                }
                Spacer(minLength: 12)
                // 카운트가 없으면 노드 자체를 그리지 않는다. 자리만 비우는 것과 다르다.
                if let count = item.count {
                    Text("\(count)")
                        .font(FM.F.mono(12))
                        .foregroundStyle(isCurrent ? FM.C.accent : FM.C.inkGhost)
                }
            }
            .padding(.leading, 31).padding(.trailing, 16).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background(for: item.id, current: isCurrent))
            // 레일은 오버레이로 건다. 형제로 두면 도형이 세로로 무한정 늘어나 행 높이를
            // 자기 마음대로 정한다 — 오버레이는 행이 정한 높이를 그대로 받는다.
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isCurrent ? FM.C.accent : .clear)
                    .frame(width: 3)
                    .padding(.leading, 16)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { if $0 { focus = item.id } }
        .accessibilityLabel(label(for: item))
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
    }

    private var footer: some View {
        Button {
            openSettings()
            close()
        } label: {
            HStack {
                Text("설정").font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                Spacer(minLength: 12)
                Text("⌘,").font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
            }
            .padding(.horizontal, 16).padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(focus == Self.settingsID ? FM.C.divider : FM.C.sunken)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { if $0 { focus = Self.settingsID } }
    }

    /// 활성 줄은 짚어도 레일과 굵기가 변하지 않는다 — 바탕만 한 단계 진해진다.
    private func background(for id: String, current: Bool) -> Color {
        let pointed = focus == id
        switch (current, pointed) {
        case (true, true): return FM.C.tintHover
        case (true, false): return FM.C.tint
        case (false, true): return FM.C.sunken
        case (false, false): return .clear
        }
    }

    private func label(for item: MoreNavItem) -> String {
        // 숫자만 읽히면 뜻이 없다. 단위까지 붙여 읽힌다.
        let count = item.count.map { ", \($0)\(item.unit)" } ?? ""
        return "\(item.region.rawValue), \(item.subtitle)\(count)"
    }

    private func move(_ step: Int) -> KeyPress.Result {
        guard let now = focus, let i = order.firstIndex(of: now) else {
            focus = order.first
            return .handled
        }
        // 양끝에서 순환한다.
        focus = order[(i + step + order.count) % order.count]
        return .handled
    }

    private func activate() -> KeyPress.Result {
        guard let focus else { return .ignored }
        if focus == Self.settingsID {
            openSettings()
            close()
        } else if let region = Region.allCases.first(where: { $0.rawValue == focus }) {
            select(region)
        }
        return .handled
    }
}
