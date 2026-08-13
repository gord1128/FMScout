import SwiftUI

/// 브랜드 마크 "픽" — 폭이 줄어드는 가로 막대 넷.
///
/// 1위 막대만 강조색이고 **혼자 왼쪽으로 튀어나온다.** 색을 뺏겨도(모노크롬 메뉴 막대,
/// 시스템 틴트) 그 오버행 하나로 순위가 읽히기 때문에, 어떤 크기에서도 오버행을 지운다.
/// 사각형뿐이라 SVG를 들이지 않고 코드로 그린다.
///
/// 기하는 1024pt 아이콘 캔버스 기준값을 그대로 비례 축소한 것이다 —
/// 마크 상자 660×587 · 막대 높이 104 · 간격 57 · 폭 660/437/330/243 · 오버행 88 · 반경 10.
/// **개별 값을 손대지 말고 세트째 키운다.**
struct BrandMark: View {
    /// 마크 상자의 높이. 폭은 비율로 따라온다.
    var height: CGFloat = 18
    /// 1위 막대. 밝은 면에서는 강조색, 어두운 면에서는 라임.
    var rankOne: Color = FM.C.accent
    /// 나머지 셋. 밝은 면에서는 잉크, 어두운 면에서는 흰색.
    var rest: Color = BrandMark.ink

    /// §Brand가 마크에 지정한 잉크. 본문 잉크(#191A17)보다 한 단 더 검다.
    static let ink = Color(light: 0x0E0F0D, dark: 0xF1F6F2)

    // 1024pt 캔버스 기준값.
    private static let box = CGSize(width: 660, height: 587)
    private static let barHeight: CGFloat = 104
    private static let barGap: CGFloat = 57
    private static let barWidths: [CGFloat] = [660, 437, 330, 243]
    private static let overhang: CGFloat = 88
    private static let barRadius: CGFloat = 10

    /// 마크 상자의 폭 대 높이.
    static let aspect = box.width / box.height

    /// 로크업의 간격 규칙("막대 높이 하나")에 쓰라고 밖으로 낸다.
    var barHeight: CGFloat { height * Self.barHeight / Self.box.height }

    var body: some View {
        let unit = height / Self.box.height
        VStack(alignment: .leading, spacing: Self.barGap * unit) {
            ForEach(Array(Self.barWidths.enumerated()), id: \.offset) { i, w in
                RoundedRectangle(cornerRadius: Self.barRadius * unit)
                    .fill(i == 0 ? rankOne : rest)
                    .frame(width: w * unit, height: Self.barHeight * unit)
                    // 1위만 왼쪽으로 튀어나온다 — 나머지 셋이 오버행만큼 들어간다.
                    .padding(.leading, i == 0 ? 0 : Self.overhang * unit)
            }
        }
        .frame(width: Self.box.width * unit, height: height, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// 마크 + 워드마크 가로 로크업. 앱 안에서는 `FM26` 한정어를 쓰지 않는다.
///
/// 워드마크는 **언제나 소문자** `scout`. 자간을 벌리거나 대문자로 쓰지 않는다.
/// 음수 자간은 라틴 전용 문자열에만 허용되므로 여기서는 규칙에 걸리지 않는다.
struct BrandLockup: View {
    var markHeight: CGFloat = 18
    var wordSize: CGFloat = 15
    var rankOne: Color = FM.C.accent
    var rest: Color = BrandMark.ink

    var body: some View {
        let mark = BrandMark(height: markHeight, rankOne: rankOne, rest: rest)
        // 로크업 간격은 막대 높이 하나.
        HStack(spacing: mark.barHeight) {
            mark
            Text("scout")
                .font(FM.F.display(wordSize, .semibold))
                .tracking(-0.045 * wordSize)
                .foregroundStyle(rest)
        }
        .accessibilityElement()
        .accessibilityLabel("scout")
    }
}
