import Foundation
import OSLog
import FMScoutKit
#if canImport(AppKit)
import AppKit
#endif

/// 「안 돼요」에 붙일 것.
///
/// **모르는 사용자가 신고할 때 첨부할 것이 아무것도 없었다.** 이 앱에는 `print` 도
/// `os.Logger` 도 하나 없어서, 화면에 뜬 한 줄 말고는 남는 것이 없다. 혼자 쓸 때는
/// Xcode 를 붙이면 그만이지만 내려받아 쓰는 사람에게는 그 길이 없다.
///
/// 여기서 만드는 글은 **그대로 붙여넣을 수 있는 것**이어야 한다. 버전만 있고 로그가
/// 없어도 낸다 — 로그를 못 읽었다고 신고까지 막을 이유가 없다.
enum Diagnostics {

    /// 이 빌드가 무엇인지. 로그 첫 줄에 한 번 남겨 두면 **어느 로그를 봐도 자기가 어느
    /// 빌드 것인지 말한다** — 신고에 로그만 붙어 와도 되짚을 수 있다.
    static func noteLaunch() {
        Log.app.notice("""
            켜짐 — FMScout \(version, privacy: .public) 빌드 \(build, privacy: .public) · \
            \(commit ?? "개발", privacy: .public) · macOS \(osVersion, privacy: .public)
            """)
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }
    /// 배포본에만 있다. `Tools/release.sh` 가 심는다.
    static var commit: String? {
        let c = (Bundle.main.object(forInfoDictionaryKey: "FMScoutCommit") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return c.isEmpty ? nil : c
    }
    static var osVersion: String {
        ProcessInfo.processInfo.operatingSystemVersionString
    }

    /// 붙여넣을 글. 머리에 신원, 뒤에 이 실행의 로그.
    static func report() -> String {
        var out = """
        FMScout \(version) · 빌드 \(build) · \(commit ?? "개발 빌드")
        macOS \(osVersion)
        """
        if let log = Log.recent() {
            out += "\n\n── 이번 실행 로그 ──\n\(log)"
        } else {
            // 로그가 없을 수도 있다(방금 켰거나 읽지 못했거나). 그것도 사실이라 적는다 —
            // 빈 자리를 두면 받는 쪽이 「잘린 건가」를 먼저 의심한다.
            out += "\n\n(이번 실행에서 남은 로그 없음)"
        }
        return out
    }

    #if canImport(AppKit)
    static func copyToPasteboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report(), forType: .string)
    }
    #endif
}
