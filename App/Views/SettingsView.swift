import SwiftUI
import AppKit
import FMScoutKit

/// 2j — 설정. 메인 창이 아니라 **별도 윈도우**로 뜬다(⌘,).
///
/// 창 크롬은 시스템 것을 쓴다. 레퍼런스의 신호등은 이것이 별도 창이라는 표시일 뿐이라
/// 직접 그리지 않는다.
///
/// 사양의 다섯 탭 중 `표시`·`등록 규정`·`데이터`는 디자인도 없고 넣을 항목도 아직 없다.
/// 빈 탭은 고장으로 보이므로 사이드바에서 뺐다 — 항목이 생기면 그때 붙인다.
struct SettingsView: View {
    let model: AppModel
    let installer: ProbeInstaller
    @State private var tab: Tab = .connection

    enum Tab: String, CaseIterable, Identifiable {
        case connection = "게임 연결"
        case about = "정보"
        var id: String { rawValue }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().overlay(FM.C.border)
            ScrollView {
                Group {
                    switch tab {
                    case .connection: ConnectionSettings(model: model, installer: installer)
                    case .about: AboutSettings(model: model)
                    }
                }
                .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: 1080)
        // 설정 씬은 `idealHeight`가 아니라 `minHeight`로 창 높이를 잡는다. 720을 원하면
        // 여기 적어야 한다 — ideal만 주면 최소치로 열려서 본문이 늘 잘려 보인다.
        .frame(minHeight: 720, maxHeight: .infinity)
        // 설정창도 팝오버·시트와 같다. 바탕을 직접 칠하지 않으면 시스템 재질이 비쳐
        // 밝은 팔레트의 글자가 어두운 바탕에 얹힌다.
        .background(FM.C.surface)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Tab.allCases) { t in
                Button { tab = t } label: {
                    HStack(spacing: 10) {
                        Text(tab == t ? "●" : "○")
                            .font(FM.F.mono(12))
                            .foregroundStyle(tab == t ? FM.C.accent : FM.C.neutralBar)
                            .frame(width: 12)
                        Text(t.rawValue)
                            .font(FM.F.sans(14, tab == t ? .semibold : .regular))
                            .foregroundStyle(tab == t ? FM.C.accent : FM.C.ink2)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11).padding(.vertical, 9)
                    .background(tab == t ? FM.C.accentSoft : .clear,
                                in: RoundedRectangle(cornerRadius: FM.R.button))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == t ? [.isSelected] : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 14)
        .frame(width: 216)
        .background(FM.C.surface)
    }
}

// ── 게임 연결 ───────────────────────────────────────────────────────────────

private struct ConnectionSettings: View {
    let model: AppModel
    let installer: ProbeInstaller
    @State private var confirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 6) {
                Text("게임 연결").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text("FMScout은 세이브 파일을 열지 않고 실행 중인 게임의 메모리를 읽습니다.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
            }

            SettingsBlock {
                connectionHeader
                // 사양의 "게임이 저장될 때 자동으로 스냅샷"은 넣지 않았다. 그 값어치는
                // 버튼 한 번을 아끼는 것뿐인데, 그 대가로 플레이 중에 게임을 읽어 끊기게
                // 만든다. 읽는 시점은 보스가 정하는 편이 낫다.
                SettingsRow(
                    label: "게임 실행을 기다린다",
                    detail: """
                    FM26이 꺼져 있으면 대기하다가, 켜지면 연결 표시를 스스로 고칩니다. \
                    스냅샷은 뜨지 않습니다 — 게임이 막 떴을 때는 아직 세이브를 안 불렀을 때입니다.
                    """) {
                        FMToggle(isOn: Binding(get: { model.waitForGame },
                                               set: { model.waitForGame = $0 }))
                    }
                SettingsRow(
                    label: "통화",
                    detail: "구단 재정과 가이드 가치에 함께 적용됩니다. 표시만 바꾸며 원본 값은 그대로입니다.") {
                        FMSegment(options: Currency.all.map { ($0.code, $0.symbol) },
                                  selection: Binding(get: { model.currencyCode },
                                                     set: { model.currencyCode = $0 }))
                    }
                SettingsRow(
                    label: "셸",
                    detail: "1a 사이드바는 접었습니다. 셸은 1b 하나이고 전환 설정도 없습니다.") {
                        Text("1b · AI 우선 (고정)")
                            .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                    }
                // 끌 수 없는 설정을 숨기지 않는다. 목록에서 빼면 "설정에 없으니 어딘가
                // 켜는 데가 있겠지"가 된다 — 꺼져 있고 못 켠다는 사실 자체가 제품의 약속이다.
                SettingsRow(
                    label: "잠재 능력 표시",
                    detail: "이 앱은 어떤 화면에서도 잠재 능력을 보여주지 않습니다. 끌 수 없는 항목입니다.",
                    last: true) {
                        HStack(spacing: 10) {
                            Text("고정").font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                            FMToggle(isOn: .constant(false), locked: true)
                        }
                    }
            }

            probeKit
            snapshots
            footer
        }
    }

    /// FMProbe 설치. 앱이 짐을 들고 있지 않은 빌드에서는 이 절이 통째로 없다 —
    /// 누를 수 없는 버튼을 놓는 것보다 낫다.
    @ViewBuilder
    private var probeKit: some View {
        if installer.payload != nil {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text("FMProbe").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    Text("게임 안에서 도는 플러그인. 숫자를 읽어 오는 것은 이쪽입니다.")
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                SettingsBlock {
                    SettingsRow(label: statusLabel, detail: statusDetail) {
                        if installer.isWorking {
                            ProgressView().controlSize(.small)
                        } else if installer.game != nil {
                            GhostButton(title: installButtonTitle) {
                                Task { await installer.install() }
                            }
                        } else {
                            GhostButton(title: "게임 폴더 고르기") { pickGameFolder() }
                        }
                    }
                    if let game = installer.game {
                        SettingsRow(label: "게임 폴더", detail: game.path, detailIsPath: true) {
                            GhostButton(title: "바꾸기") { pickGameFolder() }
                        }
                    }
                    SettingsRow(
                        label: "FMProbe를 물려서 FM26 실행",
                        detail: """
                        Steam 실행 옵션을 건드리지 않고 설치된 스크립트를 직접 띄웁니다. \
                        설치 직후 첫 실행은 게임 코드를 훑느라 몇 분 걸립니다.
                        """,
                        last: true) {
                            GhostButton(title: "실행") { installer.launchGame() }
                                .disabled(!isInstalled)
                        }
                }
                if let step = installer.step {
                    Text(step).font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                }
                if let error = installer.error {
                    Text(error).font(FM.F.caption).foregroundStyle(FM.C.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var isInstalled: Bool {
        if case .installed = installer.status { return true }
        if case .outdated = installer.status { return true }
        return false
    }

    private var statusLabel: String {
        switch installer.status {
        case .gameNotFound: "게임을 찾지 못했습니다"
        case .notInstalled: "설치되지 않았습니다"
        case .installed(let v): "설치됨 · \(v)"
        case .outdated(let installed, _): "갱신할 것이 있습니다 · 지금 \(installed)"
        }
    }

    private var statusDetail: String {
        switch installer.status {
        case .gameNotFound:
            "Steam 라이브러리에서 Football Manager 26을 찾지 못했습니다. 폴더를 직접 골라 주세요."
        case .notInstalled:
            "BepInEx · .NET 런타임 · FMProbe를 게임 폴더에 넣습니다. 약 90MB. 다른 플러그인은 건드리지 않습니다."
        case .installed:
            "게임 폴더에 들어가 있습니다. FM26을 끄고 눌러야 다시 넣을 수 있습니다."
        case .outdated(_, let bundled):
            "앱이 들고 있는 것은 \(bundled)입니다. FM26을 끄고 갱신해 주세요."
        }
    }

    private var installButtonTitle: String {
        switch installer.status {
        case .installed: "다시 설치"
        case .outdated: "갱신"
        default: "설치"
        }
    }

    private func pickGameFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "선택"
        panel.message = "Football Manager 26 폴더를 골라 주세요 (fm.app이 들어 있는 폴더)"
        if panel.runModal() == .OK, let url = panel.url { installer.choose(url) }
    }

    private var connectionHeader: some View {
        let live = model.connection == .live
        return HStack(spacing: 14) {
            Circle().fill(live ? FM.C.accent : FM.C.inkGhost).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 2) {
                Text("Football Manager 26 · \(model.connection.koreanName)")
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                // 빌드 번호와 pid는 FMProbe만 안다. 모르는 것을 지어내는 대신 아는 것을 적는다.
                Text(subtitle).font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
            }
            Spacer(minLength: 12)
            if model.isReadingFromGame {
                ProgressView().controlSize(.small)
            }
            GhostButton(title: live ? "지금 스냅샷" : "연결 시도") {
                // 창을 닫아도 계속 돈다 — 모델이 들고 있는 일이라 이 화면에 매이지 않는다.
                Task { await model.readFromGame() }
            }
            .disabled(model.isReadingFromGame)
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(live ? FM.C.tint : FM.C.sunken)
        .overlay(alignment: .bottom) { Rectangle().fill(FM.C.borderSoft).frame(height: 1) }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let club = model.snapshot?.me.club { parts.append(club) }
        if let date = model.snapshot?.date { parts.append(String(describing: date)) }
        if case .offline(let lastRead) = model.connection, let lastRead {
            parts.append("마지막 읽기 " + Self.readAt.string(from: lastRead))
        }
        return parts.isEmpty ? "아직 읽어 온 것이 없습니다" : parts.joined(separator: " · ")
    }

    private var snapshots: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("스냅샷").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
            SettingsBlock {
                // 사양의 `선수 수`·`보관(고정/자동)` 열은 없다. 선수 수는 스냅샷을 통째로
                // 열어야 나오는 값이고(14만 명), 고정/자동 보관은 이 앱에 개념 자체가 없다.
                // 칸을 비우는 대신 칸을 없앤다.
                HStack(spacing: 0) {
                    Text("시점").frame(maxWidth: .infinity, alignment: .leading)
                    Text("읽은 시각").frame(width: 170, alignment: .leading)
                    Text("크기").frame(width: 92, alignment: .trailing)
                }
                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(FM.C.sunken)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(FM.C.dividerStrong).frame(height: 1)
                }

                ForEach(model.snapshots.reversed(), id: \.url) { ref in
                    let current = ref.url == model.snapshots.last?.url
                    HStack(spacing: 0) {
                        HStack(spacing: 10) {
                            Circle().fill(current ? FM.C.accent : FM.C.neutralBar)
                                .frame(width: 6, height: 6)
                            Text(String(describing: ref.date)).font(FM.F.mono(13))
                                .foregroundStyle(FM.C.ink)
                            if current {
                                Text("지금").font(FM.F.meta).foregroundStyle(FM.C.inkFaint)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // 인게임 날짜와 같은 모양으로 적는다. 시스템 서식은 "Aug 10, 2026
                        // at 8:35 PM"이라 열 안에서 두 줄로 접혔다.
                        Text(Self.readAt.string(from: ref.capturedAt))
                            .font(FM.F.mono(13)).foregroundStyle(FM.C.inkMuted)
                            .frame(width: 170, alignment: .leading)
                        Text(size(ref.byteCount)).font(FM.F.mono(13))
                            .foregroundStyle(FM.C.inkMuted)
                            .frame(width: 92, alignment: .trailing)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(current ? FM.C.rowActive : FM.C.surface)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(FM.C.divider).frame(height: 1)
                    }
                }
                if model.snapshots.isEmpty {
                    Text("보관된 스냅샷이 없습니다")
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).padding(.vertical, 18)
                }

                HStack(spacing: 10) {
                    // 사양의 "보관 개수를 넘기면 오래된 것부터 지웁니다"는 이 앱에 없는
                    // 규칙이다. 지금 사실인 것만 적는다.
                    Text(model.snapshots.isEmpty
                         ? "읽어 올 때마다 인게임 날짜별로 한 벌씩 쌓입니다. 스스로 지우지는 않습니다."
                         : "\(model.snapshots.count)벌 · \(size(model.snapshotByteCount)) · 스스로 지우지는 않습니다.")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                    Spacer(minLength: 12)
                    // 파괴적 동작은 텍스트로만. 빨간 채움 버튼을 쓰지 않는다.
                    Button("전체 삭제") { confirmingDelete = true }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium))
                        .foregroundStyle(FM.C.danger)
                        .disabled(model.snapshots.isEmpty)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(FM.C.sunken)
            }
        }
        .confirmationDialog("보관된 스냅샷을 전부 지울까요?",
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("전부 삭제", role: .destructive) { model.deleteAllSnapshots() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("""
            \(model.snapshots.count)벌을 모두 지웁니다. 되돌릴 수 없고, 지나간 인게임 날짜는 \
            다시 읽을 수 없습니다 — 변화 화면의 비교 기준도 함께 사라집니다.
            """)
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("FMScout \(appVersion)").font(FM.F.caption).foregroundStyle(FM.C.ink)
                // 카피가 아니라 제품 약속의 재확인이다. 지우지 말 것.
                Text("잠재 능력은 어떤 화면에서도 표시하지 않습니다.")
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
            }
            Spacer(minLength: 12)
        }
        .padding(.top, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(FM.C.dividerStrong).frame(height: 1) }
    }

    private static let readAt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private func size(_ bytes: Int) -> String {
        let mb = Double(bytes) / 1024 / 1024
        return mb >= 10 ? "\(Int(mb.rounded()))MB" : String(format: "%.1fMB", mb)
    }
}

// ── 정보 ────────────────────────────────────────────────────────────────────

private struct AboutSettings: View {
    let model: AppModel
    @State private var showingLicense = false
    @State private var showingThirdParty = false

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 6) {
                Text("정보").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text("FMScout \(appVersion)")
                    .font(FM.F.mono(13)).foregroundStyle(FM.C.inkFaint)
            }

            section("약속") {
                entry("잠재 능력도 현재 능력도 원값을 보이지 않습니다.",
                      "이 앱이 메모리를 읽는 어려운 길을 택한 이유입니다. 화면에 나오는 것은 역할 적합도뿐입니다.")
                entry("없는 숫자를 지어내지 않습니다.",
                      "값을 모르는 것과 값이 작은 것은 다릅니다. 모르면 칸을 비우는 대신 칸을 없앱니다.")
                entry("순위를 섞지 않습니다.",
                      "덮는 자리 전부에서 얻는 개선 폭의 합 하나로 셉니다. 나이·예산·성장은 사실로 표시하고 순위에는 넣지 않습니다.",
                      last: true)
            }

            // 글꼴 셋은 이 앱이 **번들에 담아 배포한다**. OFL 1.1은 저작권 표시와 라이선스
            // 전문을 함께 배포할 것을 요구하므로, 화면에 적는 것으로 끝내지 않고
            // `Resources/Licenses/OFL-1.1.txt`를 번들에 넣고 여기서 그 전문을 연다.
            section("글꼴", note: "세 벌 모두 SIL Open Font License 1.1") {
                entry("Pretendard Variable 1.309", "Copyright © 2023 Kil Hyung-jin",
                      link: "https://github.com/orioncactus/pretendard")
                entry("JetBrains Mono 2.211", "Copyright 2020 The JetBrains Mono Project Authors",
                      link: "https://github.com/JetBrains/JetBrainsMono")
                entry("Archivo 2.001 (SemiBold)", "Copyright 2020 The Archivo Project Authors",
                      link: "https://github.com/Omnibus-Type/Archivo")
                HStack {
                    Button("SIL Open Font License 1.1 전문 보기") { showingLicense = true }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FM.C.sunken)
            }

            // 이 앱이 **게임 폴더에 넣어 주는** 남의 소프트웨어. 담아서 배포하는 이상
            // 저작권 표시와 라이선스 전문을 함께 내는 것이 의무다.
            section("함께 설치하는 것", note: "FMProbe 설치를 누르면 게임 폴더에 들어갑니다") {
                entry("BepInEx 6.0.0-be.755 · UnityDoorstop", "LGPL-2.1 · 고치지 않은 배포본 그대로입니다.",
                      link: "https://github.com/BepInEx/BepInEx")
                entry("Harmony · Cpp2IL · AsmResolver · AssetRipper.CIL/.Primitives · Disarm",
                      "MIT · BepInEx 배포본 안에 함께 들어 있습니다.")
                entry("Dobby", "Apache-2.0", link: "https://github.com/jmpews/Dobby")
                entry(".NET 런타임 (arm64)", "MIT", link: "https://github.com/dotnet/runtime")
                entry("run_bepinex_arm64.sh",
                      """
                      BepInEx의 실행 스크립트를 arm64 네이티브로 고친 것입니다. \
                      고친 내용은 파일 맨 위 주석에 있고, 셸 스크립트라 배포본이 곧 소스입니다.
                      """)
                HStack {
                    Button("이 소프트웨어들의 라이선스 전문 보기") { showingThirdParty = true }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FM.C.sunken)
            }

            // 담지는 않지만 딛고 선 것들. 남의 것을 딛은 자리는 적어 두는 편이 맞다.
            section("출처") {
                entry("JelmerBouma1985/fm-ai-assistent",
                      "구단 재정 오프셋이 이 저장소의 공개 기록에서 나왔습니다. 오프셋은 사실이지 코드가 아니라 옮겨 온 코드는 없습니다.",
                      link: "https://github.com/JelmerBouma1985/fm-ai-assistent")
                entry("FMSuperScout",
                      "선수와 스태프를 vtable로 가르는 방법을 참고했습니다.")
                entry("Google Gemini API",
                      """
                      AI 리포트와 질문에만 씁니다. 키를 넣었을 때만 동작하며, \
                      그때는 질문과 재료가 구글 서버로 나갑니다. 나머지 화면은 전부 이 기계 안에서 셉니다.
                      """,
                      last: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("보관 위치").font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.ink)
                Text(SnapshotStore.defaultDirectory.path)
                    .font(FM.F.mono(12)).foregroundStyle(FM.C.inkMuted)
                    .textSelection(.enabled)
            }
        }
        .sheet(isPresented: $showingLicense) {
            LicenseSheet(title: "SIL Open Font License 1.1",
                         resource: "OFL-1.1", isPresented: $showingLicense)
        }
        .sheet(isPresented: $showingThirdParty) {
            LicenseSheet(title: "함께 설치하는 소프트웨어의 라이선스",
                         resource: "THIRD-PARTY", isPresented: $showingThirdParty)
        }
    }

    private func section<Content: View>(_ title: String, note: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title).font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                if let note {
                    Text(note).font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
            }
            SettingsBlock(content: content)
        }
    }

    private func entry(_ title: String, _ body: String,
                       link: String? = nil, last: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(FM.F.body).foregroundStyle(FM.C.ink)
            Text(body).font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                .fixedSize(horizontal: false, vertical: true)
            if let link, let url = URL(string: link) {
                Link(link, destination: url)
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.accent)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FM.C.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(last ? .clear : FM.C.divider).frame(height: 1)
        }
    }
}

/// 번들에 넣어 둔 OFL 전문. 화면에 요약만 적고 전문을 빼면 라이선스가 요구하는 것을
/// 지키지 못한다 — 파일은 번들에 있고, 이 시트는 그 파일을 그대로 읽는다.
private struct LicenseSheet: View {
    let title: String
    let resource: String
    @Binding var isPresented: Bool

    private var text: String {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
              let body = try? String(contentsOf: url, encoding: .utf8) else {
            return "번들에서 \(resource).txt를 찾지 못했습니다."
        }
        return body
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(FM.F.sans(14, .semibold)).foregroundStyle(FM.C.ink)
                Spacer()
                Button("닫기") { isPresented = false }
                    .buttonStyle(.plain)
                    .font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.accent)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(FM.C.surface)
            Divider().overlay(FM.C.border)
            ScrollView {
                Text(text)
                    .font(FM.F.mono(11)).foregroundStyle(FM.C.ink2)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
            }
            .background(FM.C.sunken)
        }
        .frame(width: 720, height: 620)
        .background(FM.C.surface)
    }
}

private var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
}

// ── 조각 ────────────────────────────────────────────────────────────────────

/// 설정 행들을 담는 테두리 블록. 행이 스스로 아래 선을 그린다.
private struct SettingsBlock<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: FM.R.card))
            .overlay(RoundedRectangle(cornerRadius: FM.R.card)
                .stroke(FM.C.borderSoft, lineWidth: 1))
    }
}

private struct SettingsRow<Control: View>: View {
    let label: String
    let detail: String
    /// 경로처럼 글자 하나하나가 뜻을 갖는 값. 이 디자인에서 그런 것은 모노로 적는다.
    var detailIsPath = false
    var last = false
    @ViewBuilder var control: Control

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(FM.F.body).foregroundStyle(FM.C.ink)
                Text(detail)
                    .font(detailIsPath ? FM.F.mono(11) : FM.F.meta)
                    .foregroundStyle(FM.C.inkGhost)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FM.C.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(last ? .clear : FM.C.divider).frame(height: 1)
        }
    }
}

/// 설정창의 유일한 버튼 모양 — 흰 바탕에 초록 테두리.
struct GhostButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FM.F.sans(13, .semibold))
                .foregroundStyle(FM.C.accent)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(FM.C.surface, in: RoundedRectangle(cornerRadius: FM.R.button))
                .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                    .stroke(FM.C.accentBorder, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 38×22 토글. 시스템 `Toggle`은 이 팔레트를 따르지 않아 직접 그린다.
///
/// 잠길 때 `disabled`를 걸지 않는다 — 걸면 스크린리더가 통째로 건너뛰어서, 끌 수 없다는
/// 사실 자체를 읽을 수 없게 된다. 포커스는 받되 눌러도 바뀌지 않는다.
struct FMToggle: View {
    @Binding var isOn: Bool
    var locked = false

    var body: some View {
        Button { if !locked { isOn.toggle() } } label: {
            Capsule()
                .fill(locked ? FM.C.dividerStrong : (isOn ? FM.C.accent : FM.C.switchOff))
                .frame(width: 38, height: 22)
                .overlay(alignment: isOn && !locked ? .trailing : .leading) {
                    Circle().fill(.white).frame(width: 18, height: 18).padding(2)
                }
                .overlay(Capsule().stroke(locked ? FM.C.border : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "켜짐" : "꺼짐")
        .accessibilityHint(locked ? "끌 수 없는 항목입니다" : "")
    }
}

/// 세그먼트. `Picker`는 이 앱에서 아무것도 그리지 않는다.
struct FMSegment: View {
    /// (값, 보이는 글자)
    let options: [(String, String)]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, label in
                Button { selection = value } label: {
                    Text(label)
                        .font(FM.F.sans(12, selection == value ? .semibold : .regular))
                        .foregroundStyle(selection == value ? .white : FM.C.inkFaint)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(selection == value ? FM.C.accent : FM.C.surface)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == value ? [.isSelected] : [])
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: FM.R.button))
        .overlay(RoundedRectangle(cornerRadius: FM.R.button).stroke(FM.C.border, lineWidth: 1))
    }
}
