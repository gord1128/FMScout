import SwiftUI
import FMScoutKit

/// 선수 비교 — 2~4명을 같은 역할 기준으로 나란히.
struct CompareView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(FM.C.border)
            if model.comparing.count < 2 {
                empty
            } else if let result = model.snapshot?.compare(model.comparing) {
                grid(result.role, result.rows)
            }
        }
        .background(FM.C.surface)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("선수 비교").font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
                if !model.comparing.isEmpty {
                    Text("비교에 올린 \(model.comparing.count)명 · 최대 4명")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                }
            }
            Spacer()
            if !model.comparing.isEmpty {
                Button("모두 빼기") { model.clearComparing() }
                    .buttonStyle(.plain)
                    .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 22)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Text("비교할 선수를 2명 이상 고르세요")
                .font(FM.F.sectionTitle).foregroundStyle(FM.C.ink)
            Text("선수 검색이나 스탯에서 줄에 손을 올리면 나타나는 「비교」를 누르면 여기 올라옵니다.")
                .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
        }
        // 두 문장을 한가운데 놓느라 화면 전체가 비었다. 위쪽에 붙인다.
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.top, 56)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(FM.C.appBG)
    }

    private func grid(_ role: Role, _ rows: [ComparisonRow]) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                // 선수 헤더
                HStack(spacing: 0) {
                    Text("기준 역할\n\(role.koreanName)")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                        .frame(width: 170, alignment: .leading)
                        .padding(.horizontal, 20).padding(.vertical, 20)
                    ForEach(Array(model.comparing.enumerated()), id: \.element.id) { i, p in
                        VStack(alignment: .leading, spacing: 6) {
                            RoundedRectangle(cornerRadius: FM.R.input)
                                .fill(i == 0 ? FM.C.accentSoft : FM.C.neutralTag)
                                .frame(width: 44, height: 44)
                                .overlay(Text(String(p.displayName.prefix(2)))
                                    .font(FM.F.mono(15, .semibold))
                                    .foregroundStyle(i == 0 ? FM.C.accent : FM.C.inkMuted))
                            Text(p.displayName)
                                .font(FM.F.sans(16, .semibold)).foregroundStyle(FM.C.ink)
                                .lineLimit(1)
                            Text(p.club ?? "무소속")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkFaint).lineLimit(1)
                            Button("빼기") { model.toggleCompare(p) }
                                .buttonStyle(.plain)
                                .font(FM.F.meta).foregroundStyle(FM.C.accent)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                    }
                }
                ForEach(rows) { r in
                    HStack(spacing: 0) {
                        Text(r.label)
                            .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                            .frame(width: 170, alignment: .leading)
                            .padding(.horizontal, 20).padding(.vertical, 13)
                            .frame(maxHeight: .infinity)
                            .background(FM.C.sunken)
                            .overlay(alignment: .trailing) {
                                Rectangle().fill(FM.C.dividerStrong).frame(width: 1)
                            }
                        ForEach(Array(r.values.enumerated()), id: \.offset) { i, v in
                            let best = r.bestIndex == i
                            HStack(spacing: 10) {
                                Bar(value: v.normalized, height: 6,
                                    fill: best ? FM.C.accent : FM.C.neutralBar)
                                Text(v.display)
                                    .font(FM.F.mono(13, best ? .semibold : .regular))
                                    .foregroundStyle(best ? FM.C.accent : FM.C.inkMuted)
                                    .frame(width: 52, alignment: .trailing).fixedSize()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 20).padding(.vertical, 13)
                        }
                    }
                    .overlay(alignment: .top) { Rectangle().fill(FM.C.divider).frame(height: 1) }
                }
            }
        }
    }
}
