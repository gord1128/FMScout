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
                            if model.isReadingFromGame {
                                ProgressView().controlSize(.small)
                                Text("게임에서 읽는 중…")
                                    .font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            }
                            Button("파일에서 읽기") { model.refresh() }
                                .buttonStyle(.plain)
                                .font(FM.F.sans(13)).foregroundStyle(FM.C.inkFaint)
                            FMButton(title: "게임에서 읽기") {
                                Task { await model.readFromGame() }
                            }
                            .disabled(model.isReadingFromGame)
                        }
                        Text(markdown: """
                        FMScout은 세이브 파일을 열지 않습니다. **게임에서 읽기**를 누르면 \
                        실행 중인 게임에 읽기를 요청하고(15초쯤 걸립니다), 결과를 인게임 \
                        날짜별로 보관합니다. 게임이 꺼져 있으면 마지막 스냅샷을 그대로 봅니다.
                        """)
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                        if let e = model.loadError {
                            Text(e).font(FM.F.caption).foregroundStyle(FM.C.danger)
                                .fixedSize(horizontal: false, vertical: true)
                        }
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
                            // 네 묶음이 28pt 간격으로 붙어 있어서 라벨-값보다 값-값이
                            // 가까워 보였다. ₩69억이 어느 라벨의 것인지 한 번 더 봐야 했다.
                            // 묶음 사이를 벌려 근접성을 바로 세운다.
                            HStack(alignment: .top, spacing: 0) {
                                figure("이적 예산", model.money(budget.transfer))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                figure("주급 예산", model.wage(budget.wage))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                // 적자를 중립 잉크로 적으면, 의미색을 갖춘 앱이 정작 가장
                                // 큰 경고를 아무 말 없이 지나간다. **색만으로 말하지 않게**
                                // 낱말을 함께 둔다.
                                figure("잔고", model.money(budget.balance),
                                       tone: budget.balance < 0 ? FM.C.danger : nil,
                                       note: budget.balance < 0 ? "적자" : nil)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                figure("선수 급여", model.wage(budget.playerWageBill))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text("""
                            게임은 표시 통화와 무관하게 모든 금액을 파운드로 저장하고, 위 숫자는 \
                            그 값을 환산한 것입니다. 환율은 세이브마다 다를 수 있어 화면 표시에만 \
                            쓰이고 판단에는 들어가지 않습니다. 선수 급여는 우리 선수들 몫만이라 \
                            주급 예산과 직접 빼면 스태프 급여만큼 어긋납니다.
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
                            SnapshotRow(model: model, ref: r)
                        }

                        if model.snapshots.isEmpty {
                            Text("스냅샷이 없습니다")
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

    static let readAt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private func figure(_ label: String, _ value: String,
                        tone: Color? = nil, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
            Text(value).font(FM.F.mono(17)).foregroundStyle(tone ?? FM.C.ink)
            if let note {
                Text(note).font(FM.F.sans(11, .semibold)).foregroundStyle(tone ?? FM.C.inkFaint)
            }
        }
    }
}

/// 스냅샷 목록의 한 줄.
///
/// **여덟 벌이 쌓이고 크기까지 보여 주면서 아무 조작도 없었다.** 행이 눌리지도 않아서
/// 늘 마지막 것만 열렸고, 한 벌을 덜어낼 방법도 없어 정리하려는 사람에게 남는 선택은
/// 「전부 지우기」뿐이었다.
struct SnapshotRow: View {
    let model: AppModel
    let ref: SnapshotStore.Ref
    @State private var hovering = false
    @Environment(\.confirm) private var confirm

    private var isOpen: Bool { ref.date == model.snapshot?.date }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(String(describing: ref.date))
                    .font(FM.F.mono(13)).foregroundStyle(FM.C.ink)
                if isOpen {
                    Text("보는 중")
                        .font(FM.F.sans(11, .semibold)).foregroundStyle(FM.C.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(FM.C.accentSoft, in: RoundedRectangle(cornerRadius: FM.R.pill))
                }
            }
            .frame(width: 150, alignment: .leading)
            // 설정창의 같은 표와 한 얼굴로 적는다. 시스템 서식은 "Aug 12, 2026 at 1:21 AM"
            // 이라, 같은 값이 두 화면에서 다르게 보였다.
            Text(SnapshotsView.readAt.string(from: ref.capturedAt))
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
            // 지우기는 손을 올렸을 때만. 줄마다 상시로 두면 표가 지우기 버튼 목록이 된다.
            Button("지우기") { ask() }
                .buttonStyle(.plain)
                .font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.danger)
                .opacity(hovering && !isOpen ? 1 : 0)
                .allowsHitTesting(hovering && !isOpen)
                .frame(width: 56, alignment: .trailing)
            Text("\(ref.byteCount / 1024 / 1024)MB")
                .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.vertical, 13)
        .background(isOpen ? FM.C.rowActive : (hovering ? FM.C.sunken : FM.C.surface))
        .contentShape(Rectangle())
        .onTapGesture { model.openSnapshot(ref) }
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.12), value: hovering)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(isOpen ? "" : "누르면 이 날짜로 엽니다")
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.divider).frame(height: 1) }
    }

    /// **되돌릴 수 없다** — 지나간 인게임 날짜는 다시 읽을 수 없다.
    private func ask() {
        let ref = self.ref, model = self.model
        confirm(FMConfirm(
            title: "\(String(describing: ref.date)) 스냅샷을 지울까요?",
            message: FMConfirm.message(
                "이 날짜는 다시 읽을 수 없습니다.",
                "변화 화면이 이 스냅샷을 기준으로 삼고 있었다면 기준도 함께 사라집니다."),
            verb: "지우기",
            destructive: true,
            accessibilityVerb: "이 스냅샷 지우기") { model.deleteSnapshot(ref) })
    }
}
