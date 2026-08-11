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
            // 대시보드도 다른 구역과 똑같이 여기로 내려보낸다. 예전에는 대시보드만 이 셸이
            // 직접 그리는 특례였고, 그래서 화면을 그리는 길이 두 벌이었다 — 한쪽만 손보다가
            // 상단 탭이 밑줄만 옮기고 본문은 그대로인 기간이 실제로 있었다. 길은 하나여야 한다.
            SectionContent(model: model, section: section, question: $question)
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

}
