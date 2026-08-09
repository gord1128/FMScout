import Foundation
import Observation
import FMScoutKit

/// 앱이 보고 있는 세이브 한 벌과, 그것을 읽어 온 경로.
///
/// 화면 7의 재설계안 그대로다 — 파일을 여는 앱이 아니라 **실행 중인 게임에 붙는 앱**이라,
/// 상태는 "어떤 파일을 열었나"가 아니라 "게임이 켜져 있나 / 마지막으로 언제 읽었나"다.
@MainActor
@Observable
final class AppModel {

    enum Connection: Equatable {
        /// 게임이 돌고 있고 덤프도 최신이다.
        case live
        /// 게임은 꺼져 있지만 보관된 스냅샷으로 볼 수 있다.
        case offline(lastRead: Date?)
        /// 아직 아무것도 읽지 못했다.
        case none

        var koreanName: String {
            switch self {
            case .live: "연결됨"
            case .offline: "게임 꺼짐 · 보관본 표시 중"
            case .none: "데이터 없음"
            }
        }
    }

    private(set) var snapshot: Snapshot?
    private(set) var connection: Connection = .none
    private(set) var snapshots: [SnapshotStore.Ref] = []
    private(set) var loadError: String?
    private(set) var isLoading = false
    /// 직전 스냅샷과의 변화. 보관본이 둘 이상일 때만 채워진다.
    private(set) var diff: SnapshotDiff?

    private let store = SnapshotStore()

    // ── 파생 ────────────────────────────────────────────────────────────────

    var plan: TransferPlan? {
        guard let snapshot else { return nil }
        if let cached = cachedPlan, cachedPlanDate == snapshot.date { return cached }
        let p = TransferPlan(snapshot: snapshot)
        cachedPlan = p
        cachedPlanDate = snapshot.date
        return p
    }
    private var cachedPlan: TransferPlan?
    private var cachedPlanDate: FMDate??

    var analysis: SquadAnalysis? {
        guard let snapshot, let plan else { return nil }
        if let cached = cachedAnalysis, cachedAnalysisDate == snapshot.date { return cached }
        let a = SquadAnalysis(snapshot: snapshot, scope: plan.scope)
        cachedAnalysis = a
        cachedAnalysisDate = snapshot.date
        return a
    }
    private var cachedAnalysis: SquadAnalysis?
    private var cachedAnalysisDate: FMDate??

    var registration: SquadRegistration? { plan?.registration }

    /// 유럽 대회 A리스트는 국내 등록과 별개 명단이라 따로 낸다.
    var continentalRegistration: SquadRegistration? {
        guard let snapshot, let today = snapshot.date,
              RegistrationRules.europeanLeagues.contains(snapshot.me.league) else { return nil }
        return SquadRegistration(squad: snapshot.squad,
                                 rules: .uefaChampionsLeague, on: today)
    }

    // ── 읽기 ────────────────────────────────────────────────────────────────

    func refresh() {
        isLoading = true
        defer { isLoading = false }
        loadError = nil

        // 덤프가 있으면 먼저 보관한다 — 지나간 인게임 날짜는 다시 읽을 수 없다.
        let dump = DumpLoader.defaultURL
        if FileManager.default.fileExists(atPath: dump.path) {
            _ = try? store.archive(dumpAt: dump)
        }
        snapshots = store.all()

        // 최신 보관본을 본다. 덤프 파일 자체보다 이쪽이 낫다 — 게임이 꺼져 있어도
        // 마지막으로 본 상태를 그대로 이어서 볼 수 있기 때문이다.
        if let latest = snapshots.last {
            do {
                snapshot = try store.load(latest)
                connection = gameIsRunning ? .live : .offline(lastRead: latest.capturedAt)
            } catch {
                loadError = "스냅샷을 읽지 못했습니다: \(error.localizedDescription)"
            }
        } else if FileManager.default.fileExists(atPath: dump.path) {
            do {
                snapshot = try DumpLoader.load(from: dump)
                connection = gameIsRunning ? .live : .offline(lastRead: nil)
            } catch {
                loadError = "덤프를 읽지 못했습니다: \(error.localizedDescription)"
            }
        } else {
            connection = .none
            loadError = "읽어 온 데이터가 없습니다. 게임을 켜고 FMProbe로 덤프를 뜨세요."
        }

        cachedPlan = nil
        cachedAnalysis = nil
        computeDiff()
    }

    private func computeDiff() {
        diff = nil
        guard snapshots.count >= 2,
              let a = try? store.load(snapshots[snapshots.count - 2]),
              let b = try? store.load(snapshots[snapshots.count - 1]) else { return }
        diff = SnapshotDiff(from: a, to: b)
    }

    /// FM이 돌고 있는지. 프로세스 목록을 직접 보는 대신 실행 중인 앱을 확인한다 —
    /// BepInEx 섀도 번들로 띄우든 Steam으로 띄우든 같은 번들 이름으로 잡힌다.
    private var gameIsRunning: Bool {
        let names = ProcessInfo.processInfo.environment["FMSCOUT_FAKE_GAME"] != nil
            ? ["Football Manager 26"] : runningProcessNames()
        return names.contains { $0.localizedCaseInsensitiveContains("Football Manager") }
    }

    private func runningProcessNames() -> [String] {
        // NSWorkspace는 GUI 앱만 보므로 FM은 여기 잡힌다. 실패해도 앱은 계속 동작해야 하니
        // 못 찾으면 그냥 "꺼짐"으로 본다.
        #if canImport(AppKit)
        return NSWorkspace.shared.runningApplications.compactMap(\.localizedName)
        #else
        return []
        #endif
    }
}

#if canImport(AppKit)
import AppKit
#endif
