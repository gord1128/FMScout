import SwiftUI
import FMScoutKit

/// 전술 — 한 포메이션을 **두 개의 형태**로 본다.
///
/// FM 안의 전술을 읽어 오지 않는다. 메모리에서 찾지 못했고, 찾더라도 경기마다 바뀌는 것을
/// 따라가기 어렵다. **틀리면 사용자가 고칠 수 있는 쪽**이 조용히 틀린 기본값보다 낫다.
///
/// FM26은 듀티를 없애고 역할을 공격 시 / 수비 시 두 벌로 나눴고, 포메이션도 둘이다.
/// 그래서 감독이 형태를 정하고 나면 같은 열한 명을 두 국면에서 각각 확인해야 한다 —
/// 같은 선수의 적합도가 국면마다 다르기 때문이다. 이 화면의 모든 수치는 **지금 보고 있는
/// 국면 기준**이고, 옆에 붙는 작은 값이 다른 국면과의 차이다.
///
/// 표가 아니라 피치인 이유: 약한 자리가 어디인지는 숫자가 아니라 **위치**의 문제다.
/// 오른쪽이 통째로 비었다는 사실은 열한 줄짜리 표에서는 보이지 않는다.
struct TacticView: View {
    let model: AppModel

    @State private var phase: Role.Phase = .inPossession
    @State private var selected: UUID?
    @State private var dragging: UUID?
    /// 끌기 시작한 순간 그 토큰이 있던 자리. 움직인 만큼만 더하려면 기준이 필요하다.
    @State private var grabbed: Tactic.Spot?
    @State private var pendingPreset: Tactic?
    @Environment(\.confirm) private var confirm
    @FocusState private var focused: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 피치 안에서의 포인터 좌표를 알아야 한다. 창 좌표로는 어디에 놓였는지 알 수 없다.
    private static let pitchSpace = "pitch"

    /// 디자인이 정한 피치. 화면이 좁아져도 이 비율을 지켜야 마킹이 제자리에 있다.
    private static let pitchAspect = 671.0 / 428.0
    private static let pitchMaxHeight = 428.0

    private var squad: [Player] { model.snapshot?.squad ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                if let tactic = model.tactic {
                    board(tactic, xi: StartingXI(tactic: tactic, squad: squad))
                } else {
                    unsetBoard
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
        // "4-3-3로"가 아니라 "4-3-3 포메이션으로"라고 적는다. 조사는 앞말의 소리를
        // 따라가는데 프리셋 이름은 숫자로 끝나서 3(삼)이면 "으로", 2(이)면 "로"가 된다.
        .onChange(of: pendingPreset?.id) {
            guard let p = pendingPreset else { return }
            pendingPreset = nil
            confirm(FMConfirm(
                title: "「\(p.name)」 포메이션으로 바꿀까요?",
                message: FMConfirm.message("지금 골라 둔 역할과 옮겨 둔 자리가 사라집니다."),
                verb: "바꾸기",
                accessibilityVerb: "\(p.name) 포메이션으로 바꾸기",
                action: {
                    // 프리셋을 그대로 쓰지 않고 새 id로 복사한다 — 사용자의 전술이지
                    // 프리셋 자체가 아니다.
                    model.tactic = Tactic(name: p.name, slots: p.slots)
                    selected = nil
                }))
        }
    }

    // ── 카드 ────────────────────────────────────────────────────────────────

    private func board(_ tactic: Tactic, xi: StartingXI) -> some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                header(tactic)
                Rectangle().fill(FM.C.border).frame(height: 1)
                HStack(alignment: .top, spacing: 0) {
                    leftColumn(tactic, xi: xi)
                        .padding(.horizontal, 24).padding(.vertical, 22)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle().fill(FM.C.dividerStrong).frame(width: 1)
                    rightColumn(tactic, xi: xi)
                        .padding(.horizontal, 24).padding(.vertical, 22)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // 두 열 모두 같은 폭이어야 한다. `1fr`로 두면 촘촘한 수비 형태에서 왼쪽이
                // 넓어지며 오른쪽 패널이 밀린다 — SwiftUI에서도 같은 일이 일어난다.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func header(_ tactic: Tactic?) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("전술").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text(tactic == nil
                     ? "포메이션을 고르면 그 자리에 실제로 시킬 역할로 선수를 평가합니다."
                     : "같은 열한 명을 공 소유 시와 미소유 시로 나눠 확인합니다. 점수는 보고 있는 쪽 기준입니다.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
            }
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                ForEach(Tactic.presets) { p in
                    Chip(text: p.name, selected: tactic?.name == p.name) {
                        guard tactic?.name != p.name else { return }
                        // 이미 짜 놓은 것이 있으면 묻는다. 형태를 바꾸는 것은 역할까지
                        // 통째로 버리는 일이라 한 번 잘못 누르면 되돌릴 방법이 없다.
                        if tactic == nil {
                            model.tactic = Tactic(name: p.name, slots: p.slots)
                        } else {
                            pendingPreset = p
                        }
                    }
                }
                if tactic != nil {
                    Button("전술 지우기") { model.tactic = nil; selected = nil }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13)).foregroundStyle(FM.C.danger)
                        .help("전술 없이 두면 자리마다 표준 역할로 평가합니다")
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 20)
    }

    /// 형태를 아직 안 고른 상태. 빈 피치가 그 자체로 "여기 열한 명을 놓으세요"가 된다.
    private var unsetBoard: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                header(nil)
                Rectangle().fill(FM.C.border).frame(height: 1)
                VStack(alignment: .leading, spacing: 14) {
                    Text("""
                    지금은 자리마다 표준 역할로 재고 있습니다. 왼쪽 미드를 늘 윙어로 보는 \
                    식이라, 인버티드 윙어를 쓰신다면 계속 엉뚱한 기준으로 점수가 매겨집니다. \
                    형태를 고르면 그 자리에 실제로 시킬 역할로 선수를 평가하고, 영입 후보도 \
                    그 역할 기준으로 찾습니다.
                    """)
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                    pitchSurface { _ in
                        Text("위에서 포메이션을 고르세요")
                            .font(FM.F.sans(14)).foregroundStyle(FM.C.Pitch.nameIdle)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, 22)
            }
        }
    }

    // ── 왼쪽: 국면 · 피치 · 흔들리는 선수 ───────────────────────────────────

    private func leftColumn(_ tactic: Tactic, xi: StartingXI) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    PhaseSegment(phase: $phase)
                    Text(tactic.shapeName(in: phase))
                        .font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    Spacer(minLength: 8)
                    // 옮긴 적이 있을 때만 나온다. 되돌릴 것이 없는데 되돌리기를 두면
                    // 무엇이 사라지는지 모르는 채로 누르게 된다.
                    if tactic.hasMovedSlots() {
                        Button("포메이션 되돌리기") {
                            var t = tactic
                            t.resetLayout()
                            model.tactic = t
                        }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(12)).foregroundStyle(FM.C.accent)
                        .help("자리와 좌표를 기본 포메이션으로 되돌립니다")
                    }
                    Text(meta(tactic, xi: xi))
                        .font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
                }
                Text(phase == .inPossession
                     ? "볼을 가졌을 때의 포메이션입니다. 아래 점수는 공 소유 시 역할 기준이고, 선수를 끌면 선 곳에 따라 자리 이름이 바뀝니다."
                     : "볼을 잃었을 때 내려서는 포메이션입니다. 아래 점수는 공 미소유 시 역할 기준이고, 여기서 끈 것은 이쪽에만 남습니다.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }

            pitch(tactic, xi: xi)

            swings(xi)
        }
    }

    private func meta(_ tactic: Tactic, xi: StartingXI) -> String {
        var parts = ["자리 \(tactic.slots.count)"]
        if xi.unassignedCount > 0 { parts.append("미배정 \(xi.unassignedCount)") }
        parts.append("끌어서 자리 바꾸기")
        return parts.joined(separator: " · ")
    }

    private func pitch(_ tactic: Tactic, xi: StartingXI) -> some View {
        let spots = tactic.layout(in: phase)
        let active = activeID(xi)
        return pitchSurface { size in
            ZStack(alignment: .topLeading) {
                if let zone = xi.weakZone(in: phase) {
                    weakZone(zone, in: size)
                }
                ForEach(xi.fills) { fill in
                    token(fill, spot: spots[fill.index], size: size,
                          isSelected: fill.id == active,
                          // 아래에 바짝 붙은 자리가 있으면 이름표를 배지 위로 올린다.
                          labelAbove: Self.crowdedBelow(spots[fill.index], in: spots,
                                                        in: size))
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .coordinateSpace(.named(Self.pitchSpace))
    }

    /// 고른 자리가 없으면 첫 자리를 본다. 오른쪽 열이 비어 있는 상태를 만들지 않으려는
    /// 것이고, 그래야 이 화면에 처음 들어온 사람이 무엇을 볼 수 있는지 알게 된다.
    private func activeID(_ xi: StartingXI) -> UUID? {
        selected.flatMap { xi[$0]?.id } ?? xi.fills.first?.id
    }

    /// 잔디와 마킹. 마킹은 이미지가 아니라 그린 선이다 — 피치가 커지거나 작아져도
    /// 선 굵기는 1px로 남아야 하고, 이미지는 그걸 못 한다.
    private func pitchSurface<Content: View>(
        @ViewBuilder content: @escaping (CGSize) -> Content
    ) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in markings(ctx, size) }
                content(geo.size)
            }
        }
        .aspectRatio(Self.pitchAspect, contentMode: .fit)
        .frame(maxHeight: Self.pitchMaxHeight)
        .background(LinearGradient(colors: [FM.C.Pitch.top, FM.C.Pitch.bottom],
                                   startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
        .overlay(RoundedRectangle(cornerRadius: FM.R.card)
            .stroke(FM.C.Pitch.edge, lineWidth: 1))
    }

    private func markings(_ ctx: GraphicsContext, _ size: CGSize) {
        // 디자인은 671×428 피치에 픽셀로 적혀 있다. 화면이 좁아지면 같은 비율로 줄인다 —
        // 값을 그대로 쓰면 작은 피치에서 페널티 박스가 하프웨이 라인을 넘는다.
        let k = size.height / Self.pitchMaxHeight
        let line = GraphicsContext.Shading.color(FM.C.Pitch.marking)
        let inset = 14 * k

        ctx.stroke(Path(roundedRect: CGRect(x: inset, y: inset,
                                            width: size.width - inset * 2,
                                            height: size.height - inset * 2),
                        cornerRadius: 2), with: line, lineWidth: 1)

        var half = Path()
        half.move(to: CGPoint(x: size.width / 2, y: inset))
        half.addLine(to: CGPoint(x: size.width / 2, y: size.height - inset))
        ctx.stroke(half, with: line, lineWidth: 1)

        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        ctx.stroke(Path(ellipseIn: CGRect(x: centre.x - 56 * k, y: centre.y - 56 * k,
                                          width: 112 * k, height: 112 * k)),
                   with: line, lineWidth: 1)
        ctx.fill(Path(ellipseIn: CGRect(x: centre.x - 2.5 * k, y: centre.y - 2.5 * k,
                                        width: 5 * k, height: 5 * k)),
                 with: .color(FM.C.Pitch.centreSpot))

        /// 골 쪽이 열린 상자 — 세 변만 긋는다.
        func box(width w: CGFloat, height h: CGFloat) {
            for leftSide in [true, false] {
                var p = Path()
                let x = leftSide ? inset : size.width - inset
                let tip = leftSide ? x + w : x - w
                p.move(to: CGPoint(x: x, y: centre.y - h / 2))
                p.addLine(to: CGPoint(x: tip, y: centre.y - h / 2))
                p.addLine(to: CGPoint(x: tip, y: centre.y + h / 2))
                p.addLine(to: CGPoint(x: x, y: centre.y + h / 2))
                ctx.stroke(p, with: line, lineWidth: 1)
            }
        }
        box(width: 96 * k, height: 210 * k)
        box(width: 36 * k, height: 104 * k)

        for leftSide in [true, false] {
            let x = leftSide ? 4 * k : size.width - 14 * k
            let goal = CGRect(x: x, y: centre.y - 32 * k, width: 10 * k, height: 64 * k)
            ctx.fill(Path(goal), with: .color(FM.C.Pitch.goalFill))
            ctx.stroke(Path(goal), with: .color(FM.C.Pitch.goalLine), lineWidth: 1)
        }
    }

    private func weakZone(_ zone: StartingXI.WeakZone, in size: CGSize) -> some View {
        RoundedRectangle(cornerRadius: FM.R.button)
            .fill(FM.C.Pitch.poor.opacity(0.10))
            .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                .strokeBorder(FM.C.Pitch.poor.opacity(0.7),
                              style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .overlay(alignment: .bottomLeading) {
                // 라벨은 사각형보다 넓어서 옆으로 삐져나가고, 그 자리에 다른 토큰의
                // 이름표가 있을 수 있다. 잔디색을 깔아 둘 중 하나가 읽히게 한다.
                Text(zone.label)
                    .font(FM.F.mono(10)).foregroundStyle(FM.C.Pitch.zoneLabel)
                    .fixedSize()
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(FM.C.Pitch.bottom.opacity(0.72),
                                in: RoundedRectangle(cornerRadius: 3))
                    .padding(.leading, 5).padding(.bottom, 5)
            }
            .frame(width: size.width * zone.width / 100,
                   height: size.height * zone.height / 100)
            .offset(x: size.width * zone.x / 100, y: size.height * zone.y / 100)
            .allowsHitTesting(false)
            .animation(motion, value: zone)
    }

    // ── 토큰 ────────────────────────────────────────────────────────────────

    /// 이 자리의 이름표가 **아래 자리에 파묻히는가.**
    ///
    /// 이름표는 배지 아래 두 줄이라 세로로 붙은 라인에서 다음 배지에 덮인다. 4-2-3-1의
    /// 왼쪽 수비 넷이 실제로 그랬다 — 「조르조 스칼비니 72.1 −1.8」이 아래 DR 토큰에
    /// 잘려서, 가장 자주 보는 자리의 점수를 창을 넓히지 않고는 읽을 수 없었다.
    ///
    /// **좌표는 %인데 겹침은 점(pt)에서 일어난다.** 처음에 %로 어림잡았다가 임계값이
    /// 너무 빡빡해서 정작 겹치는 자리가 안 걸렸다 — 피치 높이에 따라 같은 %가 다른
    /// 거리이므로 실제 치수로 잰다.
    ///
    /// 토큰은 배지(38) + 사이(4) + 이름표 두 줄(약 30)이다. 내 배지 중심에서 이름표
    /// 아래끝까지 53pt, 아래 배지의 윗변은 그 중심에서 19pt 위 — 둘의 세로 거리가
    /// 72pt보다 가까우면 덮인다. 가로는 이름표 반폭(약 45)에 배지 반지름을 더한 값이다.
    static func crowdedBelow(_ spot: Tactic.Spot, in all: [Tactic.Spot],
                             in size: CGSize) -> Bool {
        guard size.height > 0, size.width > 0 else { return false }
        return all.contains { other in
            let dy = (other.y - spot.y) / 100 * size.height
            let dx = abs(other.x - spot.x) / 100 * size.width
            return dy > 1 && dy < 72 && dx < 64
        }
    }

    private func token(_ fill: StartingXI.Fill, spot: Tactic.Spot, size: CGSize,
                       isSelected: Bool, labelAbove: Bool = false) -> some View {
        let isWeak = fill.isWeak(in: phase)
        let assigned = fill.player != nil
        let score = fill.score(in: phase)
        let other = fill.score(in: phase == .inPossession ? .outOfPossession : .inPossession)
        let delta = (score != nil && other != nil) ? score! - other! : nil

        let badge = Text(fill.slot.position(in: phase).code)
                .font(FM.F.mono(11, .semibold))
                .foregroundStyle(assigned ? FM.C.Pitch.badgeInk : FM.C.Pitch.emptyBadgeInk)
                .frame(width: 38, height: 38)
                .background(Circle().fill(assigned
                    ? (isSelected ? FM.C.Pitch.badgeSelected : FM.C.Pitch.badge)
                    : FM.C.Pitch.emptyBadge))
                // 링은 배지 안쪽에 긋는다. 밖에 그리면 배지가 커 보여 열한 개가 서로 다른
                // 크기로 읽힌다. 선택이 취약을 이긴다 — 지금 보고 있는 것이 먼저다.
                .overlay(Circle().strokeBorder(
                    isSelected ? FM.C.lime : (isWeak ? FM.C.Pitch.poor : FM.C.Pitch.ring),
                    lineWidth: isSelected || isWeak ? 2 : 1))
                .background {
                    if isSelected {
                        Circle().fill(FM.C.lime.opacity(0.16)).frame(width: 50, height: 50)
                    } else if isWeak {
                        Circle().fill(FM.C.Pitch.poor.opacity(0.14)).frame(width: 48, height: 48)
                    }
                }

        let label = VStack(spacing: 1) {
                Text(fill.player.map(shortName) ?? "미배정")
                    .font(FM.F.sans(11, .medium))
                    .foregroundStyle(assigned ? FM.C.Pitch.name : FM.C.Pitch.nameIdle)
                HStack(spacing: 5) {
                    Text(number(score))
                        .font(FM.F.mono(11, .semibold)).foregroundStyle(band(score))
                    if let delta {
                        Text(signed(delta))
                            .font(FM.F.mono(11))
                            .foregroundStyle(delta >= 0 ? FM.C.Pitch.good : FM.C.Pitch.poor)
                    }
                }
            }
            .fixedSize()

        return VStack(spacing: 4) {
            if labelAbove {
                label
                badge
            } else {
                badge
                label
            }
        }
        // 아래 다섯 줄은 **`position` 앞에** 있어야 한다. `position`을 거친 뒤의 뷰는
        // 부모 전체를 차지하므로, 그 뒤에 제스처를 붙이면 피치 어디를 눌러도 이 토큰이
        // 끌린다.
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.pitchSpace))
                .onChanged { value in
                    if dragging != fill.id {
                        selected = fill.id
                        focused = fill.id
                        dragging = fill.id
                        grabbed = spot
                    }
                    move(fill, by: value.translation, in: size)
                }
                .onEnded { _ in
                    settle(fill)
                    dragging = nil
                    grabbed = nil
                }
        )
        .focusable()
        .focusEffectDisabled()
        .focused($focused, equals: fill.id)
        .onKeyPress(phases: .down) { key in handle(key, fill: fill, spot: spot) }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        // 화면을 못 보는 사용자에게 국면 토글은 존재하지 않는 것과 같다. 그래서 지금 보는
        // 국면만이 아니라 **두 국면 점수를 모두** 읽어 준다.
        .accessibilityLabel(Text(
            "\(fill.slot.position(in: phase).koreanName), "
            + (fill.player?.displayName ?? "미배정")
            + ", 공 소유 시 \(number(fill.score(in: .inPossession)))"
            + ", 공 미소유 시 \(number(fill.score(in: .outOfPossession)))"))
        .accessibilityHint("방향키로 옮깁니다. 옮긴 곳에 따라 자리 이름이 바뀝니다")
        .position(x: size.width * spot.x / 100, y: size.height * spot.y / 100)
        // 끄는 동안에는 애니메이션을 끈다. 포인터를 620ms 뒤에서 따라오면 놓을 자리를
        // 겨눌 수 없다.
        .animation(dragging == fill.id ? nil : motion, value: spot)
        .zIndex(dragging == fill.id ? 7 : (isSelected ? 6 : 3))
    }

    private func handle(_ key: KeyPress, fill: StartingXI.Fill, spot: Tactic.Spot) -> KeyPress.Result {
        let step: Double = key.modifiers.contains(.shift) ? 5 : 1
        switch key.key {
        case .leftArrow:  nudge(fill, from: spot, dx: -step, dy: 0)
        case .rightArrow: nudge(fill, from: spot, dx: step, dy: 0)
        case .upArrow:    nudge(fill, from: spot, dx: 0, dy: -step)
        case .downArrow:  nudge(fill, from: spot, dx: 0, dy: step)
        case .return, .space: selected = fill.id
        default: return .ignored
        }
        return .handled
    }

    /// 포인터가 **움직인 만큼** 옮긴다. 포인터가 있는 곳으로 데려다 놓지 않는다.
    ///
    /// 절대 위치로 쓰면 두 가지가 망가진다. 배지 가장자리를 잡았을 뿐인데 배지가 커서
    /// 아래로 순간이동하고, 그냥 한 번 눌러 고르기만 해도 그 자리에 놓여 버린다.
    /// 실제로 그렇게 만들었다가 클릭 몇 번에 저장된 전술의 자리가 조용히 바뀌어 있었다.
    private func move(_ fill: StartingXI.Fill, by translation: CGSize, in size: CGSize) {
        guard let from = grabbed, size.width > 0, size.height > 0 else { return }
        write(fill, Tactic.Spot(x: from.x + translation.width / size.width * 100,
                                y: from.y + translation.height / size.height * 100))
    }

    private func nudge(_ fill: StartingXI.Fill, from spot: Tactic.Spot, dx: Double, dy: Double) {
        selected = fill.id
        write(fill, Tactic.Spot(x: spot.x + dx, y: spot.y + dy))
        // 방향키는 한 번 누르는 것이 곧 손을 떼는 것이다.
        settle(fill)
    }

    /// 옮긴 자리는 **지금 보고 있는 국면에만** 쓴다. 자리 이름도 따라 바뀐다 —
    /// 왼쪽 윙어를 중앙으로 끌어다 놓았는데 앱이 계속 그를 왼쪽 윙어로 재고 있으면
    /// 보이는 것과 계산되는 것이 갈라진다.
    private func write(_ fill: StartingXI.Fill, _ spot: Tactic.Spot) {
        guard var t = model.tactic, t.slots.indices.contains(fill.index) else { return }
        t.place(fill.index, at: spot, in: phase)
        model.tactic = t
    }

    /// 손을 뗀 뒤에 역할이 새 자리에 맞는지 본다. 끄는 도중에 하면 피치를 가로지르는 동안
    /// 골라 둔 역할이 밴드를 지날 때마다 몇 번이고 덮인다.
    private func settle(_ fill: StartingXI.Fill) {
        guard var t = model.tactic, t.slots.indices.contains(fill.index) else { return }
        t.settleRole(fill.index, in: phase)
        model.tactic = t
    }

    // ── 국면 전환에서 흔들리는 선수 ──────────────────────────────────────────

    private func swings(_ xi: StartingXI) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("소유·미소유가 바뀔 때 가장 크게 흔들리는 선수")
                .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
            let rows = xi.swings()
            if rows.isEmpty {
                Text("두 쪽 점수를 모두 가진 자리가 아직 없습니다")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
            }
            ForEach(rows, id: \.fill.id) { row in
                HStack(spacing: 12) {
                    Text(row.fill.player.map(shortName) ?? "미배정")
                        .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                        .frame(width: 110, alignment: .leading).lineLimit(1)
                    Text("\(row.fill.slot.position(in: .inPossession).code) → "
                         + row.fill.slot.position(in: .outOfPossession).code)
                        .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
                        .frame(width: 96, alignment: .leading)
                    Text(signed(row.delta))
                        .font(FM.F.mono(14, .semibold))
                        .foregroundStyle(row.delta >= 0 ? FM.C.accent : FM.C.danger)
                        .frame(width: 56, alignment: .leading)
                    Text(row.delta >= 0 ? "공 소유 시에 더 좋습니다" : "공 미소유 시에 떨어집니다")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 9)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.divider).frame(height: 1)
                }
            }
            // 이 목록의 부호는 언제나 공격 기준이다. 국면을 바꿔도 그대로여야 한다 —
            // 토글을 따라 부호가 뒤집히면 읽는 사람이 매번 다시 계산해야 한다.
            Text("부호는 언제나 공 소유 시 기준입니다. 보는 쪽을 바꿔도 이 목록은 그대로입니다.")
                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
        }
    }

    // ── 오른쪽: 고른 자리 ───────────────────────────────────────────────────

    @ViewBuilder
    private func rightColumn(_ tactic: Tactic, xi: StartingXI) -> some View {
        if let fill = activeID(xi).flatMap({ xi[$0] }) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(fill.slot.position(in: phase).koreanName) · "
                         + (fill.player?.displayName ?? "미배정"))
                        .font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    HStack(spacing: 8) {
                        Text(fill.slot.playerID == nil
                             ? "피치에서 눌러 고르고, 끌어서 자리를 옮깁니다"
                             : "직접 세운 선수입니다")
                            .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                        if fill.slot.playerID != nil {
                            Button("앱에 맡기기") { assign(nil, to: fill) }
                                .buttonStyle(.plain)
                                .font(FM.F.sans(12)).foregroundStyle(FM.C.accent)
                                .help("이 자리를 다시 자동으로 채웁니다")
                        }
                    }
                }

                HStack(spacing: 10) {
                    scoreCard("공 소유 시 적합도", fill.score(in: .inPossession), warn: false)
                    scoreCard("공 미소유 시 적합도", fill.score(in: .outOfPossession),
                              warn: dropsSharply(fill))
                }

                Text(deltaSentence(fill))
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)

                roleGroup(fill, for: .inPossession)
                roleGroup(fill, for: .outOfPossession)

                best(fill, xi: xi)
            }
        }
    }

    /// 공격에서 좋은데 수비에서 크게 떨어지는 자리는, 공을 잃는 순간 구멍이 된다.
    private func dropsSharply(_ fill: StartingXI.Fill) -> Bool {
        guard let a = fill.score(in: .inPossession),
              let d = fill.score(in: .outOfPossession) else { return false }
        return a - d >= 8
    }

    private func scoreCard(_ label: String, _ value: Double?, warn: Bool) -> some View {
        let colour = warn ? FM.C.warn : bandLight(value)
        return VStack(alignment: .leading, spacing: 8) {
            Text(label).font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            Text(number(value))
                .font(FM.F.mono(24, .semibold)).foregroundStyle(colour)
            // 값이 없으면 트랙도 그리지 않는다. 빈 트랙은 0으로 읽힌다.
            if let value {
                Bar(value: value / 100, height: 4, fill: colour)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
            .stroke(FM.C.borderSoft, lineWidth: 1))
    }

    private func deltaSentence(_ fill: StartingXI.Fill) -> String {
        guard let d = fill.swing else { return "이 자리를 볼 수 있는 선수가 없습니다." }
        return d >= 0
            ? "\(signed(d)) · 공 소유 시가 더 강합니다"
            : "\(signed(d)) · 공 미소유 시에 떨어집니다"
    }

    /// 역할 고르개는 드롭다운이 아니라 칩이다. `Menu`/`Picker`는 이 앱 안에서 아무것도
    /// 그리지 않는다 — 통화 전환과 상단 바 더보기에서 같은 벽에 부딪혔다.
    private func roleGroup(_ fill: StartingXI.Fill, for group: Role.Phase) -> some View {
        let position = fill.slot.position(in: group)
        let current = fill.slot.role(in: group)
        // 지금 맡은 역할을 맨 앞에 둔다. 목록 어디에 있는지 찾게 만들 이유가 없다.
        let options = [current] + Role.roles(for: position, phase: group)
            .filter { $0.id != current.id }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(group.koreanName)
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                if group == phase {
                    Text("보는 중")
                        .font(FM.F.mono(11)).foregroundStyle(FM.C.accent)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: 4))
                }
                Spacer(minLength: 0)
                Text(position.koreanName)
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
            }
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(options, id: \.id) { role in
                    RoleChip(text: role.koreanName, selected: role.id == current.id) {
                        setRole(role.id, for: fill, in: group)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: FM.R.tile)
            .stroke(FM.C.borderSoft, lineWidth: 1))
    }

    /// 역할을 바꾸면 **그 국면만** 다시 잰다. 공격 역할을 바꿨는데 수비 점수가 조용히
    /// 바뀌면 무엇 때문에 바뀐 것인지 알 수 없다.
    private func setRole(_ id: String, for fill: StartingXI.Fill, in group: Role.Phase) {
        guard var t = model.tactic, t.slots.indices.contains(fill.index) else { return }
        if group == .inPossession {
            t.slots[fill.index].roleID = id
        } else {
            t.slots[fill.index].oopRoleID = id
        }
        model.tactic = t
    }

    private func best(_ fill: StartingXI.Fill, xi: StartingXI) -> some View {
        let rows = xi.candidates(for: fill, from: squad, phase: phase)
        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("이 자리에 세울 선수")
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                Text("1군 전체 기준").font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
            }
            if rows.isEmpty {
                Text("1군에 선수가 없습니다")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, candidate in
                let here = candidate.player.id == fill.player?.id
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
                        .frame(width: 14, alignment: .leading)
                    // 이름은 선수 상세로 가는 문이다. 세우는 것과 들여다보는 것은 다른
                    // 일이라 한 줄 안에서도 누르는 곳을 나눠 둔다.
                    Button {
                        model.selectedPlayer = candidate.player
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(candidate.player.displayName)
                                .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                                .lineLimit(1)
                            Text(describe(candidate, in: fill))
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Bar(value: candidate.score / 100, height: 4,
                        fill: bandLight(candidate.score))
                        .frame(width: 60)
                    Text(String(format: "%.1f", candidate.score))
                        .font(FM.F.mono(14, .semibold))
                        .foregroundStyle(bandLight(candidate.score))
                        .frame(width: 44, alignment: .trailing)
                    if here {
                        Text("서 있음")
                            .font(FM.F.mono(11)).foregroundStyle(FM.C.accent)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: 4))
                            .frame(width: 56, alignment: .trailing)
                    } else {
                        Button("세우기") { assign(candidate.player.id, to: fill) }
                            .buttonStyle(.plain)
                            .font(FM.F.sans(12, .medium)).foregroundStyle(FM.C.accent)
                            .frame(width: 56, alignment: .trailing)
                            .help(candidate.holds == nil
                                  ? "이 자리에 세웁니다"
                                  : "\(candidate.holds!.koreanName)에서 데려옵니다")
                    }
                }
                .padding(.bottom, 11)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.divider).frame(height: 1)
                }
            }
            Text(note(for: fill))
                .font(FM.F.caption).foregroundStyle(FM.C.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FM.C.sunken)
                .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                    .stroke(FM.C.borderSoft, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: FM.R.button))
        }
    }

    /// 이 자리에 이 선수를 세운다. `nil`이면 앱에게 다시 맡긴다.
    private func assign(_ playerID: UInt32?, to fill: StartingXI.Fill) {
        guard var t = model.tactic, t.slots.indices.contains(fill.index) else { return }
        t.assign(playerID, to: fill.index)
        model.tactic = t
    }

    private func describe(_ candidate: StartingXI.Candidate, in fill: StartingXI.Fill) -> String {
        var parts = [String]()
        if candidate.player.id == fill.player?.id {
            parts.append(fill.slot.playerID == nil ? "앱이 세움" : "직접 세움")
        } else if let holds = candidate.holds {
            parts.append("\(holds.koreanName)에서 이동")
        } else if let today = model.snapshot?.date,
                  let age = candidate.player.age(on: today) {
            parts.append("\(age)세")
        }
        parts.append(candidate.familiarity.koreanName)
        return parts.joined(separator: " · ")
    }

    private func note(for fill: StartingXI.Fill) -> String {
        let weak = fill.isWeak(in: .inPossession) || fill.isWeak(in: .outOfPossession)
        let head = weak
            ? "이 자리는 두 쪽 중 하나에서 \(Int(StartingXI.weakThreshold))점을 넘지 못합니다."
            : "이 자리는 두 쪽 모두 \(Int(StartingXI.weakThreshold))점을 넘습니다."
        return head + " 점수는 역할 적합도에 자리 숙련도를 반영한 값이라, "
            + "잘 맞는 선수라도 낯선 자리에 세우면 내려갑니다."
    }

    // ── 잔손질 ──────────────────────────────────────────────────────────────

    private var motion: Animation? {
        reduceMotion ? nil : .timingCurve(0.22, 0.7, 0.2, 1, duration: 0.62)
    }

    /// 미배정은 `—`다. **`0`을 그리지 않는다** — 0은 진짜 평가로 읽히고 라인 평균을
    /// 끌어내린다.
    private func number(_ v: Double?) -> String {
        v.map { String(format: "%.1f", $0) } ?? "—"
    }

    private func signed(_ v: Double) -> String { String(format: "%+.1f", v) }

    /// 잔디 위에서 읽는 밴드.
    private func band(_ v: Double?) -> Color {
        guard let v else { return FM.C.Pitch.idle }
        return v >= 70 ? FM.C.Pitch.good : (v >= 55 ? FM.C.Pitch.fair : FM.C.Pitch.poor)
    }

    /// 흰 표면 위에서 읽는 같은 밴드.
    private func bandLight(_ v: Double?) -> Color {
        guard let v else { return FM.C.inkGhost }
        return v >= 70 ? FM.C.accent : (v >= 55 ? FM.C.warn : FM.C.danger)
    }

    /// 토큰 라벨은 한 줄이어야 한다. 성만 남기고 이름은 이니셜로 줄인다.
    private func shortName(_ p: Player) -> String {
        if let common = p.commonName, !common.isEmpty { return common }
        guard let initial = p.firstName.first, !p.lastName.isEmpty else { return p.displayName }
        return "\(initial). \(p.lastName)"
    }
}

// ── 조각 ────────────────────────────────────────────────────────────────────

/// 국면 세그먼트. 껍데기 안에 버튼 둘.
///
/// 설정창의 `FMSegment`와 색이 다르다 — 저쪽은 선택된 칸이 강조색이고 이쪽은 잉크다.
/// 이 화면에서 초록은 "점수가 좋다"는 뜻으로 이미 쓰이고 있어서, 같은 초록으로 "여기를
/// 보고 있다"까지 말하면 두 뜻이 겹친다.
private struct PhaseSegment: View {
    @Binding var phase: Role.Phase

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Role.Phase.allCases, id: \.self) { p in
                Button { phase = p } label: {
                    Text(p == .inPossession ? "공격" : "수비")
                        .font(FM.F.sans(13, phase == p ? .semibold : .regular))
                        .foregroundStyle(phase == p ? FM.C.appBG : FM.C.inkFaint)
                        .padding(.horizontal, 16).padding(.vertical, 6)
                        .background(phase == p ? FM.C.ink : FM.C.surface,
                                    in: RoundedRectangle(cornerRadius: FM.R.chip))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
                            .stroke(phase == p ? FM.C.ink : FM.C.border, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(phase == p ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(FM.C.neutralTag, in: RoundedRectangle(cornerRadius: FM.R.button))
        .overlay(RoundedRectangle(cornerRadius: FM.R.button)
            .stroke(FM.C.border, lineWidth: 1))
    }
}

/// 역할 칩. `Chip`보다 한 치수 크다 — 여기서는 칩이 목록이 아니라 고르개다.
private struct RoleChip: View {
    let text: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(FM.F.sans(13, selected ? .semibold : .regular))
                .foregroundStyle(selected ? FM.C.accent : FM.C.inkFaint)
                .padding(.horizontal, 11).padding(.vertical, 6)
                .background(selected ? FM.C.accentSoft : FM.C.surface,
                            in: RoundedRectangle(cornerRadius: FM.R.chip))
                .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
                    .stroke(selected ? FM.C.accentBorder : FM.C.border, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
