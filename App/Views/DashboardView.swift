import SwiftUI
import FMScoutKit

/// 대시보드 — 가운데 질의창과 카드 세 장.
///
/// 셸이 직접 그리던 것을 여기로 옮겼다. 이 파일에는 원래 **사이드바 셸(1a)의 대시보드**가
/// 있었는데, 1a가 폐기된 뒤로는 아무도 열 수 없는 화면이었다. 라우팅은 남아 있고 본문에는
/// 닿지 못하는 모양이라, 예전에 한 번 당한 것과 똑같아서 지운다.
struct DashboardBody: View {
    @Environment(\.confirm) private var confirm
    let model: AppModel
    @Binding var question: String
    /// 빈 상태가 가리키는 화면으로 실제로 건너갈 수 있게 한다.
    @Environment(\.goToRegion) private var goToRegion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                Divider().overlay(FM.C.border)
                if model.askState != .idle {
                    AnswerPanel(model: model)
                        .padding(.horizontal, 28).padding(.top, 24)
                }
                BriefingCard(model: model)
                    .padding(.horizontal, 28).padding(.top, 24)
                cards
            }
        }
        .background(FM.C.appBG)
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
            Text("무엇이든 묻기")
                .font(FM.F.sans(22, .semibold)).foregroundStyle(FM.C.ink)
            AskField(model: model, text: $question) {
                let q = question
                askingFirst(model, confirm) { Task { await model.ask(q) } }
            }
            .frame(maxWidth: 840)
            .shadow(color: FM.C.shadowCard, radius: 6, y: 3)
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { s in
                    Button {
                        question = s
                        askingFirst(model, confirm) { Task { await model.ask(s) } }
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
                    // **아직 못 읽은 것과 없는 것은 다르다.** 읽는 중에 "없습니다"라고
                    // 적으면 거짓말이 되므로, 판정이 나온 뒤에만 없다고 말한다.
                    if let analysis = model.analysis, analysis.concerns.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("평균 아래인 자리 없음")
                                .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink2)
                            Text("열한 자리 모두 같은 기준 클럽의 중간값 위.")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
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
                    if let plan = model.plan, plan.incoming.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("추린 후보 없음")
                                .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink2)
                            Text("지금 기준으로 우리보다 나은 선수를 못 찾음.")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                                .fixedSize(horizontal: false, vertical: true)
                            // **실제로 있는 조작만 가리킨다.** 가라고만 하고 갈 길을 안 주면
                            // 시킨 대로 갔는데 아무것도 없는 것과 같아진다.
                            Button("AI 리포트에서 기준 넓히기") { goToRegion(.report) }
                                .buttonStyle(.plain)
                                .font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.accent)
                                .padding(.top, 2)
                        }
                    }
                    // 바로 위 카드가 「평균 아래인 자리가 없습니다」라고 말한 다음 후보를
                    // 다섯 명 늘어놓으면 둘이 어긋난 것처럼 읽힌다. 무엇을 추린 목록인지 밝힌다.
                    if let plan = model.plan, !plan.incoming.isEmpty,
                       plan.incoming.allSatisfy({ !$0.fillsWeakness }) {
                        Text("약점을 메우는 영입이 아니라 주전을 한 단계 올리는 후보.")
                            .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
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
                            // 이적 가치를 모르는 선수와 예산을 넘는 선수가 같은 얼굴로 섞여 있었다.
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
                    Text("등록 상황").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.onDark)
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

/// AI 브리핑 — 대시보드 맨 위의 어두운 카드.
///
/// **이름과 달리 AI가 쓰지 않는다.** 여기 적히는 것은 전부 앱이 이미 계산해 둔 값이라
/// 모델에게 다시 말하게 하면 틀릴 여지만 생기고, 키가 없는 사람에게는 빈 카드가 된다.
/// 문장은 `Briefing`이 만든다.
///
/// 어두운 팔레트는 전술 화면 잔디와 같은 것을 쓴다. 이 카드는 대시보드에서 유일하게
/// "지금 이것부터 보라"고 말하는 자리라, 흰 카드 사이에서 한 장만 색이 다르다.
struct BriefingCard: View {
    let model: AppModel

    private var briefing: Briefing {
        Briefing(renewals: model.renewals, succession: model.succession,
                 diff: model.diff,
                 targets: (model.plan?.incoming ?? []) + model.listedUpgrades)
    }

    var body: some View {
        // 할 말이 없으면 카드를 그리지 않는다. 빈 카드는 고장으로 읽힌다.
        if !briefing.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("AI 브리핑")
                    .font(FM.F.sans(19, .semibold)).foregroundStyle(FM.C.darkText)
                    .padding(.bottom, 18)

                ForEach(Array(briefing.items.enumerated()), id: \.element.id) { i, item in
                    if i > 0 {
                        Rectangle().fill(FM.C.darkLine).frame(height: 1)
                            .padding(.vertical, 14)
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        Text(item.kind.koreanName)
                            .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.lime)
                        Text(item.text)
                            .font(FM.F.sans(14)).foregroundStyle(FM.C.darkText)
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    // 이름이 적혀 있으면 눌러서 그 선수로 간다. 읽고 나서 할 일이
                    // 그것뿐인데 다시 찾아 들어가게 두지 않는다.
                    .onTapGesture { if let p = item.player { model.selectedPlayer = p } }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FM.C.dark)
            .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
        }
    }
}
