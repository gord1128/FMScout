import SwiftUI
import FMScoutKit

/// 1b — AI 우선 커맨드 레이아웃.
///
/// 60px 상단 바 + 가운데 840px 질의창 + 세 장 카드. 조언자가 실제로 답을 하게 된 뒤에야
/// 이 배치가 뜻이 있다 — 동작하지 않는 입력창을 화면 한가운데 두면 그건 가구다.
/// 키가 없으면 질의창 대신 그 사실을 적는다.
struct CommandLayout: View {
    let model: AppModel
    @Binding var section: Region
    @Binding var question: String
    @State private var showingMore = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(FM.C.border)
            if section == .dashboard {
                ScrollView {
                    VStack(spacing: 0) {
                        hero
                        Divider().overlay(FM.C.border)
                        if model.askState != .idle {
                            AnswerPanel(model: model)
                                .padding(.horizontal, 28).padding(.top, 24)
                        }
                        cards
                    }
                }
                .background(FM.C.appBG)
            } else {
                // 다른 구역을 고르면 그 화면을 그린다. 질의창은 대시보드의 것이라 함께 내린다 —
                // 상단 바에 늘 붙어 있게 하면 화면마다 두 개의 입력이 겹친다.
                SectionContent(model: model, section: section)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 28) {
            BrandLockup()
            ForEach(Region.primary) { s in tab(s) }
            overflow
            Spacer()
            HStack(spacing: 9) {
                Circle().fill(model.connection == .live ? FM.C.accent : FM.C.neutralBar)
                    .frame(width: 6, height: 6)
                Text(model.snapshot?.me.club ?? "—")
                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                Text(model.snapshot?.date.map(String.init(describing:)) ?? "")
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.inkGhost)
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                .stroke(FM.C.border, lineWidth: 1))
        }
        .padding(.horizontal, 28)
        .frame(height: 60)
        .background(FM.C.surface)
    }

    private func tab(_ s: Region) -> some View {
        Button { section = s } label: {
            Text(s.rawValue)
                .font(FM.F.sans(14, section == s ? .semibold : .regular))
                .foregroundStyle(section == s ? FM.C.ink : FM.C.inkFaint)
                .padding(.vertical, 19)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(section == s ? FM.C.accent : .clear)
                        .frame(height: 2)
                }
        }
        .buttonStyle(.plain)
    }

    /// 상단 바에 자리가 없는 나머지 화면들.
    ///
    /// 지금 보고 있는 화면이 이 안에 있으면 버튼이 그 이름을 달고 선택된 것으로 보인다 —
    /// 그러지 않으면 숏리스트를 열어 놓고도 상단 바 어디에도 표시가 없어, 자기가 어디에
    /// 있는지 알 수 없게 된다.
    ///
    /// `Menu`도 `Picker`도 이 앱 안에서는 아무것도 그리지 않는다. 원인을 못 찾아서
    /// 버튼과 팝오버로 직접 만든다 — 어차피 선택지가 다섯이라 목록으로 충분하다.
    private var overflow: some View {
        let rest = Region.allCases.filter { !$0.isPrimary }
        let here = rest.contains(section)
        return Button { showingMore.toggle() } label: {
            HStack(spacing: 5) {
                Text(here ? section.rawValue : "더보기")
                    .font(FM.F.sans(14, here ? .semibold : .regular))
                Text("▾").font(FM.F.sans(10))
            }
            .foregroundStyle(here ? FM.C.ink : FM.C.inkFaint)
            .padding(.vertical, 19)
            .overlay(alignment: .bottom) {
                Rectangle().fill(here ? FM.C.accent : .clear).frame(height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showingMore, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rest) { s in
                    Button {
                        section = s
                        showingMore = false
                    } label: {
                        HStack {
                            Text(s.rawValue)
                                .font(FM.F.sans(13, section == s ? .semibold : .regular))
                                .foregroundStyle(section == s ? FM.C.accent : FM.C.ink)
                            Spacer(minLength: 20)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
            .frame(width: 170)
            // 팝오버는 시스템 반투명 배경 위에 그려져서, 밝은 테마의 글자색을 그대로 쓰면
            // 어두운 바탕에 어두운 글씨가 된다. 바탕을 직접 칠한다.
            .background(FM.C.surface)
        }
    }

    /// 예산 도달 여부의 색. 초과는 잘못이 아니라 사실이므로 경고색까지만 쓴다.
    private func reachColor(_ r: Budget.Reach) -> Color {
        switch r {
        case .comfortable: FM.C.accent
        case .stretch: FM.C.warn
        case .beyond: FM.C.danger
        case .unpriced: FM.C.inkGhost
        }
    }

    private var hero: some View {
        VStack(spacing: 16) {
            Text("무엇을 찾고 계신가요?")
                .font(FM.F.sans(22, .semibold)).foregroundStyle(FM.C.ink)
            AskField(model: model, text: $question) {
                let q = question
                Task { await model.ask(q) }
            }
            .frame(maxWidth: 840)
            .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { s in
                    Button {
                        question = s
                        Task { await model.ask(s) }
                    } label: {
                        Text(s)
                            .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(FM.C.surface, in: Capsule())
                            .overlay(Capsule().stroke(FM.C.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.advisorAvailable)
                }
            }
        }
        .padding(.horizontal, 28).padding(.top, 38).padding(.bottom, 26)
        .frame(maxWidth: .infinity)
        .background(FM.C.appBG)
    }

    /// 제안 문구는 **이 앱이 실제로 답할 수 있는 것**만 넣는다.
    /// 디자인 예시의 "우리 전술에 맞는" 같은 건 전술 데이터가 없어 답하지 못한다.
    private let suggestions = [
        "왼쪽 수비 누구 데려오면 돼?",
        "계약 1년 남은 선수 있어?",
        "성장 여지 큰 어린 선수 추천해줘",
        "비EU 자리 남아 있어?",
    ]

    private var cards: some View {
        HStack(alignment: .top, spacing: 18) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text("스쿼드 약점").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    ForEach(model.analysis?.concerns.prefix(4) ?? [], id: \.position) { r in
                        HStack(spacing: 10) {
                            Text(r.position.koreanName)
                                .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
                                .frame(width: 74, alignment: .leading)
                            Bar(value: (r.starter?.percentile ?? 0) / 100, height: 6,
                                fill: r.verdict == .weak ? FM.C.danger : FM.C.warn)
                            Text("\(Int(r.starter?.percentile ?? 0))")
                                .font(FM.F.mono(13)).foregroundStyle(FM.C.ink)
                                .frame(width: 26, alignment: .trailing)
                        }
                    }
                    Divider().overlay(FM.C.borderSoft)
                    Text(model.plan.map { "\($0.scope.label) 기준" } ?? "")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text("영입 후보").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    ForEach(Array((model.plan?.incoming.prefix(5) ?? []).enumerated()),
                            id: \.element.player.id) { i, t in
                        HStack(spacing: 10) {
                            Text("\(i + 1)").font(FM.F.mono(12))
                                .foregroundStyle(FM.C.inkGhost).frame(width: 14)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(t.player.displayName)
                                    .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
                                Text(t.player.club ?? "무소속")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            // 이 자리에서 가장 중요한 사실은 점수가 아니라 **살 수 있느냐**다.
                            // 화면이 그 말을 하지 않는 동안 목록은 실현 가능한 계획처럼 보였다 —
                            // 가격을 모르는 선수와 예산을 넘는 선수가 같은 얼굴로 섞여 있었다.
                            if let b = model.budget {
                                let r = b.reach(for: t.player)
                                Text(r.koreanName)
                                    .font(FM.F.meta).foregroundStyle(reachColor(r))
                                    .fixedSize()
                            }
                            Text(String(format: "%.1f", t.score))
                                .font(FM.F.mono(13, .semibold)).foregroundStyle(FM.C.accent)
                        }
                    }
                }
            }
            Card(surface: FM.C.dark, border: FM.C.darkLine) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("등록 상황").font(FM.F.sans(15, .semibold)).foregroundStyle(.white)
                    if let reg = model.registration {
                        Text(reg.summary).font(FM.F.caption).foregroundStyle(FM.C.darkText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let uefa = model.continentalRegistration {
                        Divider().overlay(FM.C.darkLine)
                        Text("유럽 대회 A리스트").font(FM.F.mono(11))
                            .foregroundStyle(FM.C.lime)
                        Text(uefa.summary).font(FM.F.caption).foregroundStyle(FM.C.darkText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
    }
}
