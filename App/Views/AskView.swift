import SwiftUI
import FMScoutKit

/// 헤더의 자연어 질문창. 디자인 1a의 "AI 검색 필드"를 그 자리에 그대로 둔다.
struct AskField: View {
    let model: AppModel
    @Binding var text: String
    @FocusState private var focused: Bool
    let onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Text("AI")
                .font(FM.F.mono(12, .semibold))
                .foregroundStyle(model.advisorAvailable ? FM.C.accent : FM.C.neutralBar)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(FM.F.sans(14))
                .foregroundStyle(FM.C.ink)
                .focused($focused)
                .disabled(!model.advisorAvailable)
                .onSubmit(onSubmit)
            if case .thinking = model.askState {
                ProgressView().controlSize(.small)
            } else if !text.isEmpty {
                Button {
                    text = ""
                    model.clearAnswer()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(FM.C.neutralBar)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 9)
        .background(FM.C.neutralTag, in: RoundedRectangle(cornerRadius: FM.R.input))
        .overlay(RoundedRectangle(cornerRadius: FM.R.input).stroke(FM.C.border, lineWidth: 1))
    }

    private var placeholder: String {
        model.advisorAvailable
            ? "무엇이든 물어보세요 — 예: 왼쪽 수비 누구 데려오면 돼?"
            : "API 키가 없어 AI 리포트와 질문창이 꺼져 있습니다"
    }
}

/// 질문에 대한 답. **해석된 조건을 답변보다 먼저 보여 준다** — 잘못 읽었다면
/// 사용자가 답을 읽기 전에 알아채야 하고, 그게 이 화면의 존재 이유다.
struct AnswerPanel: View {
    let model: AppModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text("질문").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                    Spacer()
                    Button("닫기") { model.clearAnswer() }
                        .buttonStyle(.plain)
                        .font(FM.F.meta).foregroundStyle(FM.C.accent)
                }
                Text(model.lastQuestion)
                    .font(FM.F.body).foregroundStyle(FM.C.ink2)
                    .fixedSize(horizontal: false, vertical: true)

                if let intent = model.lastIntent {
                    interpretation(intent)
                }

                switch model.askState {
                case .thinking:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("답 쓰는 중…").font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    }
                case .answered(let text):
                    Divider().overlay(FM.C.borderSoft)
                    // 조언자는 시키지 않아도 마크다운을 섞어 보낸다.
                    Text(markdown: text)
                        .font(FM.F.sans(14))
                        .lineSpacing(4)
                        .foregroundStyle(FM.C.ink2)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                case .failed(let why):
                    Divider().overlay(FM.C.borderSoft)
                    Text(why).font(FM.F.caption).foregroundStyle(FM.C.danger)
                        .fixedSize(horizontal: false, vertical: true)
                case .idle:
                    EmptyView()
                }
            }
        }
    }

    /// 디자인 화면 3의 "해석된 조건" 행. 토큰으로 보여 주어 사용자가 오해를 잡을 수 있게 한다.
    private func interpretation(_ intent: QuestionIntent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("해석된 조건").font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                token(intent.kind.koreanName)
                ForEach(model.resolved, id: \.name) { r in
                    // 실제 선수로 풀렸으면 그 이름을, 아니면 못 찾았다고 정직하게 말한다.
                    if let p = r.players.first {
                        token("\(p.displayName)\(r.players.count > 1 ? " 외 \(r.players.count - 1)" : "")")
                    } else {
                        token("\(r.name) — 못 찾음", tone: .danger)
                    }
                }
                Spacer(minLength: 0)
            }
            // 동명이인이 있으면 누구를 골랐는지 밝힌다. 조용히 하나를 고르면 틀렸을 때 알 수 없다.
            ForEach(model.resolved.filter { $0.players.count > 1 }, id: \.name) { r in
                Text("「\(r.name)」 후보 \(r.players.count)명 — "
                     + r.players.map { "\($0.displayName)(\($0.club ?? "무소속"))" }
                        .joined(separator: ", "))
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func token(_ text: String, tone: StatusPill.Tone = .ok) -> some View {
        Text(text)
            .font(FM.F.mono(12))
            .foregroundStyle(tone == .danger ? FM.C.danger : FM.C.accent)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(tone == .danger ? FM.C.dangerBG : FM.C.accentSoft,
                        in: RoundedRectangle(cornerRadius: 5))
    }
}

extension QuestionIntent.Kind {
    var koreanName: String {
        switch self {
        case .aboutPlayers: "선수 질문"
        case .squadOrPosition: "스쿼드·포지션"
        case .registration: "등록 규정"
        case .unsupported: "데이터 없음"
        case .other: "범위 밖"
        }
    }
}
