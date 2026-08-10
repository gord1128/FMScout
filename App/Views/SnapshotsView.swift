import SwiftUI
import FMScoutKit

/// 스냅샷 — 화면 7 "게임 연결"의 목록 부분.
struct SnapshotsView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FM.S.gap) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Circle().fill(model.connection == .live ? FM.C.accent : FM.C.neutralBar)
                                .frame(width: 8, height: 8)
                            Text(model.connection.koreanName)
                                .font(FM.F.cardTitle).foregroundStyle(FM.C.ink)
                            Spacer()
                            Button("다시 읽기") { model.refresh() }
                                .buttonStyle(.borderedProminent).tint(FM.C.accent)
                        }
                        Text("""
                        이 앱은 세이브 파일을 열지 않습니다. FMProbe가 실행 중인 게임에서 읽어 쓴 \
                        덤프를 가져와 인게임 날짜별로 보관합니다.
                        """)
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let budget = model.budget {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 6) {
                                UppercaseLabel(text: "구단 재정")
                                Spacer()
                                // 시스템 Picker는 이 카드 안에서 접히거나 아예 그려지지 않았다.
                                // 선택지가 셋뿐이라 앱이 이미 쓰는 칩으로 직접 놓는다.
                                ForEach(Currency.all, id: \.code) { c in
                                    Chip(text: "\(c.symbol) \(c.code)",
                                         selected: model.currencyCode == c.code) {
                                        model.currencyCode = c.code
                                    }
                                }
                            }
                            HStack(alignment: .top, spacing: 28) {
                                figure("이적 예산", model.money(budget.transfer))
                                figure("임금 예산", model.wage(budget.wage))
                                figure("잔고", model.money(budget.balance))
                                figure("선수 급여", model.wage(budget.playerWageBill))
                            }
                            Text("""
                            게임은 표시 통화와 무관하게 모든 금액을 파운드로 저장하고, 위 숫자는 \
                            그 값을 환산한 것입니다. 환율은 세이브마다 다를 수 있어 화면 표시에만 \
                            쓰이고 판단에는 들어가지 않습니다. 선수 급여는 우리 선수들 몫만이라 \
                            임금 예산과 직접 빼면 스태프 급여만큼 어긋납니다.
                            """)
                            .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Card(padding: 0) {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            UppercaseLabel(text: "인게임 날짜")
                                .frame(width: 150, alignment: .leading)
                            UppercaseLabel(text: "읽은 시각")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            UppercaseLabel(text: "크기").frame(width: 80, alignment: .trailing)
                        }
                        .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 6)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(FM.C.dividerStrong).frame(height: 1)
                        }
                        ForEach(model.snapshots.reversed(), id: \.url) { r in
                            HStack(spacing: 0) {
                                Text(String(describing: r.date))
                                    .font(FM.F.mono(13)).foregroundStyle(FM.C.ink)
                                    .frame(width: 150, alignment: .leading)
                                Text(r.capturedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(FM.F.sans(13)).foregroundStyle(FM.C.inkMuted)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(r.byteCount / 1024 / 1024)MB")
                                    .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                                    .frame(width: 80, alignment: .trailing)
                            }
                            .padding(.horizontal, 20).padding(.vertical, 13)
                            .background(r.url == model.snapshots.last?.url
                                        ? FM.C.rowActive : FM.C.surface)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(FM.C.divider).frame(height: 1)
                            }
                        }
                        if model.snapshots.isEmpty {
                            Text("보관된 스냅샷이 없습니다")
                                .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                        }
                    }
                }
            }
            .padding(.horizontal, FM.S.screenH).padding(.vertical, FM.S.screenV)
        }
        .background(FM.C.appBG)
    }

    private func figure(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            Text(value).font(FM.F.mono(17)).foregroundStyle(FM.C.ink)
        }
    }
}
