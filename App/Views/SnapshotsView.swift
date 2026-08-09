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
}
