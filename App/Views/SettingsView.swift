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
        case advisor = "AI"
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
                    case .advisor: AdvisorSettings(model: model)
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
        // 별도 창이므로 확인창 자리도 따로 둔다 — 메인 창의 것은 여기를 덮지 못한다.
        .fmFloatingHost()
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
    @Environment(\.confirm) private var confirm
    @State private var confirmingUninstall = false

    /// 걷어내면 무엇이 되는가. **두 갈래를 구분해 말한다** — 있던 것을 도로 놓는 것과
    /// 통째로 지우는 것은 사용자에게 완전히 다른 일이다.
    private var restoresSomething: Bool {
        guard let game = installer.game,
              let held = installer.files.readBackup() else { return false }
        return held.game == game.path && !held.entries.isEmpty
    }

    private var uninstallDetail: String {
        restoresSomething
            ? "우리가 넣은 것을 빼고, 설치 전에 있던 BepInEx를 도로 놓음."
            : "BepInEx와 .NET 런타임까지 뺌 — 설치 전에 없던 것들임. 남의 플러그인은 그대로 둠."
    }

    private var uninstallWarning: Text {
        restoresSomething
            ? FMConfirm.message("설치 전에 있던 BepInEx를 도로 놓음. 세이브는 건드리지 않음.")
            : FMConfirm.message("BepInEx와 .NET 런타임까지 빠짐. 세이브는 건드리지 않음.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 6) {
                Text("게임 연결").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text("세이브 파일을 열지 않고 실행 중인 게임의 메모리를 읽음.")
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
            }

            SettingsBlock {
                connectionHeader
                // 예전에는 자동 스냅샷을 일부러 안 넣었다 — "플레이 중에 게임을 읽어
                // 끊기게 만든다"는 이유였고, 그건 지금도 옳다. 그래서 되살릴 때 그 반대
                // 이유를 없애는 쪽으로 만들었다: **이 창이 앞에 있을 때만 뜬다.** 사용자가
                // FM 을 보고 있는 동안에는 아무 일도 하지 않는다.
                SettingsRow(
                    label: "날짜가 바뀌면 다시 읽기",
                    detail: """
                    인게임 날짜가 넘어가면 스스로 다시 읽음 — 버튼을 누를 일이 없어짐. \
                    이 창을 보고 있을 때만 떠서 경기 중에 끼어들지 않음. \
                    경기 중에는 어차피 바뀌는 값이 없음 — 선수 기록은 경기가 끝나야 갱신됨.
                    """) {
                        FMToggle(isOn: Binding(get: { model.autoRefresh },
                                               set: { model.autoRefresh = $0 }))
                    }
                SettingsRow(
                    label: "자동 연결",
                    detail: """
                    FM26이 꺼져 있으면 대기하다가 켜지면 연결 표시를 스스로 고침. \
                    스냅샷은 안 뜸 — 게임이 막 떴을 때는 아직 세이브를 안 불렀을 때.
                    """) {
                        FMToggle(isOn: Binding(get: { model.waitForGame },
                                               set: { model.waitForGame = $0 }))
                    }
                SettingsRow(
                    label: "그래픽 폴더",
                    detail: model.graphicsFolder,
                    detailIsPath: true) {
                        GhostButton(title: "바꾸기") { pickGraphicsFolder() }
                    }
                SettingsRow(
                    label: "통화",
                    detail: "구단 재정과 선수 이적 가치에 함께 적용. 표시만 바뀌고 원래 값은 그대로.") {
                        FMSegment(options: Currency.all.map { ($0.code, $0.symbol) },
                                  selection: Binding(get: { model.currencyCode },
                                                     set: { model.currencyCode = $0 }))
                    }
                // 사양(2j)은 `셸 · 1b (고정)` 행도 남기라고 하지만 뺐다. 아래 잠재 능력과
                // 성격이 다르다 — 저쪽은 **앞으로도 안 보여준다는 약속**이라 못 켠다는 사실
                // 자체가 내용이지만, 셸은 폐기된 설계(1a)의 잔재라 핸드오프를 읽은 사람만
                // 찾는다. 아무도 찾지 않는 것을 설명하려고 한 줄을 쓰지 않는다.
                //
                // 끌 수 없는 설정을 숨기지 않는다. 목록에서 빼면 "설정에 없으니 어딘가
                // 켜는 데가 있겠지"가 된다 — 꺼져 있고 못 켠다는 사실 자체가 제품의 약속이다.
                SettingsRow(
                    label: "화면",
                    detail: """
                    기본은 시스템 설정을 따름.
                    """) {
                        FMSegment(options: Appearance.allCases.map { ($0.rawValue, $0.koreanName) },
                                  selection: Binding(get: { model.appearance.rawValue },
                                                     set: { model.appearance = Appearance(rawValue: $0) ?? .system }))
                    }
                SettingsRow(
                    label: "잠재 능력 표시",
                    detail: "어떤 화면에서도 잠재 능력을 표시하지 않음. 끌 수 없는 항목.",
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
                    Text("게임 안에서 도는 플러그인. 숫자를 읽어 오는 쪽.")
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
                        label: "FMProbe로 게임 실행",
                        detail: """
                        Steam 실행 옵션을 건드리지 않고 설치된 스크립트를 직접 띄움. \
                        설치 직후 첫 실행은 게임 코드를 훑느라 몇 분 걸림.
                        """) {
                            GhostButton(title: "실행") { installer.launchGame() }
                                .disabled(!isInstalled)
                        }
                    SettingsRow(
                        label: "게임 폴더에서 걷어내기",
                        detail: uninstallDetail,
                        last: true) {
                            GhostButton(title: "걷어내기") { confirmingUninstall = true }
                                .disabled(!installer.canUninstall || installer.isWorking)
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
            .onChange(of: confirmingUninstall) {
                guard confirmingUninstall else { return }
                confirmingUninstall = false
                confirm(FMConfirm(
                    title: "FMProbe를 게임 폴더에서 걷어낼까요?",
                    message: uninstallWarning,
                    verb: "걷어내기",
                    accessibilityVerb: "FMProbe 걷어내기") {
                        Task { await installer.uninstall() }
                    })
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
        case .gameNotFound: "게임 못 찾음"
        case .notInstalled: "설치 안 됨"
        case .installed(let v): "설치됨 · v\(v)\(loadedSuffix)"
        case .outdated(let installed, let bundled): "새 버전 있음 · 지금 v\(installed) → v\(bundled)"
        }
    }

    /// 게임에 물린 플러그인. 디스크 상태와 다를 수 있어서 따로 적는다 —
    /// 새로 깔아도 게임을 다시 켜기 전까지는 옛 것이 돈다.
    private var loadedSuffix: String {
        guard let l = installer.loadedPlugin else { return "" }
        // **같으면 적지 않는다.** 알아야 할 때는 다를 때다 — 새로 깔아도 게임을 다시 켜기
        // 전까지는 옛 플러그인이 돌고, 그 차이가 사람을 헷갈리게 한다.
        if case .installed(let v) = installer.status, v == l.version { return "" }
        return " · 게임에 물린 것은 v\(l.version)"
    }

    private var statusDetail: String {
        switch installer.status {
        case .gameNotFound:
            "Steam 라이브러리에서 Football Manager 26을 찾지 못함. 폴더를 직접 고르기."
        case .notInstalled:
            "BepInEx · .NET 런타임 · FMProbe를 게임 폴더에 넣음. 약 90MB. 다른 플러그인은 안 건드림."
        case .installed:
            "게임 폴더에 들어가 있음. FM26을 꺼야 다시 넣을 수 있음."
        case .outdated(_, let bundled):
            "앱이 들고 있는 것은 \(bundled). FM26 끄고 갱신하기."
        }
    }

    private var installButtonTitle: String {
        switch installer.status {
        case .installed: "다시 설치"
        case .outdated: "갱신"
        default: "설치"
        }
    }

    /// 얼굴 팩이 든 폴더. 기본값은 FM 이 만드는 자리지만, 팩이 크다 보니 외장 디스크에
    /// 두는 사람이 많다 — 이 기계의 팩도 46GB 라 외장에 있다.
    private func pickGraphicsFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "고르기"
        panel.message = "FM 그래픽 폴더 고르기 (faces·logos가 들어 있는 폴더)"
        if panel.runModal() == .OK, let url = panel.url { model.graphicsFolder = url.path }
    }

    private func pickGameFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "고르기"
        panel.message = "Football Manager 26 폴더 고르기 (fm.app이 들어 있는 폴더)"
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
            GhostButton(title: live ? "게임에서 읽기" : "연결 시도") {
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
        return parts.isEmpty ? "아직 읽어 온 데이터 없음" : parts.joined(separator: " · ")
    }

    private var snapshots: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("스냅샷").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
            SettingsBlock {
                // 사양의 `선수 수`·`보관(고정/자동)` 열은 없다. 선수 수는 스냅샷을 통째로
                // 열어야 나오는 값이고(14만 명), 고정/자동 보관은 이 앱에 개념 자체가 없다.
                // 칸을 비우는 대신 칸을 없앤다.
                HStack(spacing: 0) {
                    Text("인게임 날짜").frame(maxWidth: .infinity, alignment: .leading)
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
                    Text("스냅샷 없음")
                        .font(FM.F.body).foregroundStyle(FM.C.inkFaint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).padding(.vertical, 18)
                }

                HStack(spacing: 10) {
                    // 사양의 "보관 개수를 넘기면 오래된 것부터 지웁니다"는 이 앱에 없는
                    // 규칙이다. 지금 사실인 것만 적는다.
                    Text(model.snapshots.isEmpty
                         ? "읽어 올 때마다 인게임 날짜별로 한 벌씩 쌓임. 스스로 지우지 않음."
                         : "\(model.snapshots.count)벌 · \(size(model.snapshotByteCount)) · 스스로 지우지 않음.")
                        .font(FM.F.caption).foregroundStyle(FM.C.inkMuted)
                    Spacer(minLength: 12)
                    // 파괴적 동작은 텍스트로만. 빨간 채움 버튼을 쓰지 않는다.
                    Button("전부 지우기") { confirmingDelete = true }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium))
                        .foregroundStyle(FM.C.danger)
                        .disabled(model.snapshots.isEmpty)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(FM.C.sunken)
            }
        }
        .onChange(of: confirmingDelete) {
            guard confirmingDelete else { return }
            confirmingDelete = false
            confirm(FMConfirm(
                title: "스냅샷을 전부 지울까요?",
                message: FMConfirm.message(
                    "\(model.snapshots.count)벌을 모두 지움.",
                    "지나간 인게임 날짜라 다시 못 읽음. 변화 화면의 비교 기준도 사라짐."),
                verb: "지우기",
                accessibilityVerb: "스냅샷 전부 지우기",
                action: { model.deleteAllSnapshots() }))
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("FMScout \(appVersion)").font(FM.F.caption).foregroundStyle(FM.C.ink)
                // 카피가 아니라 제품 약속의 재확인이다. 지우지 말 것.
                Text("잠재 능력은 어떤 화면에서도 표시하지 않음.")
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

// ── AI ──────────────────────────────────────────────────────────────────────

/// AI 제공자를 고르고 그 API 키를 넣는 곳.
///
/// 이 탭이 생기기 전에는 `~/.config/fmscout/gemini.key`를 손으로 만들어야 했다. 그건
/// 만든 사람만 아는 방법이고, 설정에 없으면 **기능이 없는 것과 구분되지 않는다.**
///
/// 넣고 나서 되는지 안 되는지는 리포트를 뽑아 봐야 알았다. 그래서 저장과 확인을 한
/// 버튼에 묶었다 — 다만 확인은 제공자에게 요청을 한 번 보내는 일이므로 버튼에 그렇게 적는다.
///
/// 키는 제공자마다 따로 저장된다(`APIKey`). 이 화면이 보여 주는 키는 **고른 제공자의 것**이고,
/// 제공자를 바꿔도 다른 쪽 키는 그대로 남는다.
private struct AdvisorSettings: View {
    let model: AppModel

    @State private var draft = ""
    @State private var stored = AIProvider.selected().key.stored()
    @State private var editing = false
    @State private var checking = false
    @State private var result: CheckResult?
    @State private var confirmingRemove = false
    @Environment(\.confirm) private var confirm
    @FocusState private var fieldFocused: Bool

    /// `Swift.Result`를 가리지 않게 이름을 따로 둔다.
    private enum CheckResult: Equatable {
        case ok
        case quota
        case failed(String)
    }

    private var provider: AIProvider { model.provider }
    private var key: APIKey { provider.key }

    /// 환경변수는 앱이 고칠 수 없다. 잡혀 있으면 **파일에 무엇을 넣든 그쪽이 이긴다** —
    /// 저장은 받되 지금 쓰이는 것이 이 화면의 값이 아니라는 사실을 숨기지 않는다.
    private var environmentKey: String? {
        if case (let found, .environment)? = key.current() { return found }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AI").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text("""
                AI 리포트와 헤더의 질문창만 \(provider.displayName) API를 씀. \
                적합도·성장·재정을 비롯한 나머지 화면은 전부 이 기계 안에서 셈.
                """)
                    .font(FM.F.caption).foregroundStyle(FM.C.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("제공자").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                SettingsBlock {
                    SettingsRow(
                        label: "모델을 부를 곳",
                        detail: "키는 제공자마다 따로 저장됨. 바꿔도 다른 쪽 키는 지워지지 않음.",
                        last: true) {
                            Picker("", selection: Binding(get: { provider }, set: choose)) {
                                ForEach(AIProvider.allCases) { Text($0.displayName).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                            .disabled(checking)
                        }
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text("API 키").font(FM.F.sans(15, .semibold)).foregroundStyle(FM.C.ink)
                    Text(statusNote).font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                SettingsBlock {
                    keyRow
                    if let environmentKey { environmentRow(environmentKey) }
                    SettingsRow(
                        label: "키 파일 위치",
                        detail: key.fileURL.path,
                        detailIsPath: true) {
                            Text("본인만 읽음 · 0600")
                                .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                        }
                    SettingsRow(
                        label: "키 발급",
                        detail: provider.issueNote,
                        last: true) {
                            Link(destination: provider.keyConsoleURL) {
                                Text(provider.keyConsoleURL.host() ?? provider.keyConsoleURL.absoluteString)
                                    .font(FM.F.sans(13, .semibold))
                                    .foregroundStyle(FM.C.accent)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(FM.C.surface,
                                                in: RoundedRectangle(cornerRadius: FM.R.button))
                                    .overlay(RoundedRectangle(cornerRadius: FM.R.button)
                                        .stroke(FM.C.accentBorder, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                }
                if let result { resultLine(result) }
            }

            // 키를 넣는 화면에서 무엇이 밖으로 나가는지 적는다. 정보 탭에도 있지만,
            // 사람이 그 사실을 알아야 할 때는 켜기 전이지 다 쓰고 난 뒤가 아니다.
            VStack(alignment: .leading, spacing: 6) {
                Text("무엇이 나가는가").font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.ink)
                Text("""
                질문 문장과 답하는 데 쓰이는 스쿼드 요약(선수 이름·나이·적합도·계약·가치)이 \
                \(provider.company) 서버로 나감. 잠재 능력은 안 나감 — 요약을 만드는 단계에서 아예 \
                담기지 않음. 키를 넣지 않으면 이 요청 자체가 없음.\(provider.retentionNote)
                """)
                    .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: confirmingRemove) {
            guard confirmingRemove else { return }
            confirmingRemove = false
            confirm(FMConfirm(
                title: "저장된 키를 지울까요?",
                message: FMConfirm.message(
                    "AI 리포트와 질문창이 꺼짐.",
                    "나머지 화면은 그대로 동작함. 키는 다시 넣을 수 있음."),
                verb: "지우기",
                accessibilityVerb: "저장된 키 지우기",
                action: remove))
        }
    }

    private var statusNote: String {
        if environmentKey != nil { return "환경변수가 잡혀 있음" }
        return stored == nil ? "아직 없음 — AI 리포트와 질문창이 꺼져 있음" : "저장되어 있음"
    }

    @ViewBuilder
    private var keyRow: some View {
        if let stored, !editing {
            SettingsRow(label: "저장된 키",
                        detail: APIKey.redacted(stored),
                        detailIsPath: true) {
                HStack(spacing: 10) {
                    if checking {
                        ProgressView().controlSize(.small)
                    } else {
                        GhostButton(title: "확인") { check() }
                    }
                    GhostButton(title: "바꾸기") {
                        draft = ""
                        result = nil
                        editing = true
                        fieldFocused = true
                    }
                    Button("지우기") { confirmingRemove = true }
                        .buttonStyle(.plain)
                        .font(FM.F.sans(13, .medium))
                        .foregroundStyle(FM.C.danger)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                // 안내를 입력칸 **위**에 둔다. macOS는 `SecureField`의 커서 아래에 보안
                // 입력 표시(파란 배지)를 칸 밖으로 띄우는데, 밑에 글을 두면 그게 글자를 덮는다.
                VStack(alignment: .leading, spacing: 3) {
                    Text(stored == nil ? "키 붙여넣기" : "새 키 붙여넣기")
                        .font(FM.F.body).foregroundStyle(FM.C.ink)
                    Text(provider.checkNote)
                        .font(FM.F.meta).foregroundStyle(FM.C.inkGhost)
                }
                HStack(spacing: 10) {
                    // `SecureField`다. 붙여넣은 뒤에도 화면에 남아 있으면 창을 띄운 채
                    // 자리를 비우거나 화면을 찍는 순간 그대로 나간다.
                    //
                    // 자리 표시는 형식을 흉내 내지 않는다. 구글이 내주는 키는 `AIza`로
                    // 시작하는 것도 `AQ.`로 시작하는 것도 있어서, 한쪽만 적어 두면 다른
                    // 쪽을 받은 사람이 자기 키가 잘못된 줄 안다. 제공자가 둘이 된 지금은 더 그렇다.
                    SecureField("여기에 붙여넣기", text: $draft)
                        .textFieldStyle(.plain)
                        .font(FM.F.mono(13))
                        .foregroundStyle(FM.C.ink)
                        .focused($fieldFocused)
                        .onSubmit(save)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(FM.C.neutralTag,
                                    in: RoundedRectangle(cornerRadius: FM.R.input))
                        .overlay(RoundedRectangle(cornerRadius: FM.R.input)
                            .stroke(FM.C.border, lineWidth: 1))
                    if checking {
                        ProgressView().controlSize(.small)
                    } else {
                        GhostButton(title: "저장하고 확인") { save() }
                            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    if stored != nil {
                        Button("취소") { editing = false; draft = "" }
                            .buttonStyle(.plain)
                            .font(FM.F.sans(13, .medium))
                            .foregroundStyle(FM.C.inkFaint)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FM.C.surface)
            .overlay(alignment: .bottom) {
                Rectangle().fill(FM.C.divider).frame(height: 1)
            }
        }
    }

    private func environmentRow(_ found: String) -> some View {
        SettingsRow(
            label: "환경변수가 이 키를 가림",
            detail: """
            \(key.environmentVariable)에 \(APIKey.redacted(found))이(가) 잡혀 있어 \
            앱은 그쪽을 씀. 저장된 파일을 쓰려면 환경변수를 지우고 앱 다시 켜기.
            """) {
                Text("우선")
                    .font(FM.F.sans(12, .semibold)).foregroundStyle(FM.C.warn)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(FM.C.warnBG, in: RoundedRectangle(cornerRadius: FM.R.pill))
            }
    }

    private func resultLine(_ result: CheckResult) -> some View {
        let line: (text: String, color: Color) = switch result {
        case .ok:
            ("키가 동작함. AI 리포트와 질문창이 켜짐.", FM.C.accent)
        case .quota:
            ("\(provider.quotaNote) 키는 그대로 저장해 둠.",
             FM.C.warn)
        case .failed(let message):
            (message, FM.C.danger)
        }
        return Text(line.text)
            .font(FM.F.caption).foregroundStyle(line.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    // ── 동작 ────────────────────────────────────────────────────────────────

    private func save() {
        let entered = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entered.isEmpty else { return }
        do {
            try key.save(entered)
        } catch {
            result = .failed("저장하지 못함: \(error.localizedDescription)")
            return
        }
        draft = ""
        editing = false
        stored = key.stored()
        model.refreshAdvisorKey()
        check()
    }

    /// 제공자를 바꾼다. 보이는 키도 그쪽 것으로 바뀐다 — 넣던 것은 버린다.
    /// 넣던 키를 새 제공자 자리에 저장해 버리면 Gemini 키가 xAI 파일에 들어간다.
    private func choose(_ next: AIProvider) {
        guard next != provider else { return }
        do {
            try model.selectProvider(next)
        } catch {
            result = .failed("바꾸지 못함: \(error.localizedDescription)")
            return
        }
        stored = next.key.stored()
        draft = ""
        editing = false
        result = nil
    }

    private func remove() {
        do {
            try key.remove()
        } catch {
            result = .failed("지우지 못함: \(error.localizedDescription)")
            return
        }
        stored = nil
        draft = ""
        editing = false
        result = nil
        model.refreshAdvisorKey()
    }

    private func check() {
        checking = true
        result = nil
        Task {
            do {
                let outcome = try await model.advisor.check()
                result = outcome == .ok ? .ok : .quota
            } catch {
                // 오류 본문은 그대로 싣지 않는다. 무엇이 잘못됐는지만 말한다.
                result = .failed(reason(for: error))
            }
            checking = false
        }
    }

    private func reason(for error: Error) -> String {
        guard case AdvisorError.http(let status, _) = error else {
            return "확인하지 못함: \(error.localizedDescription)"
        }
        return switch status {
        case 400, 401, 403:
            "키가 거부됨. 붙여넣을 때 앞뒤가 잘리지 않았는지 확인하기.\(provider.rejectionHint)"
        case 404:
            "이 키로는 \(provider.defaultModels[0]) 모델을 쓸 수 없음. "
            + "\(provider.keyConsoleName)에서 키를 다시 받기."
        default:
            "확인 요청 실패 (HTTP \(status)). 잠시 뒤 다시 누르기."
        }
    }
}

/// 설정 화면에서만 쓰는 제공자별 문구.
private extension AIProvider {
    var keyConsoleName: String {
        switch self {
        case .gemini: "Google AI Studio"
        case .grok: "xAI 콘솔"
        }
    }

    var issueNote: String {
        switch self {
        case .gemini: "Google AI Studio에서 무료로 받음. 결제 수단 없이 하루 한도만큼 씀."
        case .grok: "xAI 콘솔에서 받음. 선불 크레딧에서 빠지므로 콘솔에서 지출 한도를 걸어 두기."
        }
    }

    var checkNote: String {
        switch self {
        case .gemini: "확인은 Google로 짧은 요청을 한 번 보냄. 무료 한도에서 한 번 빠짐."
        case .grok: "확인은 xAI로 짧은 요청을 한 번 보냄. 크레딧이 아주 조금 빠짐."
        }
    }

    /// 키는 맞는데 크레딧이 없을 때도 xAI는 거부로 답할 수 있다. 키만 의심하게 두지 않는다.
    var rejectionHint: String {
        switch self {
        case .gemini: ""
        case .grok: " xAI 콘솔에 크레딧이 남아 있는지도 보기."
        }
    }

    /// 요청마다 보관하지 말라고 보낸다(`RemoteAdvisor`의 `store: false`). 그쪽만 해당한다.
    var retentionNote: String {
        switch self {
        case .gemini: ""
        case .grok: " 요청마다 xAI 쪽에 보관하지 말라고 함께 보냄."
        }
    }
}

// ── 정보 ────────────────────────────────────────────────────────────────────

private struct AboutSettings: View {
    let model: AppModel
    @State private var showingLicense = false
    @State private var showingThirdParty = false
    @State private var copiedDiagnostics = false

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 6) {
                Text("정보").font(FM.F.sans(18, .semibold)).foregroundStyle(FM.C.ink)
                Text("FMScout \(appVersion)\(appBuild)")
                    .font(FM.F.mono(13)).foregroundStyle(FM.C.inkFaint)
            }

            // **신고할 때 붙일 것.** 화면에 뜬 한 줄 말고는 남는 것이 없으면, 모르는
            // 사용자가 「안 돼요」라고 할 때 우리도 그 사람도 할 수 있는 일이 없다.
            SettingsBlock {
                SettingsRow(
                    label: "진단 정보 복사",
                    detail: """
                    버전과 이번 실행의 로그를 클립보드에 담음. 문제를 알릴 때 함께 붙이기. \
                    API 키와 모델에 보낸 내용은 로그에 남지 않음.
                    """,
                    last: true) {
                        GhostButton(title: copiedDiagnostics ? "복사됨" : "복사") {
                            Diagnostics.copyToPasteboard()
                            copiedDiagnostics = true
                        }
                    }
            }

            section("약속") {
                entry("잠재 능력도 현재 능력도 원값을 보이지 않음.",
                      "메모리를 읽는 어려운 길을 택한 이유. 화면에 나오는 것은 역할 적합도뿐.")
                entry("없는 숫자를 지어내지 않음.",
                      "값을 모르는 것과 값이 작은 것은 다름. 모르면 칸을 비우는 대신 칸을 없앰.")
                entry("순위를 섞지 않음.",
                      "커버하는 자리 전부에서 얻는 개선 폭의 합 하나로 셈. 나이·예산·성장은 표시만 하고 순위엔 안 넣음.",
                      last: true)
            }

            // **이 앱 자신의 조건도 밝힌다.** 남의 것만 적어 두고 우리 것을 빼면, 받은
            // 사람이 이 앱을 어떻게 써도 되는지 알 길이 없다. 저장소의 `LICENSE` 와 같은 글이다.
            section("FMScout") {
                entry("MIT License · Copyright © 2026 gord1128",
                      """
                      쓰고 고치고 다시 배포해도 됨. 저작권 표시와 이 허가문을 함께 남길 것. \
                      보증은 없음.
                      """,
                      link: "https://github.com/gord1128/FMScout/blob/main/LICENSE", last: true)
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
            section("함께 설치하는 것", note: "FMProbe 설치를 누르면 게임 폴더에 들어감") {
                entry("UnityDoorstop", "LGPL-2.1 · 고치지 않은 배포본 그대로.",
                      link: "https://github.com/NeighTools/UnityDoorstop")
                entry("BepInEx · Il2CppInterop — arm64로 고쳐진 빌드", """
                      LGPL-2.1 · LGPL-3.0. upstream은 macOS를 x64로만 냄. \
                      고친 쪽과 소스 diff는 아래 저장소에 있음.
                      """, link: "https://github.com/BepInEx/BepInEx")
                entry("DadMych/fm26-player-export-macos", """
                      위 두 구성요소의 arm64 빌드를 여기서 그대로 가져옴. 고친 내용은 \
                      그쪽 NOTICE.md와 docs/ 에 있음 — LGPL이 요구하는 「고친 소스」가 그것임.
                      """, link: "https://github.com/DadMych/fm26-player-export-macos")
                entry("funchook", """
                      GPL-2.0 이상 · 링크 예외 있음. 함께 배포되는 다른 코드에는 GPL이 \
                      미치지 않음. 고치지 않은 배포본 그대로.
                      """, link: "https://github.com/kubo/funchook")
                entry("""
                      Harmony · Cpp2IL · AsmResolver · AssetRipper.CIL/.Primitives · Disarm · \
                      Mono.Cecil · MonoMod · Iced · Capstone.NET · SemanticVersioning
                      """,
                      "MIT · BepInEx 배포본 안에 함께 들어 있음.")
                entry("Dobby", "Apache-2.0", link: "https://github.com/jmpews/Dobby")
                entry(".NET 런타임 (arm64)", "MIT", link: "https://github.com/dotnet/runtime")
                entry("Unity 엔진 어셈블리 — 담지 않음", """
                      BepInEx가 참조하는 UnityEngine 모듈. Unity의 어셈블리라 재배포 조건이 \
                      따로 있어 담지 않음. BepInEx가 첫 실행에 스스로 내려받음 — \
                      그래서 처음 한 번은 인터넷이 필요함.
                      """)
                entry("run_bepinex_arm64.sh",
                      """
                      BepInEx의 실행 스크립트를 arm64 네이티브로 고친 것. \
                      고친 내용은 파일 맨 위 주석에 있음. 셸 스크립트라 배포본이 곧 소스.
                      """,
                      link: "https://github.com/gord1128/FMScout/blob/main/Tools/probekit/run_bepinex_arm64.sh")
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
                      "구단 재정 오프셋이 이 저장소의 공개 기록에서 나옴. 오프셋은 코드가 아니라 사실 — 옮겨 온 코드는 없음.",
                      link: "https://github.com/JelmerBouma1985/fm-ai-assistent")
                entry("FMSuperScout",
                      "선수와 스태프를 vtable로 가르는 방법을 참고함.")
                entry("Google Gemini API · xAI Grok API",
                      """
                      AI 리포트와 질문에만 씀. 설정 › AI에서 고른 쪽의 키를 넣었을 때만 동작하고, \
                      그때는 질문과 재료가 그 회사 서버로 나감. 나머지 화면은 전부 이 기계 안에서 셈.
                      """,
                      last: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("스냅샷 위치").font(FM.F.sans(13, .medium)).foregroundStyle(FM.C.ink)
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
            return "번들에서 \(resource).txt를 찾지 못함."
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

/// 이 빌드가 무엇인지. **배포본은 커밋을 말한다.**
///
/// 번호만으로는 부족하다 — 같은 버전으로 여러 번 짓는 일이 흔하고, 그때 화면에 보이는
/// 것이 똑같아서 새 빌드인지 확인할 길이 없다. 실제로 릴리스 셋이 전부 빌드 `1` 이었다.
///
/// 예전에는 **실행 파일의 수정 시각**으로 갈음했다. 혼자 쓸 때는 그것으로 됐지만
/// 배포본에서는 거짓말이 된다 — 사용자에게 그 시각은 자기가 내려받은 때다.
/// 이제 `Tools/release.sh` 가 커밋 수와 짧은 해시를 심는다.
///
/// 개발 빌드에는 그 값이 없다. 그때는 옛 방식으로 갈음한다 — 여기서 「모름」이라고 적으면
/// 정작 매일 짓는 쪽이 자기 빌드를 못 가린다.
private var appBuild: String {
    let commit = (Bundle.main.object(forInfoDictionaryKey: "FMScoutCommit") as? String)?
        .trimmingCharacters(in: .whitespaces) ?? ""
    let number = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? ""
    if !commit.isEmpty { return " · 빌드 \(number) · \(commit)" }

    guard let url = Bundle.main.executableURL,
          let d = try? url.resourceValues(forKeys: [.contentModificationDateKey])
              .contentModificationDate else { return "" }
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return " · 개발 빌드 " + f.string(from: d)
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
                    Circle().fill(isOn && !locked ? FM.C.onSolid : FM.C.switchKnob)
                        .frame(width: 18, height: 18).padding(2)
                }
                .overlay(Capsule().stroke(locked ? FM.C.border : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "켜짐" : "꺼짐")
        .accessibilityHint(locked ? "끌 수 없는 항목" : "")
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
                        .foregroundStyle(selection == value ? FM.C.onSolid : FM.C.inkFaint)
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
