import Foundation
import Observation
import FMScoutKit
#if canImport(AppKit)
import AppKit
#endif

/// FMProbe와 그것이 딛고 서는 것들을 게임 폴더에 넣는다.
///
/// 앱 자신은 게임을 읽지 않는다 — 읽는 일은 게임 안에서 도는 BepInEx 플러그인이 하고,
/// 이 타입은 그 플러그인이 설 자리를 만들 뿐이다.
///
/// 지키는 것 둘:
/// - **남의 것을 건드리지 않는다.** `BepInEx/plugins/` 에는 이미 다른 사람의 플러그인이
///   있을 수 있다(설치 확인 시점에 `FM26PlayerExport`·`FM26DisplayFix` 가 있었다).
///   우리 폴더만 지우고 우리 폴더만 쓴다.
/// - **Steam 설정을 고치지 않는다.** `localconfig.vdf` 는 Steam이 떠 있으면 종료할 때
///   덮어쓰고, 그 안에서 우리 게임 항목을 찾는 것도 함정이다. 실행 옵션을 심는 대신
///   `steam_appid.txt` 를 두고 실행 스크립트를 앱이 직접 띄운다.
@MainActor
@Observable
final class ProbeInstaller {

    enum Status: Equatable {
        /// 게임 폴더를 못 찾았다. 사용자가 직접 골라야 한다.
        case gameNotFound
        case notInstalled
        case installed(version: String)
        /// 깔려 있지만 앱이 들고 있는 것이 더 새롭다.
        case outdated(installed: String, bundled: String)
    }

    /// 게임에 **실제로 물려 있는** 플러그인. 디스크에 깔린 것이 아니라 로드된 것이다.
    ///
    /// 둘은 다를 수 있고, 그 차이가 사람을 헷갈리게 한다 — 새 DLL 을 넣어도 게임을 다시
    /// 켜기 전까지는 옛 플러그인이 돌고 있는데, 앱은 디스크만 보고 "설치됨"이라고 말했다.
    /// 플러그인이 뜰 때 스스로 적어 두는 파일을 읽는다.
    var loadedPlugin: (version: String, at: String)? {
        guard let d = try? Data(contentsOf: ProbeFiles.directory
                .appendingPathComponent("plugin.json")),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: String],
              let v = j["version"] else { return nil }
        return (v, j["loadedAt"] ?? "")
    }

    private(set) var status: Status = .gameNotFound
    private(set) var game: URL?
    private(set) var step: String?
    private(set) var error: String?
    private(set) var isWorking = false

    /// 앱 번들이 들고 있는 짐. 없으면 설치 기능 자체를 내지 않는다 —
    /// 개발 빌드에서는 `Tools/make-probekit.sh` 를 안 돌렸을 수 있다.
    var payload: URL? {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("ProbeKit"),
              FileManager.default.fileExists(atPath: url.appendingPathComponent("game").path)
        else { return nil }
        return url
    }

    var bundledVersion: String? {
        payload.flatMap { Self.manifestVersion(at: $0.appendingPathComponent("manifest.json")) }
    }

    init() { locate() }

    // ── 게임 찾기 ───────────────────────────────────────────────────────────

    private static let overrideKey = "gameFolder"

    /// Steam 라이브러리를 훑어 게임 폴더를 찾는다. 사용자가 직접 고른 적이 있으면 그것이 이긴다.
    func locate() {
        if let saved = UserDefaults.standard.string(forKey: Self.overrideKey),
           FileManager.default.fileExists(atPath: saved) {
            adopt(URL(fileURLWithPath: saved)); return
        }
        for library in Self.steamLibraries() {
            let candidate = library
                .appendingPathComponent("steamapps/common/Football Manager 26")
            if FileManager.default.fileExists(atPath: candidate.path) {
                adopt(candidate); return
            }
        }
        game = nil
        status = .gameNotFound
    }

    func choose(_ folder: URL) {
        UserDefaults.standard.set(folder.path, forKey: Self.overrideKey)
        adopt(folder)
    }

    private func adopt(_ folder: URL) {
        game = folder
        error = nil
        refreshStatus()
    }

    /// `libraryfolders.vdf` 는 라이브러리마다 `"path"  "…"` 한 줄씩 적어 둔다.
    /// 정식 파서를 쓸 만큼 복잡한 파일이 아니라 그 줄만 긁는다.
    private static func steamLibraries() -> [URL] {
        let root = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support/Steam")
        var found = [root]
        let vdf = root.appendingPathComponent("steamapps/libraryfolders.vdf")
        if let text = try? String(contentsOf: vdf, encoding: .utf8) {
            for line in text.split(separator: "\n") where line.contains("\"path\"") {
                let parts = line.split(separator: "\"").map(String.init)
                if let path = parts.last(where: { $0.hasPrefix("/") }) {
                    found.append(URL(fileURLWithPath: path))
                }
            }
        }
        return found
    }

    // ── 상태 ────────────────────────────────────────────────────────────────

    func refreshStatus() {
        guard let game else { status = .gameNotFound; return }
        let marker = game.appendingPathComponent("BepInEx/plugins/FMProbe/probekit.json")
        guard let installed = Self.manifestVersion(at: marker) else {
            status = .notInstalled; return
        }
        // **날짜는 비교에만 쓴다.** 갱신 여부를 가리기에는 좋지만(순서가 있다) 화면에
        // 보여 줄 것이 못 된다 — "설치됨 · 20260817"은 버전처럼 보이지만 버전이 아니다.
        // 보여 주는 것은 플러그인이 스스로 밝힌 버전이다.
        let shown = Self.manifest(at: marker, key: "probe") ?? installed
        if let bundled = bundledVersion, bundled > installed {
            let newer = payload.flatMap {
                Self.manifest(at: $0.appendingPathComponent("manifest.json"), key: "probe")
            } ?? bundled
            status = .outdated(installed: shown, bundled: newer)
        } else {
            status = .installed(version: shown)
        }
    }

    private static func manifestVersion(at url: URL) -> String? { manifest(at: url, key: "version") }

    private static func manifest(at url: URL, key: String) -> String? {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json[key] as? String
    }

    // ── 설치 ────────────────────────────────────────────────────────────────

    /// 게임이 떠 있으면 복사가 실패한다 — 실행 중인 번들 안을 건드리게 되기 때문이다.
    /// 실패하고 나서 알려 주는 대신 시작 전에 막는다.
    var gameIsRunning: Bool {
        #if canImport(AppKit)
        NSWorkspace.shared.runningApplications
            .compactMap(\.localizedName)
            .contains { $0.localizedCaseInsensitiveContains("Football Manager") }
        #else
        false
        #endif
    }

    /// 게임 폴더를 되돌리는 일은 **킷이 한다.** 남의 설치를 지우고 옮기는 일이라
    /// 조용히 틀리면 안 되고, 화면 코드 안에 두면 시험할 방법이 없다.
    let files = ProbeInstall()

    /// 이 게임 폴더로 되돌릴 수 있는가.
    var canUninstall: Bool {
        guard game != nil else { return false }
        switch status {
        case .installed, .outdated: return true
        case .notInstalled, .gameNotFound: return false
        }
    }

    func install() async {
        guard let payload, let game, !isWorking else { return }
        guard !gameIsRunning else {
            error = "FM26이 켜져 있음. 게임 끄고 다시 누르기."
            return
        }
        isWorking = true
        error = nil
        defer { isWorking = false; step = nil; refreshStatus() }

        do {
            // 90MB를 옮긴다. 메인 스레드에서 하면 그동안 창이 멈춘다.
            for try await progress in Self.copyStream(from: payload, to: game) {
                step = progress
            }
        } catch {
            self.error = (error as NSError).localizedDescription
        }
    }

    /// 게임 폴더를 설치 전으로 돌린다.
    ///
    /// 설치와 같은 이유로 **게임이 떠 있으면 막는다** — 실행 중인 번들 안을 건드리게 된다.
    func uninstall() async {
        guard let game, !isWorking else { return }
        guard !gameIsRunning else {
            error = "FM26이 켜져 있음. 게임 끄고 다시 누르기."
            return
        }
        isWorking = true
        error = nil
        step = "걷어내는 중…"
        defer { isWorking = false; step = nil; refreshStatus() }
        do {
            try await Task.detached(priority: .userInitiated) {
                try ProbeInstall().uninstall(game: game)
            }.value
        } catch {
            self.error = (error as NSError).localizedDescription
        }
    }

    /// 옮기는 동안 어디까지 왔는지 흘려보낸다.
    private nonisolated static func copyStream(from payload: URL,
                                               to game: URL) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task.detached(priority: .userInitiated) {
                do {
                    let fm = FileManager.default
                    let src = payload.appendingPathComponent("game")
                    let replace = ProbeInstall.replacedFolders
                    let keepIfPresent = ProbeInstall.keptIfPresent
                    let files = ProbeInstall.placedFiles
                    let store = ProbeInstall()

                    // **밀어내기 전에 옮겨 둔다.** 예전에는 그냥 지웠다. 이미 BepInEx 를
                    // 쓰던 사람의 `core`·`unity-libs`·`dotnet_arm64` 가 그대로 사라졌고,
                    // 되돌릴 방법이 없었다 — 게임을 다시 받는 것 말고는.
                    //
                    // 백업은 **처음 것만** 지킨다. 두 번째 설치에서 다시 뜨면 그때 밀려나는
                    // 것은 우리가 지난번에 넣은 것이라, 덮어쓰면 진짜 원본을 잃는다.
                    continuation.yield("지금 있는 것 옮겨 두는 중…")
                    try store.makeBackupIfNeeded(game: game)

                    // 여기부터 실패하면 백업에서 되돌린다. 반쯤 갈아 끼운 게임 폴더를
                    // 남기지 않는다 — 그 상태는 사용자가 손으로 고칠 수 없다.
                    do {
                        for path in replace {
                            continuation.yield("\(path) 옮기는 중…")
                            let to = game.appendingPathComponent(path)
                            try? fm.removeItem(at: to)
                            try fm.createDirectory(at: to.deletingLastPathComponent(),
                                                   withIntermediateDirectories: true)
                            try fm.copyItem(at: src.appendingPathComponent(path), to: to)
                        }
                        for path in keepIfPresent {
                            let to = game.appendingPathComponent(path)
                            guard !fm.fileExists(atPath: to.path) else { continue }
                            try? fm.copyItem(at: src.appendingPathComponent(path), to: to)
                        }
                        for name in files {
                            let from = src.appendingPathComponent(name)
                            guard fm.fileExists(atPath: from.path) else { continue }
                            let to = game.appendingPathComponent(name)
                            try? fm.removeItem(at: to)
                            try fm.copyItem(at: from, to: to)
                        }
                    } catch {
                        continuation.yield("실패 — 있던 것으로 되돌리는 중…")
                        store.restoreBackup(game: game)
                        throw error
                    }

                    continuation.yield("실행 권한과 격리 딱지 정리…")
                    try? fm.setAttributes([.posixPermissions: 0o755],
                                          ofItemAtPath: game
                                            .appendingPathComponent("run_bepinex_arm64.sh").path)
                    // 내려받은 파일에는 `com.apple.quarantine` 이 붙는다. 그대로 두면
                    // 게임이 doorstop dylib을 로드하지 못한다.
                    for path in replace + files {
                        Self.run("/usr/bin/xattr",
                                 ["-dr", "com.apple.quarantine",
                                  game.appendingPathComponent(path).path])
                    }

                    // 무엇을 넣었는지 남긴다. 다음에 "설치됨 / 갱신 필요"를 이걸로 가른다.
                    let marker = game
                        .appendingPathComponent("BepInEx/plugins/FMProbe/probekit.json")
                    try? fm.copyItem(at: payload.appendingPathComponent("manifest.json"),
                                     to: marker)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    @discardableResult
    private nonisolated static func run(_ tool: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }

    // ── 실행 ────────────────────────────────────────────────────────────────

    /// 게임에 넘기는 실행 옵션.
    ///
    /// `run_bepinex_arm64.sh` 가 마지막 줄에서 `"$executable_path" "$@"` 로 받은 인자를
    /// 그대로 게임에 넘긴다 — 그래서 여기 적은 것이 그대로 FM 에 닿는다.
    ///
    /// **창 모드로 띄운다.** 전체 화면이면 앱과 게임을 나란히 놓고 볼 수가 없는데,
    /// 이 앱은 게임을 보면서 쓰라고 만든 것이다.
    static let gameArguments = ["--windowed", "--resizable"]

    /// 게임을 **FMProbe를 물린 채로** 띄운다.
    ///
    /// Steam 실행 옵션을 심는 대신 스크립트를 직접 부른다 — `steam_appid.txt` 가 있어서
    /// Steam 밖에서 떠도 게임이 자기 앱 ID를 안다.
    func launchGame() {
        guard let game else { return }
        // 두 벌을 띄우면 FMProbe도 두 벌이 된다. 그런데 명령 파일(`~/fmprobe.cmd`)과
        // 덤프(`~/fmdump.json`)는 홈에 하나씩뿐이라, 두 REPL이 같은 명령을 집어 같은
        // 파일에 겹쳐 쓴다 — 41MB짜리 JSON이 그렇게 깨진다.
        guard !gameIsRunning else {
            error = "FM26이 켜져 있음. 게임 끄고 다시 누르기."
            return
        }
        let script = game.appendingPathComponent("run_bepinex_arm64.sh")
        guard FileManager.default.fileExists(atPath: script.path) else {
            error = "실행 스크립트 없음. 먼저 설치하기."
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path] + Self.gameArguments
        p.currentDirectoryURL = game
        do { try p.run() } catch { self.error = error.localizedDescription }
    }
}
