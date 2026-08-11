import SwiftUI

/// 앱의 구역 열 개.
///
/// 셸은 1b(AI 우선 커맨드) 하나뿐이다. 사이드바 워크스페이스(1a)와 둘 사이 토글,
/// 저장된 셸 선호는 디자인에서 폐기됐다 — 이 enum이 사이드바에 얹혀 살던 시절의
/// 이름(`Sidebar.Section`)을 버리고 나온 이유다.
enum Region: String, CaseIterable, Identifiable {
    case dashboard = "대시보드"
    case search = "선수 검색"
    case report = "AI 리포트"
    case shortlist = "숏리스트"
    case compare = "선수 비교"
    case tactic = "전술"
    case squad = "선수단"
    case transfers = "이적 계획"
    case changes = "변화"
    case snapshots = "게임 연결"
    var id: String { rawValue }

    /// 가로 상단 바에 늘 보이는 다섯. 열 개를 가로로 깔면 넘치므로, 질문에서 곧장
    /// 이어지는 것만 남기고 나머지는 더보기 팝오버로 내린다.
    static let primary: [Region] = [.dashboard, .search, .report, .transfers, .tactic]

    var isPrimary: Bool { Region.primary.contains(self) }
}
