import SwiftUI
import FMScoutKit

/// 스탯 — 성적으로 선수를 찾는 표.
///
/// 선수 검색이 **할 수 있는 것**(능력치)으로 찾는다면 이쪽은 **해낸 것**(경기 기록)으로
/// 찾는다. 선수 상세가 지표 예순 개를 보여 주지만 한 번에 한 명씩이라, "이 지표를 잘하는
/// 선수가 누구인가"를 물을 데가 없었다.
///
/// 조건 패널은 선수 검색과 같은 뼈대를 쓰되 **조건 객체는 따로 든다**(`model.statQuery`).
/// 한 객체를 나눠 쓰면 검색에서 건 나이 조건이 여기 따라붙고, 그걸 눈치채려면 두 화면을
/// 오가야 한다.
struct StatsView: View {
    @Bindable var model: AppModel

    private var rows: [StatTable.GridRow] { model.statGrid }

    var body: some View {
        HStack(spacing: 0) {
            filters
            results
        }
        .background(FM.C.appBG)
        .task(id: model.snapshot?.date) { model.computeStats() }
    }

    private func run() { model.computeStats() }

    // ── 조건 ────────────────────────────────────────────────────────────────

    private var filters: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("조건").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)

                FMSegment(options: [("table", "표"), ("scatter", "산점도")],
                          selection: Binding(get: { model.statMode },
                                             set: { model.statMode = $0; run() }))

                if model.statMode == "scatter" {
                    group("가로") { axisChips(\.statX) }
                    group("세로") { axisChips(\.statY) }
                }

                group("최소 출전 시간") {
                    VStack(alignment: .leading, spacing: 6) {
                        FlowChips(items: [270, 450, 900]) { m in
                            Chip(text: "\(m / 90)경기", selected: model.statQuery.minMinutes == m) {
                                model.statQuery.minMinutes = m
                                run()
                            }
                        }
                        Chip(text: "제한 없음", selected: model.statQuery.minMinutes == nil) {
                            model.statQuery.minMinutes = nil
                            run()
                        }
                        // 남의 도구도 같은 함정을 밟았는지 똑같은 경고를 갖고 있다.
                        if model.statQuery.minMinutes == nil {
                            Text("출전 시간이 적은 선수가 90분당 순위를 왜곡합니다 — "
                                 + "열두 분 뛰고 패스 서른 번 한 선수가 1등이 됩니다.")
                                .font(FM.F.meta).foregroundStyle(FM.C.warn)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                group("리그") {
                    VStack(alignment: .leading, spacing: 6) {
                        FlowChips(items: leagueChoices) { lg in
                            Chip(text: lg, selected: model.statQuery.leagues.contains(lg)) {
                                if model.statQuery.leagues.contains(lg) {
                                    model.statQuery.leagues.remove(lg)
                                } else {
                                    model.statQuery.leagues.insert(lg)
                                }
                                run()
                            }
                        }
                        // 리그를 안 걸면 393개 리그의 1등이 위에 몰린다. 그게 왜 그런지
                        // 말해 주지 않으면 정렬이 고장 난 것처럼 보인다.
                        if model.statQuery.leagues.isEmpty {
                            Text("리그를 고르지 않으면 리그마다의 1등이 먼저 옵니다 — "
                                 + "백분위가 다 100%이기 때문입니다. 그 안에서는 센 리그 순입니다.")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                group("포지션") {
                    VStack(alignment: .leading, spacing: 6) {
                        FlowChips(items: Position.allCases.filter { $0 != .sw }) { p in
                            Chip(text: p.koreanName,
                                 selected: model.statQuery.positions.contains(p)) {
                                if model.statQuery.positions.contains(p) {
                                    model.statQuery.positions.remove(p)
                                } else {
                                    model.statQuery.positions.insert(p)
                                }
                                run()
                            }
                        }
                        // 무슨 기준으로 걸렀는지 말해 주지 않으면, 왼쪽 풀백이 왜 중앙
                        // 수비 표에 없는지(또는 있는지) 알 수가 없다.
                        if !model.statQuery.positions.isEmpty {
                            Text("**주 포지션** 기준입니다 — 그 자리도 소화할 수 있는 선수가 "
                                 + "아니라, 그 자리가 주 자리인 선수만 나옵니다.")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                group("나이") {
                    FlowChips(items: [21, 23, 25, 30]) { age in
                        Chip(text: "\(age)세 이하", selected: model.statQuery.maxAge == age) {
                            model.statQuery.maxAge = model.statQuery.maxAge == age ? nil : age
                            run()
                        }
                    }
                }

                ForEach(StatColumn.Group.allCases, id: \.self) { g in
                    group(g.rawValue) {
                        FlowChips(items: StatColumn.all.filter { $0.group == g }) { c in
                            Chip(text: c.koreanName, selected: model.statColumns.contains(c)) {
                                toggle(c)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22).padding(.vertical, 20)
        }
        .frame(width: 268)
        .background(FM.C.surface)
        .overlay(alignment: .trailing) { Rectangle().fill(FM.C.border).frame(width: 1) }
    }

    /// 산점도 축 고르개. **표에서 고른 열 중에서만** 고른다 — 축에만 쓰는 지표가
    /// 따로 있으면 표로 돌아갔을 때 그 열이 없어 어리둥절해진다.
    private func axisChips(_ key: ReferenceWritableKeyPath<AppModel, StatColumn>) -> some View {
        FlowChips(items: model.statColumns) { c in
            Chip(text: c.koreanName, selected: model[keyPath: key] == c) {
                model[keyPath: key] = c
                run()
            }
        }
    }

    /// 고를 수 있는 리그. **내 리그를 맨 앞에** 두고 나머지는 센 순서다 —
    /// 393개를 다 내면 고르는 것이 일이 된다.
    private var leagueChoices: [String] {
        guard let snap = model.snapshot else { return [] }
        var out = [snap.me.league]
        for p in snap.leagues.ranked() where !out.contains(p.name) {
            out.append(p.name)
            if out.count == 14 { break }
        }
        // 고른 리그가 목록 밖이면 칩이 사라져 끌 수가 없다.
        for lg in model.statQuery.leagues.sorted() where !out.contains(lg) { out.append(lg) }
        return out
    }

    private func group<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            UppercaseLabel(text: title)
            content()
        }
    }

    // ── 표 ──────────────────────────────────────────────────────────────────

    private var results: some View {
        VStack(spacing: 0) {
            header
            if model.statMode == "scatter" {
                if model.statPoints.isEmpty { empty } else { ScatterPlot(model: model) }
            } else if rows.isEmpty {
                empty
            } else {
                columnHeader
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(rows.prefix(200).enumerated()), id: \.element.id) { i, row in
                            StatRow(model: model, rank: i + 1, row: row,
                                    columns: model.statColumns, sortBy: model.statColumn,
                                    basis: model.statBasis)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(FM.C.divider).frame(height: 1)
                                }
                        }
                    }
                }
            }
        }
    }

    /// 열을 켜고 끈다. **마지막 하나는 못 끈다** — 열이 없으면 표가 아니다.
    /// 줄 세우던 열을 끄면 남은 열 중 첫째로 옮긴다.
    private func toggle(_ c: StatColumn) {
        if model.statColumns.contains(c) {
            guard model.statColumns.count > 1 else { return }
            model.statColumns.removeAll { $0 == c }
            if model.statColumn == c { model.statColumn = model.statColumns[0] }
        } else {
            model.statColumns.append(c)
        }
        run()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(model.statMode == "scatter"
                     ? "\(model.statX.koreanName) × \(model.statY.koreanName)"
                     : "\(model.statColumn.koreanName) 순")
                    .font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                Text("\(model.statMode == "scatter" ? model.statPoints.count : rows.count)명")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                Spacer()
                // 비율은 이미 나눗셈이라 기준을 안 탄다. 고르개를 그리면 눌러도 아무 일이
                // 없어서 고장으로 읽힌다.
                if model.statColumn.takesBasis {
                    FMSegment(options: [("total", "총량"), ("per90", "90분당")],
                              selection: Binding(
                                get: { model.statBasis == .per90 ? "per90" : "total" },
                                set: { model.statBasis = $0 == "per90" ? .per90 : .total; run() }))
                }
            }
            Text("**백분위는 그 선수 자신의 리그 안**에서 매깁니다 — 90분당 패스 시도가 "
                 + "약한 리그와 강한 리그 사이에 두 배 넘게 차이 나서, 원값만으로는 리그를 "
                 + "가로질러 견줄 수 없습니다. 열 머리글을 누르면 그 열로 줄을 세웁니다.")
                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                .fixedSize(horizontal: false, vertical: true)
            if !model.statQuery.tokens.isEmpty {
                HStack(spacing: 6) {
                    Text("조건").font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                    ForEach(model.statQuery.tokens, id: \.self) { t in
                        Text(t)
                            .font(FM.F.mono(12)).foregroundStyle(FM.C.accent)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: 5))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 18)
        .background(FM.C.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }
    }

    /// 열 머리글. **누르면 그 열로 줄을 세운다.**
    private var columnHeader: some View {
        HStack(spacing: 0) {
            Text("").frame(width: 34)
            Text("선수").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .padding(.leading, 14).frame(maxWidth: .infinity, alignment: .leading)
            Text("나이").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .frame(width: 54, alignment: .leading)
            Text("출전").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .frame(width: 64, alignment: .trailing)
            ForEach(model.statColumns) { c in
                Button {
                    model.statColumn = c
                    run()
                } label: {
                    HStack(spacing: 3) {
                        Spacer(minLength: 0)
                        Text(c.koreanName)
                            .font(FM.F.sans(11, model.statColumn == c ? .semibold : .regular))
                            .foregroundStyle(model.statColumn == c ? FM.C.accent : FM.C.inkMuted)
                            .lineLimit(1)
                        // 줄 세우는 열임을 글자만으로 말하지 않는다 — 색은 흑백 화면에서 사라진다.
                        if model.statColumn == c {
                            Text("▾").font(FM.F.sans(9)).foregroundStyle(FM.C.accent)
                        }
                    }
                    .frame(width: StatRow.cellWidth, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 8)
        .background(FM.C.sunken)
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            if model.isComputingStats {
                ProgressView().controlSize(.small)
                Text("세는 중…").font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            } else {
                Text("이 지표로 볼 수 있는 선수가 없습니다")
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                // 왜 비었는지 말해 주지 않으면 사용자는 고장으로 읽는다. 이 지표는
                // 세이브에 불러온 리그에서만 기록되므로 조건을 푸는 것으로는 안 채워진다.
                if model.statColumn.isUniversal {
                    Text("압박·스프린트·이동 거리 같은 지표는 **세이브에 불러온 리그에서만** "
                         + "기록됩니다. 조건을 풀어도 안 채워지고, 다음 세이브에서 리그를 "
                         + "더 불러야 생깁니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                } else {
                    Text("가장 좁은 조건을 하나 풀어 보세요.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 표의 한 줄. **원값과 백분위를 한 칸에 같이** 둔다 — 원값이 크기를 말하고 백분위가
/// 리그 보정을 맡는다. 둘 중 하나만 두면 "60회가 잘한 건가"에 답할 수 없거나(원값만)
/// "그래서 몇 번인가"에 답할 수 없다(백분위만).
struct StatRow: View {
    /// 한 칸의 폭. 머리글과 줄이 **같은 값을 봐야** 어긋나지 않는다.
    static let cellWidth: CGFloat = 92

    let model: AppModel
    let rank: Int
    let row: StatTable.GridRow
    let columns: [StatColumn]
    let sortBy: StatColumn
    let basis: StatBasis
    @State private var hovering = false

    var body: some View {
        Button { model.selectedPlayer = row.player } label: {
            HStack(spacing: 0) {
                Text("\(rank)")
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
                    .frame(width: 34, alignment: .trailing)

                HStack(spacing: 8) {
                    EmblemView(model: model, player: row.player)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.player.displayName)
                            .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                        Text("\(row.player.club ?? "무소속") · \(row.player.league ?? "")")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                    }
                }
                .padding(.leading, 14)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(model.snapshot?.age(of: row.player).map { "\($0)세" } ?? "—")
                    .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                    .frame(width: 54, alignment: .leading)

                Text(row.player.season.map { "\($0.minutes)분" } ?? "—")
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkFaint)
                    .frame(width: 64, alignment: .trailing)

                ForEach(columns) { c in cell(c) }
            }
            .padding(.horizontal, 24).padding(.vertical, 11)
            .background(hovering ? FM.C.rowActive : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    /// 한 칸 — 위에 원값, 아래에 백분위.
    ///
    /// **값이 없으면 `—` 하나만 그린다.** 그 리그가 이 지표를 기록하지 않는다는 뜻이고,
    /// 0을 적으면 "안 한다"가 된다.
    @ViewBuilder
    private func cell(_ c: StatColumn) -> some View {
        let x = row.cell(c)
        VStack(alignment: .trailing, spacing: 1) {
            Text(x.map { c.text($0.value, basis: basis) } ?? "—")
                .font(FM.F.mono(13))
                .foregroundStyle(x == nil ? FM.C.inkGhost
                                 : (c == sortBy ? FM.C.ink : FM.C.ink2))
            // 표본이 얇은 리그에서는 백분위를 안 매긴다. 0%를 적으면 "리그 최하위"라는
            // 없는 사실이 생긴다.
            if let p = x?.percentile {
                Text(String(format: "%.0f%%", p))
                    .font(FM.F.mono(10)).foregroundStyle(FM.C.accent)
            }
        }
        .frame(width: Self.cellWidth, alignment: .trailing)
    }
}

/// 구단 엠블럼. **팩이 없거나 그 구단 그림이 없으면 아무것도 그리지 않는다** —
/// 자리만 잡아 두면 목록에 빈 네모가 줄줄이 생긴다.
///
/// 파일을 그릴 때마다 여는 것은 목록에서 비싸다. 같은 구단이 한 화면에 여러 번 나오므로
/// 열어 둔 그림을 들고 있는다 — 스무 구단쯤이라 메모리는 문제가 안 된다.
struct EmblemView: View {
    let model: AppModel
    let player: Player
    var size: CGFloat = 18

    var body: some View {
        if let img = EmblemCache.shared.image(model.emblem(for: player)) {
            Image(nsImage: img)
                .resizable().aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        }
    }
}

/// 열어 둔 엠블럼.
///
/// **원본을 그대로 들고 있지 않는다.** 엠블럼은 512×512인데 화면에서는 18pt로 그린다.
/// 원본을 담아 두면 한 장이 1MB(512×512×4)이고, 표를 스크롤하며 구단이 쌓이면 수백 MB가
/// 된다 — 보이지도 않는 해상도로.
///
/// 그래서 담을 때 **그리는 크기의 두 배**(레티나 몫)로 줄여서 담고, 개수도 묶어 둔다.
@MainActor
final class EmblemCache {
    static let shared = EmblemCache()

    /// 담아 두는 한 변의 픽셀. 가장 크게 그리는 곳이 18pt라 레티나에서도 남는다.
    private let side: CGFloat = 48
    /// 몇 장까지 들고 있을 것인가. 한 화면에 200줄이 뜨고 구단은 그보다 적다.
    private let limit = 300

    private var byPath = [String: NSImage]()
    /// 넘칠 때 오래된 것부터 버리려면 들어온 순서를 알아야 한다.
    private var order = [String]()

    func image(_ url: URL?) -> NSImage? {
        guard let url else { return nil }
        if let hit = byPath[url.path] { return hit }
        guard let src = NSImage(contentsOf: url) else { return nil }

        let small = NSImage(size: NSSize(width: side, height: side))
        small.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        src.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        small.unlockFocus()

        byPath[url.path] = small
        order.append(url.path)
        if order.count > limit {
            let gone = order.removeFirst()
            byPath[gone] = nil
        }
        return small
    }
}

/// 산점도 — **두 지표가 어긋나는 선수**를 찾는 판.
///
/// 표는 한 지표로 줄을 세운다. 여기서 보이는 것은 다른 것이다: 기대 득점은 높은데 골이
/// 없는 선수, 압박은 많은데 태클이 없는 선수 — 한 줄로는 안 보이고 두 축에 놓아야 보인다.
///
/// **축이 원값인지 백분위인지는 표본이 정한다.** 리그가 하나면 원값 그대로 그려 크기까지
/// 읽히고, 리그가 여럿이면 백분위로 그린다 — 원값으로 한 판에 찍으면 점이 리그별로
/// 덩이져 보이는데 그건 선수의 차이가 아니라 리그의 차이다. 어느 쪽인지는 축 이름이 말한다.
struct ScatterPlot: View {
    let model: AppModel
    @State private var hovered: StatTable.Point.ID?

    private var points: [StatTable.Point] { model.statPoints }

    var body: some View {
        GeometryReader { geo in
            let pad: CGFloat = 44
            let w = max(1, geo.size.width - pad * 2)
            let h = max(1, geo.size.height - pad * 2)
            let xs = points.map(\.x), ys = points.map(\.y)
            let x0 = xs.min() ?? 0, x1 = max(xs.max() ?? 1, (xs.min() ?? 0) + 0.001)
            let y0 = ys.min() ?? 0, y1 = max(ys.max() ?? 1, (ys.min() ?? 0) + 0.001)

            ZStack(alignment: .topLeading) {
                axes(pad: pad, w: w, h: h, x0: x0, x1: x1, y0: y0, y1: y1)
                ForEach(points) { p in
                    let cx = pad + CGFloat((p.x - x0) / (x1 - x0)) * w
                    let cy = pad + h - CGFloat((p.y - y0) / (y1 - y0)) * h
                    let mine = p.player.club == model.snapshot?.me.club
                    // **점보다 훨씬 넓은 자리에서 잡는다.** 점은 7pt라 그 위에 마우스를
                    // 정확히 올리는 것이 사실상 불가능하다 — 이름표를 만들어 놓고도
                    // 뜨지 않던 이유가 이것이었다.
                    Circle()
                        .fill(Color.clear)
                        .frame(width: Self.hitSize, height: Self.hitSize)
                        .overlay {
                            Circle()
                                .fill(mine ? FM.C.warn : FM.C.accent)
                                .opacity(hovered == nil || hovered == p.id ? 0.75 : 0.28)
                                .frame(width: mine ? 9 : 7, height: mine ? 9 : 7)
                        }
                        // **`.position` 보다 먼저 붙여야 한다.** `.position` 은 부모 크기를
                        // 다 차지하는 뷰를 돌려주므로, 뒤에 붙이면 점 하나의 감지 영역이
                        // 판 전체가 된다 — 맨 위에 그려진 마지막 점이 모든 마우스와
                        // 클릭을 가로챈다.
                        .contentShape(Circle())
                        .onHover { hovered = $0 ? p.id : (hovered == p.id ? nil : hovered) }
                        .onTapGesture { model.selectedPlayer = p.player }
                        .position(x: cx, y: cy)
                }
                if let id = hovered, let p = points.first(where: { $0.id == id }) {
                    label(p, pad: pad, w: w, h: h, x0: x0, x1: x1, y0: y0, y1: y1)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    /// 축과 이름. **백분위로 그렸으면 축 이름이 그렇게 말한다** — 안 적으면 같은 판이
    /// 어떤 날은 원값, 어떤 날은 백분위인데 보는 사람은 알 수가 없다.
    /// 점을 잡는 자리의 크기. 점 자체는 7pt지만 그 위에 마우스를 정확히 올릴 수는 없다.
    static let hitSize: CGFloat = 22

    private func axes(pad: CGFloat, w: CGFloat, h: CGFloat,
                      x0: Double, x1: Double, y0: Double, y1: Double) -> some View {
        let suffix = model.statPointsArePercentile ? " (백분위)" : ""
        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: pad, y: pad))
                p.addLine(to: CGPoint(x: pad, y: pad + h))
                p.addLine(to: CGPoint(x: pad + w, y: pad + h))
            }
            .stroke(FM.C.border, lineWidth: 1)

            Text(model.statX.koreanName + suffix)
                .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .position(x: pad + w / 2, y: pad + h + 26)
            // **세로축 이름은 안 돌린다.** 라틴은 돌려도 읽히지만 한글은 글자마다
            // 방향이 꺾여 읽기 나쁘다. 축 위쪽에 가로로 눕혀 둔다.
            Text(model.statY.koreanName + suffix)
                .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .fixedSize()
                .position(x: pad + 2, y: pad - 14)

            ForEach([(x0, CGFloat(0)), (x1, w)], id: \.1) { v, dx in
                Text(model.statX.text(v, basis: model.statBasis))
                    .font(FM.F.mono(10)).foregroundStyle(FM.C.inkGhost)
                    .position(x: pad + dx, y: pad + h + 11)
            }
            ForEach([(y0, h), (y1, CGFloat(0))], id: \.1) { v, dy in
                Text(model.statY.text(v, basis: model.statBasis))
                    .font(FM.F.mono(10)).foregroundStyle(FM.C.inkGhost)
                    .position(x: pad - 14, y: pad + dy)
            }
        }
    }

    /// 이름표를 놓을 가로 자리. 판 안에 들어오게 잡는다.
    private func labelX(_ cx: CGFloat, pad: CGFloat, w: CGFloat) -> CGFloat {
        let half: CGFloat = 84
        let wanted = cx > pad + w / 2 ? cx - half : cx + half
        // 판이 이름표보다 좁을 수도 있으니 가운데로 물러선다.
        guard w > half * 2 else { return pad + w / 2 }
        return min(max(wanted, pad + half), pad + w - half)
    }

    private func label(_ p: StatTable.Point, pad: CGFloat, w: CGFloat, h: CGFloat,
                       x0: Double, x1: Double, y0: Double, y1: Double) -> some View {
        let cx = pad + CGFloat((p.x - x0) / (x1 - x0)) * w
        let cy = pad + h - CGFloat((p.y - y0) / (y1 - y0)) * h
        return VStack(alignment: .leading, spacing: 1) {
            Text(p.player.displayName).font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.ink)
            Text("\(model.statX.text(p.x, basis: model.statBasis))"
                 + " · \(model.statY.text(p.y, basis: model.statBasis))")
                .font(FM.F.mono(11)).foregroundStyle(FM.C.inkFaint)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(FM.C.surface, in: RoundedRectangle(cornerRadius: FM.R.chip))
        .overlay(RoundedRectangle(cornerRadius: FM.R.chip).stroke(FM.C.popoverBorder, lineWidth: 1))
        // 점 위가 아니라 옆에 둔다 — 위에 두면 그 점을 가려 무엇을 가리키는지 사라진다.
        // 오른쪽 절반에 있는 점은 **왼쪽으로 뒤집는다.** 안 그러면 오른쪽 끝 점의
        // 이름표가 판 밖으로 밀려 잘린다 — 정작 눈에 띄는 선수가 거기 있다.
        .position(x: labelX(cx, pad: pad, w: w), y: max(cy - 16, pad + 8))
        .allowsHitTesting(false)
    }
}
