import SwiftUI
import FMScoutKit

/// AI 추천 리포트 — 본문 + 320px 판단 근거 레일.
///
/// 디자인의 가중치(전술40/성장30/실현20/재정10)는 **쓰지 않기로 했다.** 순위는
/// `TransferPlan`이 매기고, 덮는 자리 전부에서 얻는 개선 폭의 합 하나로 정해진다 —
/// 단위가 같은 값만 더하므로 가중치가 필요 없다. 선수 선발 문헌에서도 가중치는 데이터가
/// 아니라 전문가의 쌍대비교에서 나온다: 찾아올 정답이 없고 지어내는 절차만 있다.
/// 나이·예산·성장은 사실로 표시하고 순위에는 넣지 않는다. **레일에는 그렇다고 적는다.**
struct ReportView: View {
    @Environment(\.confirm) private var confirm
    let model: AppModel
    @State private var narrative: String?
    @State private var loading = false
    /// 판단 근거를 펴 둘까. **기억한다** — 매번 접게 하면 접을 수 있다는 것이 뜻이 없다.
    @AppStorage("reportRationaleOpen") private var showRationale = true
    @State private var failure: String?

    private var plan: TransferPlan? { model.plan }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    head
                    ForEach(Array((plan?.incoming.prefix(5) ?? []).enumerated()),
                            id: \.element.player.id) { i, t in
                        CandidateCard(model: model, rank: i + 1, target: t)
                    }
                    // 제목이 이미 「지금은 보강할 자리가 없습니다」이고 본문도 0명을 말한다.
                    // 같은 사실을 세 번 적는 대신, 여기서는 **다음에 할 일**만 말한다.
                    if plan?.incoming.isEmpty ?? true {
                        Card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("기준 넓히기")
                                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                                Text(markdown: "후보는 **우리 이하 네임밸류 클럽**에서만 추림. "
                                     + "울타리를 넓히면 살 수 없는 선수까지 섞임 — "
                                     + "지금 없다는 건 그 안에 없다는 뜻.")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 36).padding(.vertical, 30)
            }
            rationale
        }
        .background(FM.C.surface)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            UppercaseLabel(text: "영입 브리핑")
            Text(headline).font(FM.F.screenTitle).foregroundStyle(FM.C.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let narrative {
                // 조언자는 시키지 않아도 마크다운을 섞어 보낸다.
                Text(markdown: narrative)
                    .font(FM.F.sans(15)).lineSpacing(5).foregroundStyle(FM.C.ink2)
                    .textSelection(.enabled)
                    .frame(maxWidth: 760, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            } else if loading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("브리핑 쓰는 중…").font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                }
            } else {
                HStack(spacing: 10) {
                    Text(lede).font(FM.F.sans(15)).lineSpacing(5).foregroundStyle(FM.C.ink2)
                        .frame(maxWidth: 760, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // 후보가 0명이면 브리핑에 쓸 것이 없다. 눌러도 될 것처럼 두지 않는다.
                if model.advisorAvailable, !(plan?.incoming.isEmpty ?? true) {
                    FMButton(title: "AI 브리핑 만들기") {
                        askingFirst(model, confirm) { Task { await write() } }
                    }
                }
            }
            if let failure {
                Text(failure).font(FM.F.meta).foregroundStyle(FM.C.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 헤드라인·리드는 **규칙 엔진이 쓴다.** 모델이 없어도 리포트가 성립해야 하고,
    /// 여기 들어갈 사실은 이미 계산이 끝나 있다.
    private var headline: String {
        guard let plan, let first = plan.incoming.first else { return "지금은 보강할 자리 없음" }
        let where_ = first.positions.map(\.koreanName).joined(separator: "·")
        // 약점이 없는 세이브에서도 목록이 찬다. 그때 「먼저 채운다」고 하면 있지도 않은
        // 구멍을 말하는 것이 된다 — 1순위가 무엇을 하는 영입인지에 따라 갈라 쓴다.
        return first.fillsWeakness
            ? "\(where_)\(where_.objectParticle) 먼저 채운다"
            : "\(where_)\(where_.objectParticle) 한 단계 올린다"
    }

    private var lede: String {
        guard let plan, let analysis = model.analysis else { return "" }
        let weak = analysis.concerns.prefix(3).map { $0.position.koreanName }
            .joined(separator: ", ")
        let n = plan.incoming.count
        let upgrades = plan.incoming.filter { !$0.fillsWeakness }.count
        // 뒤처지는 자리가 없으면 빈 문자열에 조사만 붙어 「가 뒤처집니다」가 된다.
        var out = weak.isEmpty
            ? "\(plan.scope.label) 기준으로 뒤처지는 자리 없음. "
            : "\(plan.scope.label) 기준으로 \(weak)\(weak.subjectParticle) 뒤처짐. "
        out += "우리 이하 네임밸류 클럽에서 \(n)명 추림. "
        if upgrades > 0 {
            out += upgrades == n
                ? "약점을 메우는 영입이 아니라 주전을 한 단계 올리는 영입. "
                : "그중 \(upgrades)명은 약점이 아니라 주전을 한 단계 올리는 영입. "
        }
        return out + "후보마다 지금 등록되는지도 붙임."
    }

    private func write() async {
        guard let snapshot = model.snapshot, let plan else { return }
        loading = true; failure = nil
        defer { loading = false }
        let context = AdvisorContext.brief(snapshot: snapshot, plan: plan,
                                           tactic: model.tactic, currency: model.currency)
        do {
            let advisor = GeminiAdvisor()
            narrative = try await advisor.narrate(
                context: context,
                question: "이번 이적시장에서 무엇을 먼저 해야 하는지 4~6문장으로 정리해줘.")
        } catch {
            failure = error.localizedDescription
        }
    }

    /// 판단 근거 레일. **본문과 따로 구른다.**
    ///
    /// 예전에는 이 레일이 `ScrollView` 없이 서 있었다. 항목 일곱 개가 전부
    /// `fixedSize(vertical:)`라 레일이 요구하는 최소 높이가 900px을 넘었고, 창이 그보다
    /// 낮으면 셸의 `VStack`이 넘쳐서 **상단 바가 창 위로 밀려나 사라졌다.** 화면 하나가
    /// 앱의 길잡이를 통째로 지운 셈이다 — 레일은 구르고, 셸은 넘침을 막는다.
    private var rationale: some View {
        ScrollView {
            rationaleBody
        }
        .frame(width: 320)
        .frame(maxHeight: .infinity)
        .background(FM.C.sunken)
        .overlay(alignment: .leading) { Rectangle().fill(FM.C.border).frame(width: 1) }
    }

    private var rationaleBody: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 처음 한 번은 값어치가 크지만 두 번째부터는 같은 방법론을 매번 읽어야 했다.
            // 값어치를 줄이는 게 아니라 **두 번째부터의 값어치에 맞추는** 것이다.
            Button { showRationale.toggle() } label: {
                HStack(spacing: 6) {
                    Text("판단 근거").font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                    Text(showRationale ? "▾" : "▸")
                        .font(FM.F.sans(11)).foregroundStyle(FM.C.inkGhost)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showRationale ? "펼쳐짐" : "접힘")
            if showRationale {
            factor("순위 기준", "지금 스쿼드 대비 얼마나 나아지는지 그 폭만 봄. "
                   + "여러 자리 커버해도 가중치 **없음** — 실제 이득만큼만 반영. "
                   + "아래 항목은 후보를 추리거나 설명할 뿐 순위엔 안 들어감.")
            factor("전술 적합도", "역할별 가중치를 건 능력치 점수. 메타 계층(가속·속도가 가장 무거움) "
                   + "적용해 0~100으로 정규화. 개선 폭이 여기서 나옴.")
            factor("성장 여지", "23세 이하만. 포지션군 성장 곡선과 나이별 실현 계수로 "
                   + "도달 가능한 역할 점수를 냄. **표시만 하고 순위엔 안 들어감.**")
            factor("등록 가능 여부", "대회 등록 규정으로 확인. 정원·비EU 쿼터·외국인 "
                   + "골키퍼 금지까지 봄.")
            factor("나이", "순위엔 안 들어감. 대신 **몇 년 더 쓸 수 있는지**를 따로 냄 — "
                   + "역할이 요구하는 속성에 나이를 먹이고, 그 나이의 평균 잔여 커리어로 "
                   + "상한을 둠. 스피드형은 많이 깎이고 판단형은 거의 안 깎임. "
                   + "어디까지나 **추정치**.")
            factor("예산", "이적료는 이적 예산과, 주급은 우리 급여 서열과 견줌. "
                   + "표시만 하고 점수엔 안 넣음 — 예산 넘는 선수도 팔고 나면 살 수 있음.")
            factor("현실성", "우리보다 네임밸류 높은 클럽 선수는 기본 제외. 점수 아니라 필터링.")
            VStack(alignment: .leading, spacing: 6) {
                Divider().overlay(FM.C.borderSoft)
                Text(provenance).font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
            }
        }
        .padding(.horizontal, 22).padding(.vertical, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func factor(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(FM.F.sans(13, .semibold)).foregroundStyle(FM.C.ink)
            Text(markdown: body).font(FM.F.sans(13)).lineSpacing(3)
                .foregroundStyle(FM.C.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var provenance: String {
        let date = model.snapshot?.date.map(String.init(describing:)) ?? "?"
        let n = model.snapshot?.players.count ?? 0
        let budget = model.budget.map { " 이적 예산 \(model.money($0.transfer))." } ?? ""
        return "출처: 인게임 \(date) 스냅샷 · 선수 \(n.formatted())명.\(budget) "
            + "순위는 능력치로만 셈. 시즌 기록은 읽지만 이 계산엔 안 넣음."
    }
}

struct CandidateCard: View {
    let model: AppModel
    let rank: Int
    let target: TransferPlan.Target

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 22) {
                VStack(spacing: 8) {
                    Text("\(rank)").font(FM.F.mono(12)).foregroundStyle(FM.C.inkGhost)
                    RoundedRectangle(cornerRadius: FM.R.tile)
                        .fill(FM.C.accentSoft).frame(width: 52, height: 52)
                        // 「콜 파머」의 앞 두 자는 「콜 」이라 뒤에 공백이 남는다.
                        .overlay(Text(String(target.player.displayName.prefix(2))
                            .trimmingCharacters(in: .whitespaces))
                            .font(FM.F.mono(15, .semibold)).foregroundStyle(FM.C.accent))
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(target.player.displayName)
                            .font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                        Spacer()
                        Text(String(format: "%.1f", target.score))
                            .font(FM.F.mono(20, .semibold)).foregroundStyle(FM.C.accent)
                    }
                    Text(meta).font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    Text(argument).font(FM.F.sans(14)).lineSpacing(4)
                        .foregroundStyle(FM.C.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        ForEach(tags, id: \.self) { t in
                            Text(t).font(FM.F.sans(12)).foregroundStyle(FM.C.inkMuted)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(FM.C.neutralTag,
                                            in: RoundedRectangle(cornerRadius: 5))
                        }
                        Spacer()
                        Button("상세") { model.selectedPlayer = target.player }
                            .buttonStyle(.plain)
                            .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
                    }
                }
            }
        }
    }

    private var meta: String {
        [target.player.club ?? "무소속",
         target.positions.map(\.koreanName).joined(separator: "·"),
         target.age.map { "\($0)세" } ?? "",
         target.player.nationality ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// 근거 문장도 규칙 엔진이 쓴다. 숫자를 문장으로 옮기는 데 모델은 필요 없고,
    /// 모델을 쓰면 그 숫자가 틀릴 수 있다.
    private var argument: String {
        // 약점인지 아닌지는 바로 아래 표가 말한다. 여기서 또 적으면 리드까지 셋이 된다.
        var parts: [String] = []
        parts.append("현재 우리 최고보다 " + String(format: "%.1f", target.improvement) + "점 높음.")
        if let g = target.projected.map({ $0 - target.score }), g > 0 {
            parts.append("성장 여지가 " + String(format: "%.1f", g) + "점 더 남음.")
        }
        if target.positions.count > 1 {
            parts.append("한 명으로 \(target.positions.count)자리 커버.")
        }
        if let m = target.monthsLeftOnContract, m <= 12 {
            parts.append("계약 \(m)개월 남음 — 협상 여지 큼.")
        }
        if let y = target.usefulYears, y <= 2 {
            parts.append("다만 이 수준을 유지하는 기간이 \(y)년으로 짧음.")
        }
        if !target.solvesSuccession {
            parts.append("이 자리 주전도 서른 넘음 — 같은 문제를 한 번 더 미루는 영입.")
        }
        if !target.canRegister {
            parts.append("다만 지금은 등록 불가.")
        }
        if let b = model.budget, let note = b.note(for: target.player, squad: model.snapshot?.squad ?? []) {
            parts.append(note + ".")
        }
        return parts.joined(separator: " ")
    }

    private var tags: [String] {
        // 목록에 약점을 메우는 영입과 그냥 더 나은 선수가 섞여 있다. 어느 쪽인지 말하지
        // 않으면 잘 돌아가는 자리의 후보가 구멍처럼 읽힌다.
        var out = [target.fillsWeakness ? "약점 보강" : "주전 대체", target.fitness.koreanName]
        if let y = target.usefulYears {
            out.append("\(y)년")
        } else {
            out.append("6년+")
        }
        out.append(target.role.koreanName)
        if let b = model.budget {
            let r = b.reach(for: target.player)
            if r != .unpriced { out.append(r.koreanName) }
        }
        if target.player.guideValue > 0 {
            out.append(model.money(target.player.guideValue))
        }
        out.append(target.canRegister ? "등록 가능" : "등록 불가")
        return out
    }
}
