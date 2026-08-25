import SwiftUI

/// 표의 정렬 손잡이 하나.
///
/// **스탯 표에만 있던 규칙을 꺼낸 것이다.** 검색·선수단·스탯이 같은 표를 세 벌의 규칙으로
/// 그리고 있었다 — 검색에는 머리글이 아예 없어서 화면에서 가장 큰 숫자(85.1)가 무엇인지
/// 말해 주지 않았고, 선수단에는 머리글이 있는데 눌러도 아무 일이 없었다. 한 화면에서 배운
/// 손놀림이 다음 화면에서 안 먹으면 그건 배운 것이 아니다.
///
/// **줄 세우는 열임을 `▾` 글자로 말한다.** 색이나 배경만으로 나타내면 흑백 출력과 고대비
/// 설정에서 사라진다. 폭은 화면마다 달라서 여기서 정하지 않는다 — 바깥에서 `frame` 으로 준다.
struct SortHandle: View {
    let title: String
    /// 지금 이 열로 줄을 세우고 있는가.
    let active: Bool
    var alignment: Alignment = .trailing
    let action: () -> Void

    private var trailing: Bool {
        alignment == .trailing || alignment == .bottomTrailing || alignment == .topTrailing
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if trailing { Spacer(minLength: 0) }
                Text(title)
                    .font(FM.F.sans(11, active ? .semibold : .regular))
                    .foregroundStyle(active ? FM.C.accent : FM.C.inkMuted)
                    .lineLimit(1)
                if active {
                    Text("▾").font(FM.F.sans(9)).foregroundStyle(FM.C.accent)
                }
                if !trailing { Spacer(minLength: 0) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(active ? "내림차순 정렬 중" : "누르면 이 열로 정렬")
    }
}

/// 표 본문의 최대 폭.
///
/// **창이 넓어지면 표가 넓어지는 게 아니라 여백이 넓어져야 한다.** 이름이 왼쪽 끝, 숫자가
/// 오른쪽 끝이고 그 사이 60%가 공백이면 줄마다 눈이 화면을 가로지른다. 1440에서는 더 벌어진다.
///
/// 값은 스탯 표가 여섯 열일 때 필요한 폭(1210)에 맞췄다 — 그보다 좁게 잡으면 스탯이
/// 가로로 밀리기 시작하는 지점이 앞당겨진다.
extension View {
    func tableBodyWidth() -> some View {
        frame(maxWidth: 1210)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
