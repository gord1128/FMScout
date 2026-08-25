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
    /// 트레이의 `나란히 보기`가 선수 비교 화면으로 건너가는 길.
    @Environment(\.goToRegion) private var goToRegion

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

                chosenColumns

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
                            Text(markdown: "**숙련도 최고치를 주 포지션으로 봅니다** — 그 자리도 "
                                 + "소화할 수 있는 선수가 아니라, 그 자리가 주 자리인 선수만 나옵니다.")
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
                        VStack(alignment: .leading, spacing: 6) {
                            FlowChips(items: StatColumn.all.filter { $0.group == g }) { c in
                                // 마지막 하나 남은 열은 끌 수 없다. 눌러도 아무 일이 없으면
                                // 고장으로 읽히므로 **누를 수 없다는 것을 보이게** 한다.
                                let locked = model.statColumns == [c]
                                Chip(text: c.koreanName,
                                     selected: model.statColumns.contains(c)) {
                                    toggle(c)
                                }
                                .disabled(locked)
                                .opacity(locked ? 0.5 : 1)
                            }
                            if model.statColumns.count == 1,
                               StatColumn.all.filter({ $0.group == g })
                                   .contains(model.statColumns[0]) {
                                Text("열이 하나는 있어야 합니다 — 다른 지표를 먼저 고르세요.")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                                    .fixedSize(horizontal: false, vertical: true)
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

    /// 고른 지표를 패널 맨 위에 다시 모은다.
    ///
    /// 지표 칩 23개는 다섯 묶음에 흩어져 있다. 지금 무엇을 고른 상태인지 확인하려면 그
    /// 다섯을 다시 훑어야 하는데, 표에 이미 열로 서 있는 것들이라 **여기 모아 두면 한
    /// 번에 보이고 빼는 것도 여기서 된다.** 끌어 놓으면 열 순서가 바뀐다.
    private var chosenColumns: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                UppercaseLabel(text: "고른 지표")
                Spacer(minLength: 0)
                Text("\(model.statColumns.count) / \(StatColumn.all.count)")
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 6)],
                      alignment: .leading, spacing: 6) {
                ForEach(model.statColumns) { c in chosenChip(c) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(FM.C.sunken, in: RoundedRectangle(cornerRadius: FM.R.input))
        .overlay(RoundedRectangle(cornerRadius: FM.R.input)
            .stroke(FM.C.borderSoft, lineWidth: 1))
    }

    private func chosenChip(_ c: StatColumn) -> some View {
        HStack(spacing: 5) {
            Text(c.koreanName)
                .font(FM.F.sans(12)).foregroundStyle(FM.C.accent).lineLimit(1)
            // **마지막 하나는 못 뺀다** — 열이 하나도 없으면 표가 아니다.
            if model.statColumns.count > 1 {
                Button { toggle(c) } label: {
                    Text("×").font(FM.F.sans(13)).foregroundStyle(FM.C.accent.opacity(0.65))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(c.koreanName) 열 빼기")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: FM.R.chip))
        .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
            .stroke(FM.C.accentBorder, lineWidth: 1))
        .draggable(c.id) {
            Text(c.koreanName).font(FM.F.sans(12)).foregroundStyle(FM.C.accent)
        }
        .dropDestination(for: String.self) { ids, _ in move(ids, before: c) }
    }

    /// 끌어 놓은 열을 그 자리로 옮긴다. **이 순서가 곧 표의 열 순서다.**
    private func move(_ ids: [String], before target: StatColumn) -> Bool {
        guard let id = ids.first, id != target.id,
              let from = model.statColumns.firstIndex(where: { $0.id == id }),
              let to = model.statColumns.firstIndex(of: target) else { return false }
        let moved = model.statColumns.remove(at: from)
        model.statColumns.insert(moved, at: to)
        run()
        return true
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
            // 트레이는 표와 산점도 **둘 다 위에** 있다. 모드를 바꾼다고 담아 둔 것이
            // 사라지면, 산점도에서 찾아 담고 표로 돌아오는 길이 끊긴다.
            if !model.comparing.isEmpty { compareTray }
            if model.statMode == "scatter" {
                if model.statPoints.isEmpty { empty } else { scatter }
            } else if rows.isEmpty {
                empty
            } else {
                table
                footnotes
            }
        }
    }

    /// 표. **열이 넘치면 가로로 민다.**
    ///
    /// 지표는 스물셋까지 고를 수 있고 한 칸은 104pt다. 좁은 창에서 남는 폭을 선수 이름
    /// 칸이 혼자 감당하게 두면 **이름이 한 글자씩 세로로 쪼개진다** — 실제로 그랬다.
    /// 이름 칸에 바닥을 주고, 그래도 넘치면 표를 미는 쪽이 맞다.
    private var table: some View {
        GeometryReader { geo in
            let fixed = 48 + StatRow.rankWidth + StatRow.ageWidth + StatRow.minutesWidth
                + StatRow.actionWidth + StatRow.cellWidth * CGFloat(model.statColumns.count)
            let name = max(StatRow.nameMinWidth, geo.size.width - fixed)
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    columnHeader(nameWidth: name)
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()),
                                    id: \.element.id) { i, row in
                                StatRow(model: model, rank: i + 1, row: row,
                                        columns: model.statColumns, sortBy: model.statColumn,
                                        basis: model.statBasis, nameWidth: name)
                                    .overlay(alignment: .bottom) {
                                        Rectangle().fill(FM.C.divider).frame(height: 1)
                                    }
                            }
                        }
                    }
                }
                .frame(width: fixed + name, alignment: .leading)
            }
        }
    }

    /// 담긴 선수를 이고 있는 줄. **담긴 것이 있을 때만** 자리를 잡는다.
    ///
    /// 스탯은 깔때기다 — 조건을 걸고 줄을 세우면 두세 명이 남고, 다음에 할 일은 나란히
    /// 보기 아니면 담기다. 출구가 없으면 이름을 눈으로 옮겨 적고 선수 비교 화면에서
    /// 처음부터 다시 찾게 된다.
    private var compareTray: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                Text("비교 \(model.comparing.count)명")
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.accent)
                Text(model.comparing.map(\.displayName).joined(separator: " · "))
                    .font(FM.F.sans(13)).foregroundStyle(FM.C.ink2).lineLimit(1)
                Spacer(minLength: 8)
                FMButton(title: "나란히 보기") { goToRegion(.compare) }
                // **확인창을 띄우지 않는다** — 되돌릴 수 있는 조작은 확인하지 않는다(2n).
                Button("모두 빼기") { model.clearComparing() }
                    .buttonStyle(.plain)
                    .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
            }
            // 상한에서 다섯째를 누르면 버튼만 눌리고 아무 일도 안 일어난다 — 고장으로
            // 읽힌다. 무엇을 해야 담기는지를 그 자리에서 말한다.
            if let name = model.compareRejected {
                Text(markdown: "「\(name)」 — 비교는 넷까지입니다. "
                     + "트레이에서 하나를 빼고 다시 담으세요.")
                    .font(FM.F.meta).foregroundStyle(FM.C.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(FM.C.tint, in: RoundedRectangle(cornerRadius: FM.R.input))
        .overlay(RoundedRectangle(cornerRadius: FM.R.input)
            .stroke(FM.C.accentBorder, lineWidth: 1))
        .padding(.horizontal, 24).padding(.vertical, 10)
        .background(FM.C.surface)
    }

    /// 표 아래의 두 문장. **값이 없는 칸이 왜 없는지**를 표가 스스로 말한다.
    private var footnotes: some View {
        VStack(alignment: .leading, spacing: 5) {
            // 사라진 줄은 조용히 없어진다. 몇 명이 왜 빠졌는지 적지 않으면, 표가 짧아진
            // 것을 조건 탓으로 읽고 조건을 푼다 — 풀어도 안 돌아온다.
            if model.statDroppedBySort > 0 {
                Text(markdown: "「\(model.statColumn.koreanName)」에 값이 없는 "
                     + "**\(model.statDroppedBySort)명**은 이 정렬에서 빠졌습니다. "
                     + "다른 열로 정렬하면 —로 돌아옵니다.")
            }
            Text(markdown: "압박·인터셉트·스프린트·이동 거리·키 패스가 **—** 인 것은 그 선수가 "
                 + "안 했다는 뜻이 아니라, **그 리그가 그 지표를 기록하지 않는다**는 뜻입니다. "
                 + "세이브에 그 리그를 불러오면 값이 생깁니다. 패스·태클·슈팅은 어디서나 기록됩니다.")
        }
        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background(FM.C.surface)
        .overlay(alignment: .top) { Rectangle().fill(FM.C.border).frame(height: 1) }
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
                // 없어서 고장으로 읽힌다. **흐리게 두지도 않는다** — 있는데 못 누르는 것과
                // 아예 해당이 없는 것은 다르다.
                if model.statColumn.takesBasis {
                    FMSegment(options: [("total", "총량"), ("per90", "90분당")],
                              selection: Binding(
                                get: { model.statBasis == .per90 ? "per90" : "total" },
                                set: { model.statBasis = $0 == "per90" ? .per90 : .total; run() }))
                }
                FMSegment(options: [("table", "표"), ("scatter", "산점도")],
                          selection: Binding(get: { model.statMode },
                                             set: { model.statMode = $0; run() }))
            }
            Text(markdown: "**백분위는 그 선수 자신의 리그 안**에서 매깁니다 — 90분당 패스 "
                 + "시도가 약한 리그와 강한 리그 사이에 두 배 넘게 차이 나서, 원값만으로는 "
                 + "리그를 가로질러 견줄 수 없습니다. 열 머리글을 누르면 그 열로 줄을 세웁니다.")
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
    private func columnHeader(nameWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            Text("").frame(width: StatRow.rankWidth)
            Text("선수").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .padding(.leading, 14).frame(width: nameWidth, alignment: .leading)
            Text("나이").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .frame(width: StatRow.ageWidth, alignment: .leading)
            Text("출전").font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                .frame(width: StatRow.minutesWidth, alignment: .trailing)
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
                .accessibilityAddTraits(.isHeader)
                .accessibilityValue(model.statColumn == c ? "내림차순 정렬 중" : "누르면 이 열로 정렬")
            }
            // 줄마다 나타나는 `비교`·`담기`가 서는 자리. 머리글은 비워 둔다.
            Text("").frame(width: StatRow.actionWidth)
        }
        .padding(.horizontal, 24).padding(.vertical, 8)
        .background(FM.C.sunken)
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }
    }

    /// 산점도가 앉는 판. **높이를 고정한다** — 남는 세로를 다 먹으면 창 높이에 따라
    /// 같은 두 지표가 다른 모양으로 보인다.
    private var scatter: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScatterPlot(model: model)
                .frame(height: 480)
                .background(FM.C.sunken, in: RoundedRectangle(cornerRadius: FM.R.input))
                .overlay(RoundedRectangle(cornerRadius: FM.R.input)
                    .stroke(FM.C.borderSoft, lineWidth: 1))
            Text("점을 누르면 비교에 올라갑니다 · 두 번 누르면 선수 상세가 열립니다")
                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var empty: some View {
        VStack(spacing: 8) {
            if model.isComputingStats {
                ProgressView().controlSize(.small)
                Text("찾는 중…").font(FM.F.body).foregroundStyle(FM.C.inkFaint)
            } else {
                Text("이 지표로 볼 수 있는 선수가 없습니다")
                    .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                // 왜 비었는지 말해 주지 않으면 사용자는 고장으로 읽는다. 이 지표는
                // 세이브에 불러온 리그에서만 기록되므로 조건을 푸는 것으로는 안 채워진다.
                if model.statColumn.isUniversal {
                    Text(markdown: "압박·스프린트·이동 거리 같은 지표는 **세이브에 불러온 "
                         + "리그에서만** 기록됩니다. 조건을 풀어도 안 채워지고, 다음 세이브에서 "
                         + "리그를 더 불러야 생깁니다.")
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

/// 표의 한 줄. **원값 하나와 그 아래 백분위 트랙**이다.
///
/// 원값과 백분위를 숫자 둘로 적어 봤는데, 같은 굵기 계열이 붙어 서서 **어느 쪽이 순위를
/// 정하는지**가 안 보였다. 숫자는 하나만 읽히게 두고 백분위는 모양으로 옮긴다 — 눈이
/// 열을 따라 훑을 수 있고, 트랙이 없으면 백분위가 없는 것이라 `—` 규칙과 한 몸이 된다.
///
/// 정확한 백분위는 손을 올렸을 때와 음성으로 낸다. **트랙만으로 값을 전달하지 않는다.**
struct StatRow: View {
    /// 한 칸의 폭. 머리글과 줄이 **같은 값을 봐야** 어긋나지 않는다.
    static let cellWidth: CGFloat = 104
    static let rankWidth: CGFloat = 44
    static let ageWidth: CGFloat = 56
    static let minutesWidth: CGFloat = 82
    /// `비교`·`담기`가 서는 자리. 줄마다 상시로 두지 않고 손을 올렸을 때만 나타난다.
    static let actionWidth: CGFloat = 116
    /// 이름 칸의 바닥. 이보다 좁아지느니 표를 가로로 민다.
    static let nameMinWidth: CGFloat = 240

    let model: AppModel
    let rank: Int
    let row: StatTable.GridRow
    let columns: [StatColumn]
    let sortBy: StatColumn
    let basis: StatBasis
    /// 선수 칸의 폭. **머리글과 같은 값을 봐야** 어긋나지 않는다.
    let nameWidth: CGFloat
    @State private var hovering = false

    private var mine: Bool { row.player.club == model.snapshot?.me.club }
    private var compared: Bool { model.isComparing(row.player) }

    var body: some View {
        HStack(spacing: 0) {
            Text("\(rank)")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkGhost)
                .frame(width: Self.rankWidth, alignment: .trailing)

            HStack(spacing: 8) {
                EmblemView(model: model, player: row.player)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        // **`fixedSize` 를 걸지 않는다.** 이상 폭을 그대로 쓰겠다는 뜻이라
                        // `lineLimit(1)` 이 무력화되고, 서른다섯 자짜리 이름이 열 밖으로
                        // 나가 나이 칸을 덮는다(이 세이브에 스물다섯 자 이상이 71명 있다).
                        Text(row.player.displayName)
                            .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                            .lineLimit(1).truncationMode(.tail)
                        // **행 배경이 아니라 라벨이다** — 배경은 hover와 겹쳐서, 우리 선수
                        // 줄에 손을 올리면 표시가 사라진 것처럼 보인다.
                        if mine {
                            Text("우리")
                                .font(FM.F.sans(11, .semibold)).foregroundStyle(FM.C.warn)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(FM.C.warnBG, in: RoundedRectangle(cornerRadius: FM.R.pill))
                        }
                    }
                    Text("\(row.player.club ?? "무소속") · \(row.player.league ?? "")")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                }
            }
            .padding(.leading, 14)
            .frame(width: nameWidth, alignment: .leading)

            Text(model.snapshot?.age(of: row.player).map { "\($0)세" } ?? "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: Self.ageWidth, alignment: .trailing)

            Text(row.player.season.map { "\($0.minutes)분" } ?? "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkFaint)
                .frame(width: Self.minutesWidth, alignment: .trailing)

            ForEach(columns) { c in cell(c) }

            actions
        }
        .padding(.horizontal, 24).padding(.vertical, 11)
        .background(hovering ? FM.C.rowActive : .clear)
        // 줄에는 transform·그림자를 걸지 않는다. 표가 통째로 들썩인다.
        .animation(.easeInOut(duration: 0.12), value: hovering)
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = row.player }
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
    }

    /// 담고 나가는 자리.
    ///
    /// **체크박스 열을 만들지 않는다** — 아홉 줄 전부에 상시 칸을 내주는데 실제로 쓰는 건
    /// 두세 줄이다. 대신 손을 올린 줄에만 나타나고, **담긴 줄은 손을 떼도 표시가 남는다.**
    private var actions: some View {
        HStack(spacing: 6) {
            Spacer(minLength: 0)
            if compared {
                Button { model.toggleCompare(row.player) } label: {
                    Text("비교에 올림")
                        .font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.accent)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: FM.R.chip))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
                            .stroke(FM.C.accentBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .fmTooltip("비교에서 내리기")
            } else {
                Button { model.toggleCompare(row.player) } label: {
                    Text("비교").font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.accent)
                }
                .buttonStyle(.plain)
                .opacity(hovering ? 1 : 0)
                .allowsHitTesting(hovering)
            }
            ShortlistPicker(model: model, player: row.player) {
                Text(model.isShortlisted(row.player) ? "담김" : "담기")
                    .font(FM.F.sans(12, .semibold))
                    .foregroundStyle(model.isShortlisted(row.player) ? FM.C.accent : FM.C.inkMuted)
            }
            .fixedSize()
            .opacity(hovering || model.isShortlisted(row.player) ? 1 : 0)
            .allowsHitTesting(hovering || model.isShortlisted(row.player))
        }
        .animation(.easeInOut(duration: 0.12), value: hovering)
        .frame(width: Self.actionWidth, alignment: .trailing)
        .accessibilityHint(compared ? "비교에 \(model.comparing.count)명 담겨 있습니다" : "")
    }

    /// 한 칸 — 원값 하나와 그 아래 백분위 트랙.
    ///
    /// **값이 없으면 `—` 하나만 그린다.** 그 리그가 이 지표를 기록하지 않는다는 뜻이고,
    /// 0을 적으면 "안 한다"가 된다. **트랙도 그리지 않는다** — 0%로 그린 트랙은 리그
    /// 최하위라는, 있지도 않은 사실을 만든다.
    @ViewBuilder
    private func cell(_ c: StatColumn) -> some View {
        let x = row.cell(c)
        VStack(alignment: .trailing, spacing: 4) {
            Text(x.map { c.text($0.value, basis: basis) } ?? "—")
                .font(FM.F.mono(14, .semibold))
                .foregroundStyle(x == nil ? FM.C.inkGhost
                                 : (c == sortBy ? FM.C.ink : FM.C.ink2))
            // 표본이 얇은 리그에서는 백분위를 안 매긴다. 그때도 트랙은 없다.
            if let p = x?.percentile {
                Bar(value: p / 100, height: 4).frame(width: 64)
            }
        }
        .frame(width: Self.cellWidth, alignment: .trailing)
        .fmTooltip(tooltip(c, x))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.koreanName)
        .accessibilityValue(spoken(c, x))
    }

    private func tooltip(_ c: StatColumn, _ x: StatTable.Cell?) -> String {
        guard let x else { return "\(c.koreanName) — 이 리그는 이 지표를 기록하지 않습니다" }
        guard let p = x.percentile else {
            return "\(c.koreanName) \(c.text(x.value, basis: basis)) — 리그 표본이 얇아 백분위를 매기지 않았습니다"
        }
        return "\(c.koreanName) \(c.text(x.value, basis: basis)) · 리그 \(Int(p.rounded())) 백분위"
    }

    /// 소리로 읽는 값. **`—`를 그대로 읽히게 두지 않는다** — 줄표는 뜻이 아니다.
    private func spoken(_ c: StatColumn, _ x: StatTable.Cell?) -> String {
        guard let x else { return "값 없음, 이 리그는 이 지표를 기록하지 않습니다" }
        guard let p = x.percentile else { return c.text(x.value, basis: basis) }
        return "\(c.text(x.value, basis: basis)), 리그 \(Int(p.rounded())) 백분위"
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
    /// 축의 단위가 바뀐 **그 순간에만** 뜨는 한 줄.
    ///
    /// 리그 칩을 하나 지웠을 뿐인데 점이 전부 움직이면, 축 이름의 `(백분위)` 네 글자가
    /// 붙었다 떨어진 것을 알아채기 전까지는 판이 고장 난 것으로 읽힌다. 고르개를 하나 더
    /// 두는 대신 바뀐 사실만 그 자리에서 말하고 사라진다.
    @State private var unitNotice: String?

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
                    let held = model.isComparing(p.player)
                    // **점보다 훨씬 넓은 자리에서 잡는다.** 점은 7pt라 그 위에 마우스를
                    // 정확히 올리는 것이 사실상 불가능하다 — 이름표를 만들어 놓고도
                    // 뜨지 않던 이유가 이것이었다.
                    Circle()
                        .fill(Color.clear)
                        .frame(width: Self.hitSize, height: Self.hitSize)
                        .overlay {
                            // **우리 선수는 더 크고 흰 테를 두른다** — 남의 선수 예순 개
                            // 사이에서 색만으로는 안 찾아진다. 담아 둔 점도 테를 두른다.
                            Circle()
                                .fill(mine ? FM.C.warn : FM.C.accent)
                                .opacity(hovered == nil || hovered == p.id ? 0.8 : 0.45)
                                .frame(width: mine ? 13 : 9, height: mine ? 13 : 9)
                                .overlay {
                                    Circle().stroke(FM.C.surface, lineWidth: mine ? 2 : 0)
                                }
                                .overlay {
                                    Circle().stroke(FM.C.accent, lineWidth: held ? 2 : 0)
                                        .padding(-3)
                                }
                        }
                        // **`.position` 보다 먼저 붙여야 한다.** `.position` 은 부모 크기를
                        // 다 차지하는 뷰를 돌려주므로, 뒤에 붙이면 점 하나의 감지 영역이
                        // 판 전체가 된다 — 맨 위에 그려진 마지막 점이 모든 마우스와
                        // 클릭을 가로챈다.
                        .contentShape(Circle())
                        .onHover { hovered = $0 ? p.id : (hovered == p.id ? nil : hovered) }
                        // **표와 같은 트레이에 담는다.** 여기서 찾은 선수를 표로 돌아가
                        // 다시 찾게 하면, 어긋난 선수를 찾으라고 만든 판이 아무 데도
                        // 이어지지 않는다. 상세는 두 번 눌러 연다.
                        .onTapGesture(count: 2) { model.selectedPlayer = p.player }
                        .onTapGesture { model.toggleCompare(p.player) }
                        .position(x: cx, y: cy)
                }
                // 우리 선수의 이름은 **늘 붙어 있다.** 나머지는 손을 올렸을 때만 —
                // 예순세 개를 다 그리면 판이 글자로 덮인다.
                ForEach(ourLabels(pad: pad, w: w, h: h, x0: x0, x1: x1, y0: y0, y1: y1),
                        id: \.point.id) { placed in
                    if hovered != placed.point.id {
                        label(placed.point, pad: pad, w: w, h: h, x0: x0, x1: x1, y0: y0, y1: y1,
                              compact: true, y: placed.y)
                    }
                }
                if let id = hovered, let p = points.first(where: { $0.id == id }) {
                    label(p, pad: pad, w: w, h: h, x0: x0, x1: x1, y0: y0, y1: y1)
                }
                if let notice = unitNotice {
                    Text(notice)
                        .font(FM.F.meta).foregroundStyle(FM.C.ink)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(FM.C.surface, in: RoundedRectangle(cornerRadius: FM.R.chip))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
                            .stroke(FM.C.accentBorder, lineWidth: 1))
                        .position(x: pad + w / 2, y: pad + 10)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .animation(.easeOut(duration: 0.12), value: unitNotice)
        .onChange(of: model.statPointsArePercentile) { _, now in
            unitNotice = now
                ? "리그가 여럿이라 백분위로 바뀌었습니다"
                : "리그가 하나로 줄어 원값으로 바뀌었습니다"
            let shown = unitNotice
            Task {
                try? await Task.sleep(for: .seconds(5))
                if unitNotice == shown { unitNotice = nil }
            }
        }
    }

    /// 축과 이름. **백분위로 그렸으면 축 이름이 그렇게 말한다** — 안 적으면 같은 판이
    /// 어떤 날은 원값, 어떤 날은 백분위인데 보는 사람은 알 수가 없다.
    /// 점을 잡는 자리의 크기. 점 자체는 7pt지만 그 위에 마우스를 정확히 올릴 수는 없다.
    static let hitSize: CGFloat = 22

    private func axes(pad: CGFloat, w: CGFloat, h: CGFloat,
                      x0: Double, x1: Double, y0: Double, y1: Double) -> some View {
        let suffix = model.statPointsArePercentile ? " (백분위)" : ""
        return ZStack(alignment: .topLeading) {
            // 판을 넷으로 가르는 두 줄. **어긋난 선수는 대각선 두 구역에 있다** —
            // 줄이 없으면 어디부터가 "높은" 쪽인지 눈으로 재야 한다.
            Path { p in
                p.move(to: CGPoint(x: pad + w / 2, y: pad))
                p.addLine(to: CGPoint(x: pad + w / 2, y: pad + h))
                p.move(to: CGPoint(x: pad, y: pad + h / 2))
                p.addLine(to: CGPoint(x: pad + w, y: pad + h / 2))
            }
            .stroke(FM.C.neutralBar, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

            quadrants(pad: pad, w: w, h: h)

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

    /// 네 구역이 무엇인지. 판 안쪽 모서리에 작게 적는다 — 축 이름 둘만으로는 "여기가
    /// 둘 다 높은 쪽"이라는 것을 매번 다시 따져야 한다.
    private func quadrants(pad: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        let x = model.statX.koreanName, y = model.statY.koreanName
        let inset: CGFloat = 10
        return ZStack {
            corner("둘 다 높음", .topTrailing)
            corner("\(y)만 높음", .topLeading)
            corner("\(x)만 높음", .bottomTrailing)
            corner("둘 다 낮음", .bottomLeading)
        }
        // 축이 만드는 네모 안쪽으로 들여 놓는다. `position`은 글자 폭을 알아야 해서 못 쓴다.
        .frame(width: max(1, w - inset * 2), height: max(1, h - inset * 2))
        .offset(x: pad + inset, y: pad + inset)
        .allowsHitTesting(false)
    }

    private func corner(_ text: String, _ align: Alignment) -> some View {
        Text(text)
            .font(FM.F.sans(11)).foregroundStyle(FM.C.inkGhost)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: align)
    }

    /// 상시로 붙는 이름표의 자리.
    ///
    /// **우리 선수는 한 자리에 몰린다** — 골이 0인 선수가 판 바닥에 줄줄이 서고, 이름표를
    /// 점 위에 그대로 얹으면 글자가 서로 겹쳐 한 덩이가 된다(실제로 그랬다). 겹치는
    /// 이름표는 위로 한 칸씩 밀어 올린다. 점과 멀어지는 대신 전부 읽힌다.
    private func ourLabels(pad: CGFloat, w: CGFloat, h: CGFloat,
                           x0: Double, x1: Double, y0: Double, y1: Double)
        -> [(point: StatTable.Point, y: CGFloat)]
    {
        let mine = points.filter { $0.player.club == model.snapshot?.me.club }
        func at(_ p: StatTable.Point) -> (x: CGFloat, y: CGFloat) {
            (pad + CGFloat((p.x - x0) / (x1 - x0)) * w,
             pad + h - CGFloat((p.y - y0) / (y1 - y0)) * h)
        }
        var out = [(point: StatTable.Point, y: CGFloat)]()
        // 아래에 있는 것부터 자리를 잡는다. 위로 미는 방향과 순서를 맞춘다.
        for p in mine.sorted(by: { at($0).y > at($1).y }) {
            let here = at(p)
            var y = max(here.y - 16, pad + 8)
            let x = labelX(here.x, pad: pad, w: w)
            // 가로로 멀면 같은 높이여도 안 겹친다. 세로로만 민다.
            while out.contains(where: { placed in
                abs(labelX(at(placed.point).x, pad: pad, w: w) - x) < 150
                    && abs(placed.y - y) < 19
            }) {
                y -= 19
                if y < pad + 8 { y = pad + 8; break }
            }
            out.append((p, y))
        }
        return out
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
                       x0: Double, x1: Double, y0: Double, y1: Double,
                       compact: Bool = false, y: CGFloat? = nil) -> some View {
        let cx = pad + CGFloat((p.x - x0) / (x1 - x0)) * w
        let cy = pad + h - CGFloat((p.y - y0) / (y1 - y0)) * h
        return VStack(alignment: .leading, spacing: 1) {
            Text(p.player.displayName).font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.ink)
            // 상시로 붙는 이름표는 이름만 낸다. 숫자까지 늘 떠 있으면 우리 선수 여럿이
            // 몰린 자리가 글자 덩이가 된다.
            if !compact {
                Text("\(model.statX.text(p.x, basis: model.statBasis))"
                     + " · \(model.statY.text(p.y, basis: model.statBasis))")
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.inkFaint)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(FM.C.surface, in: RoundedRectangle(cornerRadius: FM.R.chip))
        .overlay(RoundedRectangle(cornerRadius: FM.R.chip).stroke(FM.C.popoverBorder, lineWidth: 1))
        // 점 위가 아니라 옆에 둔다 — 위에 두면 그 점을 가려 무엇을 가리키는지 사라진다.
        // 오른쪽 절반에 있는 점은 **왼쪽으로 뒤집는다.** 안 그러면 오른쪽 끝 점의
        // 이름표가 판 밖으로 밀려 잘린다 — 정작 눈에 띄는 선수가 거기 있다.
        .position(x: labelX(cx, pad: pad, w: w), y: y ?? max(cy - 16, pad + 8))
        .allowsHitTesting(false)
    }
}
