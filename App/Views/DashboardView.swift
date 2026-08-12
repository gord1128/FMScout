import SwiftUI
import FMScoutKit

/// 대시보드 — 가운데 질의창과 카드 세 장.
///
/// 셸이 직접 그리던 것을 여기로 옮겼다. 이 파일에는 원래 **사이드바 셸(1a)의 대시보드**가
/// 있었는데, 1a가 폐기된 뒤로는 아무도 열 수 없는 화면이었다. 라우팅은 남아 있고 본문에는
/// 닿지 못하는 모양이라, 예전에 한 번 당한 것과 똑같아서 지운다.
struct DashboardBody: View {
    let model: AppModel
    @Binding var question: String

    var body: some View {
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
