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
    case shortlist = "관심 선수"
    case compare = "선수 비교"
    case tactic = "전술"
    case squad = "선수단"
    case stats = "스탯"
    case transfers = "이적 계획"
    case changes = "변화"
    case snapshots = "게임 연결"
    var id: String { rawValue }

    /// 가로 상단 바에 늘 보이는 다섯. 열 개를 가로로 깔면 넘치므로 나머지는 더보기로 내린다.
    ///
    /// 고른 기준은 **다시 찾는 빈도**와 **다른 입구가 있는지**다(2026-08-11 확정).
    /// - 대시보드 → 선수 검색 → AI 리포트 → 숏리스트는 스카우팅이 실제로 흐르는 순서다.
    /// - 이적 계획은 이 앱의 결과물인데 **다른 데서 들어갈 길이 없다.**
    /// - 선수 비교는 선수 상세에서 "비교에 추가"로 담은 뒤에야 볼 것이 생기므로 한 단계 늦어도 된다.
    /// - 전술은 모든 점수를 좌우하지만 세이브당 한 번 정하고 거의 안 들어간다 — 영향이 크다고
    ///   상단에 두면, 자주 쓰는 것이 밀려난다.
    static let primary: [Region] = [.dashboard, .search, .report, .shortlist, .transfers]

    var isPrimary: Bool { Region.primary.contains(self) }
}

/// 화면 하나가 다른 구역으로 건너가는 통로.
///
/// 스탯의 비교 트레이가 `나란히 보기`로 선수 비교 화면에 가야 하는데, 지금 어느 구역을
/// 보고 있는지는 셸이 들고 있다. 화면마다 바인딩을 물려 내리면 지나는 길목이 전부
/// 그걸 알아야 하므로, 통로 하나만 환경에 얹는다.
struct RegionRouter {
    let go: (Region) -> Void
    func callAsFunction(_ region: Region) { go(region) }
}

extension EnvironmentValues {
    @Entry var goToRegion = RegionRouter { _ in }
}
