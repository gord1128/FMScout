import SwiftUI
import FMScoutKit

/// 선수 검색 — 268px 필터 패널 + 결과 표.
///
/// 디자인의 "해석된 조건" 행을 그대로 둔다. 필터 칩과 같은 조건 객체를 쓰므로
/// 어느 쪽을 건드려도 토큰이 함께 움직인다 — 둘이 따로 놀면 사용자는 자기가 무엇을
/// 찾고 있는지 알 수 없게 된다.
struct SearchView: View {
    @Bindable var model: AppModel
    /// ⌘F 가 켜 두는 깃발. 받으면 입력칸에 초점을 주고 다시 내린다.
    var focusRequest: Binding<Bool> = .constant(false)
    @FocusState private var searchFocused: Bool
    @State private var typingTask: Task<Void, Never>?

    /// 결과는 모델이 들고 있다. 탭을 옮겼다 돌아와도 조건이 그대로면 다시 찾지 않는다.
    private var hits: [PlayerHit] { model.sortedHits }

    var body: some View {
        HStack(spacing: 0) {
            filters
            results
        }
        .background(FM.C.appBG)
        .onChange(of: focusRequest.wrappedValue) {
            guard focusRequest.wrappedValue else { return }
            searchFocused = true
            focusRequest.wrappedValue = false
        }
        // 스냅샷이 바뀌면 다시 찾는다 — 새로 읽어 온 뒤에도 옛 결과가 남아 있으면 안 된다.
        .task(id: model.snapshot?.date) { run() }
    }

    private func run() { model.search() }

    /// 글자가 멈추면 찾는다.
    private func typing() {
        typingTask?.cancel()
        typingTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            run()
        }
    }

    // ── 필터 ────────────────────────────────────────────────────────────────

    private var filters: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("필터").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)

                group("포지션") {
                    FlowChips(items: Position.allCases.filter { $0 != .sw }) { p in
                        Chip(text: p.koreanName,
                             selected: model.query.positions.contains(p)) {
                            if model.query.positions.contains(p) {
                                model.query.positions.remove(p)
                            } else {
                                model.query.positions.insert(p)
                            }
                            run()
                        }
                    }
                }

                group("나이") {
                    FlowChips(items: [21, 23, 25, 30]) { age in
                        Chip(text: "\(age)세 이하", selected: model.query.maxAge == age) {
                            model.query.maxAge = model.query.maxAge == age ? nil : age
                            run()
                        }
                    }
                }

                group("가이드 가치") {
                    VStack(alignment: .leading, spacing: 6) {
                        FlowChips(items: [10, 25, 50, 100]) { m in
                            Chip(text: "\(model.money(m * 1_000_000)) 이하",
                                 selected: model.query.maxValue == m * 1_000_000) {
                                let v = m * 1_000_000
                                model.query.maxValue = model.query.maxValue == v ? nil : v
                                run()
                            }
                        }
                        // 예산을 모르는 덤프에서는 이 칩을 아예 내지 않는다. 0을 예산으로 삼으면
                        // 아무도 안 남고, 사용자는 그걸 "후보가 없다"로 읽는다.
                        if let budget = model.budget?.transfer, budget > 0 {
                            Chip(text: "이적 예산 안 (\(model.money(budget)))",
                                 selected: model.query.maxValue == budget) {
                                model.query.maxValue = model.query.maxValue == budget ? nil : budget
                                run()
                            }
                        }
                        Text("가이드 가치를 모르는 선수는 여기서 빠집니다 — 값이 없는 것과 싼 것은 다릅니다.")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                group("조건") {
                    VStack(alignment: .leading, spacing: 6) {
                        Chip(text: "성장 여지 있음", selected: model.query.onlyWithGrowth) {
                            model.query.onlyWithGrowth.toggle(); run()
                        }
                        Chip(text: "등록 가능만", selected: model.query.onlyRegistrable) {
                            model.query.onlyRegistrable.toggle(); run()
                        }
                        Chip(text: "덜 알려진 선수", selected: model.query.onlyLesserKnown) {
                            model.query.onlyLesserKnown.toggle(); run()
                        }
                        Chip(text: "계약 1년 이하", selected: model.query.maxContractMonths != nil) {
                            model.query.maxContractMonths =
                                model.query.maxContractMonths == nil ? 12 : nil
                            run()
                        }
                        // 기본으로 켜 두지 않는다. 이 풀은 3만 명이고 대부분 열여섯·열일곱
                        // 살이라, 어떤 조건을 걸어도 목록이 그 나이로 덮인다.
                        Chip(text: "리저브·유스 포함", selected: model.query.includeYouth) {
                            model.query.includeYouth.toggle(); run()
                        }
                        Text("유스는 등번호가 없어 이 조건을 켜지 않으면 이름으로도 찾히지 않습니다.")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Button("필터 지우기") {
                    // 자연어로 넣은 이름은 남긴다 — 디자인이 그렇게 규정한다.
                    let text = model.query.text
                    model.query = PlayerQuery()
                    model.query.text = text
                    run()
                }
                .buttonStyle(.plain)
                .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
            }
            .padding(20)
        }
        .frame(minWidth: 268, maxWidth: 268)
        .background(FM.C.surface)
        .overlay(alignment: .trailing) { Rectangle().fill(FM.C.border).frame(width: 1) }
    }

    private func group<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            UppercaseLabel(text: title)
            content()
        }
    }

    // ── 결과 ────────────────────────────────────────────────────────────────

    private var results: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("이름으로 검색 — 한글·라틴 모두 됩니다", text: $model.query.text)
                        .textFieldStyle(.plain)
                        .font(FM.F.sans(14))
                        .onSubmit(run)
                        .focused($searchFocused)
                        // **칩은 즉시 도는데 글자만 Enter 를 기다렸다.** 같은 화면의 입력이
                        // 서로 다른 규칙을 쓰면, 타이핑해 놓고 결과가 안 바뀌는 동안
                        // 이전 결과와 이전 개수를 사실로 읽게 된다.
                        //
                        // 타건마다 6.8만 명을 훑지는 않는다. 멈춘 뒤 250ms 에 한 번 돌고,
                        // 뒤이은 요청은 세대 번호가 걸러 낸다.
                        .onChange(of: model.query.text) { typing() }
                        .padding(.horizontal, 13).padding(.vertical, 9)
                        .background(FM.C.appBG, in: RoundedRectangle(cornerRadius: FM.R.input))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.input)
                            .stroke(FM.C.border, lineWidth: 1))
                    if model.isSearching {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("\(hits.count)명")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    }
                }
                if !model.query.tokens.isEmpty {
                    HStack(spacing: 6) {
                        Text("해석된 조건").font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                        ForEach(model.query.tokens, id: \.self) { t in
                            Text(t)
                                .font(FM.F.mono(12)).foregroundStyle(FM.C.accent)
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(FM.C.accentSoft,
                                            in: RoundedRectangle(cornerRadius: 5))
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 18)
            .background(FM.C.surface)
            .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }

            if hits.isEmpty {
                VStack(spacing: 8) {
                    // 아직 찾는 중인데 "없습니다"라고 적으면 안 된다.
                    if model.isSearching {
                        ProgressView().controlSize(.small)
                        Text("찾는 중…").font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                    } else {
                        Text("조건에 맞는 선수가 없습니다")
                            .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                        Text("가장 좁은 조건을 하나 풀어 보세요.")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                columnHeader.tableBodyWidth()
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(hits, id: \.player.id) { hit in
                            HitRow(model: model, hit: hit)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(FM.C.divider).frame(height: 1)
                                }
                                .tableBodyWidth()
                        }
                    }
                }
            }
        }
    }
}

extension SearchView {
    /// 열 머리글. **없는 동안 화면에서 가장 큰 숫자가 무엇인지 아무 데도 없었다** —
    /// 85.1이 무엇의 점수인지, 옆의 `—` 열이 무엇인지 말해 주지 않았다.
    /// 누르면 그 열로 줄을 세운다(스탯 표와 같은 손놀림).
    fileprivate var columnHeader: some View {
        HStack(spacing: 0) {
            UppercaseLabel(text: "선수")
                .frame(maxWidth: .infinity, alignment: .leading)
            SortHandle(title: "나이", active: model.searchSort == .age, alignment: .leading) {
                model.searchSort = .age
            }
            .frame(width: HitRow.ageWidth)
            UppercaseLabel(text: "가장 맞는 역할")
                .frame(width: HitRow.roleWidth, alignment: .leading)
            SortHandle(title: "적합도", active: model.searchSort == .score) {
                model.searchSort = .score
            }
            .frame(width: HitRow.scoreWidth)
            SortHandle(title: "성장", active: model.searchSort == .growth) {
                model.searchSort = .growth
            }
            .frame(width: HitRow.growthWidth)
            SortHandle(title: "가이드 가치", active: model.searchSort == .value) {
                model.searchSort = .value
            }
            .frame(width: HitRow.valueWidth)
            Text("").frame(width: HitRow.actionWidth)
        }
        .padding(.horizontal, 24).padding(.vertical, 8)
        .background(FM.C.sunken)
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.border).frame(height: 1) }
    }
}

struct HitRow: View {
    /// 머리글과 줄이 **같은 값을 봐야** 어긋나지 않는다.
    static let ageWidth: CGFloat = 54
    static let roleWidth: CGFloat = 140
    static let scoreWidth: CGFloat = 60
    static let growthWidth: CGFloat = 60
    static let valueWidth: CGFloat = 76
    static let actionWidth: CGFloat = 56

    let model: AppModel
    let hit: PlayerHit
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(hit.player.displayName)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Text("\(hit.player.club ?? "무소속") · \(hit.player.league ?? "")")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(hit.age.map { "\($0)세" } ?? "—")
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: HitRow.ageWidth, alignment: .leading)
            Text(hit.role.koreanName)
                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: HitRow.roleWidth, alignment: .leading).lineLimit(1)
            Text(String(format: "%.1f", hit.score))
                .font(FM.F.mono(14, .semibold)).foregroundStyle(FM.C.ink)
                .frame(width: HitRow.scoreWidth, alignment: .trailing).fixedSize()
            Text(hit.growth.map { String(format: "↗%.1f", $0) } ?? "—")
                .font(FM.F.mono(13))
                .foregroundStyle(hit.growth == nil ? FM.C.neutralBar : FM.C.accent)
                .frame(width: HitRow.growthWidth, alignment: .trailing).fixedSize()
            Text(hit.player.guideValue > 0
                 ? model.money(hit.player.guideValue) : "—")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: HitRow.valueWidth, alignment: .trailing).fixedSize()

            HStack(spacing: 6) {
                ShortlistPicker(model: model, player: hit.player) {
                    Image(systemName: model.isShortlisted(hit.player) ? "star.fill" : "star")
                        // 비활성 아이콘에 `neutralBar` 를 쓰면 흰 바탕에서 대비가
                        // 1.68:1 이라 아이콘이 있는지조차 안 보인다(비텍스트 기준 3:1).
                        .foregroundStyle(model.isShortlisted(hit.player)
                                         ? FM.C.accent : FM.C.inkGhost)
                }
                .fixedSize()
                Button {
                    model.toggleCompare(hit.player)
                } label: {
                    Image(systemName: model.comparing.contains { $0.id == hit.player.id }
                          ? "square.split.2x1.fill" : "square.split.2x1")
                        .foregroundStyle(model.comparing.contains { $0.id == hit.player.id }
                                         ? FM.C.accent : FM.C.inkGhost)
                }
                .buttonStyle(.plain).fmTooltip("비교에 올리기")
            }
            .frame(width: HitRow.actionWidth, alignment: .trailing)
        }
        .padding(.horizontal, 24).padding(.vertical, 13)
        .background(hovering ? FM.C.sunken : FM.C.surface)
        .contentShape(Rectangle())
        .onTapGesture { model.selectedPlayer = hit.player }
        .onHover { hovering = $0 }
    }
}

// ── 작은 조각 ───────────────────────────────────────────────────────────────

struct Chip: View {
    let text: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(FM.F.sans(12))
                .foregroundStyle(selected ? FM.C.accent : FM.C.inkFaint)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(selected ? FM.C.accentSoft : FM.C.surface,
                            in: RoundedRectangle(cornerRadius: FM.R.chip))
                .overlay(RoundedRectangle(cornerRadius: FM.R.chip)
                    .stroke(selected ? FM.C.accentBorder : FM.C.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// 칩을 줄바꿈해 흘려 놓는다.
struct FlowChips<T: Hashable, C: View>: View {
    let items: [T]
    @ViewBuilder let content: (T) -> C

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 6)],
                  alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { content($0) }
        }
    }
}
