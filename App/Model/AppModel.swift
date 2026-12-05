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
            case .offline: "게임 꺼짐 · 스냅샷 표시 중"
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
    /// 지나간 시즌. 스냅샷을 시즌으로 묶어 둔 것이라 따로 읽을 것이 없다.
    let seasonArchive = SeasonArchive()

    /// 지금 열려 있는 선수의 지난 시즌들. **한 사람 것만 들고 있는다** — 시즌 파일 하나가
    /// 5MB고, 108,668명 전부를 메모리에 펴 두면 스냅샷을 한 벌 더 드는 셈이 된다.
    private(set) var openPlayerSeasons: [SeasonArchive.Line] = []
    @ObservationIgnored private var openPlayerSeasonsFor: Player.ID?

    /// 선수 시트가 열릴 때 부른다. 같은 선수면 아무 일도 하지 않는다.
    func loadSeasons(for player: Player) async {
        guard openPlayerSeasonsFor != player.id else { return }
        openPlayerSeasonsFor = player.id
        openPlayerSeasons = []
        let archive = seasonArchive
        let id = player.id
        let lines = await Task.detached(priority: .userInitiated) {
            archive.history(of: id)
        }.value
        // 그 사이에 다른 선수를 열었으면 늦게 온 답은 버린다.
        guard openPlayerSeasonsFor == id else { return }
        openPlayerSeasons = lines
    }
    private let probe = ProbeBridge()
    private let shortlistStore = ShortlistStore()
    private let tacticStore = TacticStore()

    /// 사용자가 쓰는 전술. **비어 있으면 비어 있는 대로 둔다** — 기본 전술을 가정하면
    /// 모든 판정이 조용히 그쪽으로 기운다. 없을 때는 포지션별 표준 역할로 재고,
    /// 화면에서 그렇다고 말한다.
    var tactic: Tactic? {
        didSet {
            guard tactic != oldValue else { return }
            // 피치에서 토큰을 끄는 동안 이 setter는 초당 예순 번 불린다. 그때마다 스쿼드
            // 전체를 다시 재고 41MB짜리 세이브에서 파생한 계획을 버리면 드래그가 끊긴다.
            // 좌표는 형태를 보기 위한 것이지 평가에 들어가지 않으므로, 평가에 실제로
            // 관여하는 부분이 바뀌었을 때만 버린다.
            if tactic?.scoringKey != oldValue?.scoringKey {
                cachedPlan = nil; cachedAnalysis = nil; cachedSuccession = nil; cachedRenewals = nil; cachedCurves = nil; cachedLesserKnown = nil; cachedListed = nil; cachedExpiring = nil
                // **버렸으면 다시 예열한다.** 버리기만 하고 두면 다음에 계획을 읽는 화면이
                // 메인 스레드에서 그것을 만든다 — 11만 명 세이브에서 릴리스로 재어 0.59초다.
                // 역할 하나를 바꾸고 대시보드로 넘어가면 그 자리에서 창이 멎었다.
                warmUp()
            }
            scheduleTacticSave()
        }
    }

    @ObservationIgnored private var tacticSave: Task<Void, Never>?

    /// 같은 이유로 저장도 모아서 한다. 드래그 한 번에 JSON을 수백 번 쓸 일이 아니다.
    /// 앱이 그 사이에 죽으면 마지막 몇 밀리초의 자리 이동을 잃지만, 그건 다시 끌면 된다.
    private func scheduleTacticSave() {
        tacticSave?.cancel()
        tacticSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let self else { return }
            try? self.tacticStore.save(self.tactic)
        }
    }

    // ── 화면 사이를 오가는 선택 ──────────────────────────────────────────────

    /// 선수 상세로 열려 있는 선수. 어느 화면에서 이름을 눌러도 여기로 모인다.
    var selectedPlayer: Player?
    /// 비교판에 올린 선수들 (2~4명).
    var comparing: [Player] = []
    /// 검색 조건. 필터 칩과 자연어 조건이 같은 객체를 쓴다.
    var query = PlayerQuery()

    // ── 검색 결과 ────────────────────────────────────────────────────────────
    // 결과를 화면이 아니라 모델이 들고 있다. 화면이 들고 있으면 탭을 옮길 때마다 상태가
    // 버려지고, 검색 화면으로 돌아올 때마다 6만 8천 명을 처음부터 다시 재게 된다.

    private(set) var searchHits: [PlayerHit] = []
    private(set) var isSearching = false
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    /// 몇 번째 검색인가. 결과를 받은 작업이 **아직 최신인지** 가리는 데 쓴다.
    @ObservationIgnored private var searchGeneration = 0
    /// 지금 답하고 있거나 답한 질문. 같은 질문이면 다시 묻지 않는다 — 화면을 떠났다
    /// 돌아오는 것은 새 질문이 아니다.
    /// 검색 결과를 어느 열로 세울까.
    ///
    /// **스탯은 되는데 검색은 안 됐다.** 같은 표를 두 벌의 규칙으로 쓰던 자리다.
    /// 다시 찾지 않고 이미 받은 결과를 세우기만 한다 — 조건이 그대로면 순서만 바뀐다.
    enum HitSort: String, CaseIterable {
        case score, age, growth, value

        var koreanName: String {
            switch self {
            case .score: "적합도"
            case .age: "나이"
            case .growth: "성장"
            case .value: "가이드 가치"
            }
        }
    }

    var searchSort: HitSort = .score

    /// 세워 놓은 결과. **나이만 오름차순이 기본이다** — 스탯 표와 같은 규칙이다.
    var sortedHits: [PlayerHit] {
        switch searchSort {
        case .score: searchHits            // 킷이 이미 적합도 순으로 준다
        case .age: searchHits.sorted { ($0.age ?? .max) < ($1.age ?? .max) }
        case .growth: searchHits.sorted { ($0.growth ?? -.infinity) > ($1.growth ?? -.infinity) }
        case .value: searchHits.sorted { $0.player.guideValue > $1.player.guideValue }
        }
    }

    @ObservationIgnored private var searched: (query: PlayerQuery, date: FMDate?)?

    /// 조건이 바뀌었으면 다시 찾는다. 안 바뀌었으면 아무 일도 하지 않는다.
    func search() {
        guard let snapshot else { searchHits = []; return }
        if let searched, searched.query == query, searched.date == snapshot.date { return }
        let query = self.query
        searched = (query, snapshot.date)
        searchTask?.cancel()
        isSearching = true
        searchGeneration &+= 1
        let gen = searchGeneration
        searchTask = Task { [weak self] in
            let hits = await Task.detached(priority: .userInitiated) {
                snapshot.search(query)
            }.value
            guard let self, gen == self.searchGeneration else { return }
            // **세대가 같으면 내가 마지막 작업이다** — 취소됐든 아니든 스피너는 내가 끈다.
            // `Task.isCancelled` 로만 갈라 놓으면, 뒤에 켜 줄 작업이 없는 취소에서
            // 스피너가 영영 남는다. 나를 밀어낸 작업이 있으면 그쪽이 자기 것을 끈다.
            self.searchHits = hits
            self.isSearching = false
        }
    }

    // ── 스탯 테이블 ─────────────────────────────────────────────────────────

    /// 스탯 테이블의 조건. **검색과 따로 둔다** — 한 객체를 나눠 쓰면 검색에서 건 나이
    /// 조건이 스탯 표에 따라붙고, 그걸 눈치채려면 두 화면을 왔다 갔다 해야 한다.
    var statQuery: PlayerQuery = {
        var q = PlayerQuery()
        // 다섯 경기. 이게 없으면 12분 뛴 선수가 모든 열에서 1등을 한다.
        q.minMinutes = 450
        // 발굴은 남의 선수만 보는 일이 아니다 — 우리 선수가 그 지표에서 어디쯤인지도
        // 같은 표에서 보여야 판단이 된다.
        q.excludeOwnClub = false
        // **여기가 검색과 갈리는 자리다.** 성적을 견주는 표라, 왼쪽 풀백만 뛴 선수를
        // "중앙 수비도 된다"는 이유로 중앙 수비 표에 놓으면 그 숫자는 중앙 수비의
        // 숫자가 아니다.
        q.mainPositionOnly = true
        return q
    }()

    /// 표에 놓는 열들. 하나만 있으면 "이 지표 잘하는 선수"까지만 물을 수 있다.
    var statColumns: [StatColumn] = StatColumn.defaults
    /// 줄을 세우는 열. 머리글을 누르면 바뀐다.
    var statColumn: StatColumn = .averageRating
    var statBasis: StatBasis = .per90
    /// 표로 볼지 산점도로 볼지.
    var statMode = "table"
    /// 산점도의 두 축. 표에서 고른 열 중에서 고른다.
    var statX: StatColumn = .expectedGoals
    var statY: StatColumn = .goals
    private(set) var statPoints: [StatTable.Point] = []
    /// 산점도를 백분위로 그렸는가. 축 이름이 이걸 말해야 한다.
    private(set) var statPointsArePercentile = false
    private(set) var statGrid: [StatTable.GridRow] = []
    /// 줄 세우는 열에 값이 없어 표에서 빠진 인원. **0이면 할 말이 없다.**
    private(set) var statDroppedBySort = 0
    private(set) var statRows: [StatTable.Row] = []
    private(set) var isComputingStats = false
    @ObservationIgnored private var statTask: Task<Void, Never>?
    @ObservationIgnored private var statGeneration = 0
    @ObservationIgnored private var computedStats: (PlayerQuery, [String], StatColumn, StatBasis, FMDate?)?

    /// 마지막으로 기본 리그를 걸어 준 리그. **어느 세이브에 걸었는지를 기억해야** 다른
    /// 세이브를 열었을 때 다시 걸 수 있다.
    @ObservationIgnored private var statLeaguesDefaultedFor: String?

    func computeStats() {
        guard let snapshot else { statRows = []; return }
        // 리그를 안 걸면 393개 리그의 1등이 위에 몰려 발굴이 아니라 리그 목록이 된다.
        // 판단은 `PlayerQuery.applyDefaultLeague` 가 한다(그쪽에 테스트가 있다).
        if statQuery.applyDefaultLeague(snapshot.me.league,
                                        lastDefaulted: statLeaguesDefaultedFor) {
            statLeaguesDefaultedFor = snapshot.me.league
        }
        let key = (statQuery,
                   statColumns.map(\.id) + [statMode, statX.id, statY.id],
                   statColumn, statBasis, snapshot.date)
        if let c = computedStats, c.0 == key.0, c.1 == key.1, c.2 == key.2, c.3 == key.3,
           c.4 == key.4 { return }
        computedStats = key
        statTask?.cancel()
        isComputingStats = true
        statGeneration &+= 1
        let gen = statGeneration
        let q = statQuery, cols = statColumns, col = statColumn, basis = statBasis
        let scatter = statMode == "scatter", x = statX, y = statY
        statTask = Task { [weak self] in
            let out = await Task.detached(priority: .userInitiated) {
                scatter
                    ? (grid: StatTable.Grid(rows: [], droppedBySort: 0),
                       s: snapshot.statScatter(q, x: x, y: y, basis: basis))
                    : (grid: snapshot.statGrid(q, columns: cols, sortBy: col, basis: basis),
                       s: (points: [StatTable.Point](), percentile: false))
            }.value
            guard let self, gen == self.statGeneration else { return }
            self.statGrid = out.grid.rows
            self.statDroppedBySort = out.grid.droppedBySort
            self.statPoints = out.s.points
            self.statPointsArePercentile = out.s.percentile
            self.isComputingStats = false
        }
    }

    var shortlists: [Shortlist] = []
    var activeShortlistID: UUID?

    var activeShortlist: Shortlist? {
        shortlists.first { $0.id == activeShortlistID } ?? shortlists.first
    }

    func loadShortlists() {
        shortlists = shortlistStore.load()
        // **담아 둔 것이 있는 목록을 먼저 연다.** 첫째 목록을 그냥 고르면, 선수가 든
        // 목록이 둘 있는데도 0명짜리가 열려 첫 화면이 「비어 있습니다」가 된다.
        // 전부 비었을 때만 빈 목록을 보여 준다 — 그때는 그것이 사실이다.
        if activeShortlistID == nil {
            activeShortlistID = shortlists.first { !$0.entries.isEmpty }?.id
                ?? shortlists.first?.id
        }
    }

    /// 마지막 저장이 실패했으면 그 사실. 담기·빼기가 디스크에 안 써졌는데 화면만
    /// 성공한 것처럼 보이면, 앱을 껐다 켠 뒤에야 알게 된다.
    private(set) var shortlistSaveFailed = false

    private func persistShortlists() {
        do {
            try shortlistStore.save(shortlists)
            shortlistSaveFailed = false
        } catch {
            shortlistSaveFailed = true
        }
    }

    /// 어느 목록에든 담겨 있는가. 별을 채울지 정하는 데 쓴다.
    func isShortlisted(_ player: Player) -> Bool {
        shortlists.contains { $0.entries.contains { $0.playerID == player.id } }
    }

    /// 이 선수를 담고 있는 목록들. 목록이 여럿이면 어디에 담겼는지 화면이 보여 줘야 한다.
    func shortlistsContaining(_ player: Player) -> [Shortlist] {
        shortlists.containing(player.id)
    }

    func isShortlisted(_ player: Player, in listID: UUID) -> Bool {
        shortlists.first { $0.id == listID }?
            .entries.contains { $0.playerID == player.id } ?? false
    }

    /// 목록을 **찍어서** 담거나 뺀다.
    func toggleShortlist(_ player: Player, in listID: UUID) {
        shortlists = shortlists.togglingShortlist(player.id, in: listID)
        persistShortlists()
    }

    /// 목록이 하나뿐일 때의 담기/빼기. 고를 것이 없으면 묻지 않는다.
    ///
    /// 목록이 여럿이면 **아무것도 하지 않는다.** 예전에는 보고 있던 목록에 말없이 넣었는데,
    /// 검색 화면에서 별을 누르는 사람은 자기가 어느 목록을 보고 있었는지 알지 못한다 —
    /// 담기는 했지만 어디에 담겼는지 모르는 상태가 된다. 그때는 화면이 목록을 묻는다.
    func toggleShortlist(_ player: Player) {
        guard shortlists.count == 1, let id = shortlists.first?.id else { return }
        toggleShortlist(player, in: id)
    }

    func setStage(_ stage: Shortlist.Stage, for playerID: UInt32) {
        guard let id = activeShortlistID,
              let i = shortlists.firstIndex(where: { $0.id == id }),
              let j = shortlists[i].entries.firstIndex(where: { $0.playerID == playerID })
        else { return }
        shortlists[i].entries[j].stage = stage
        persistShortlists()
    }

    func addShortlist(named name: String) {
        let list = Shortlist(name: shortlists.uniqueShortlistName(name))
        shortlists.append(list)
        activeShortlistID = list.id
        persistShortlists()
    }

    /// 목록을 지울 수 있는가. 규칙은 킷에 있다 — 화면은 단추를 잠그는 데 쓴다.
    var canDeleteShortlist: Bool { shortlists.canDeleteShortlist }

    /// 목록 하나를 통째로 지운다. **되돌릴 수 없다** — 화면이 먼저 물어본다.
    func deleteShortlist(_ id: UUID) {
        let after = shortlists.removingShortlist(id, active: activeShortlistID)
        guard after.lists.count != shortlists.count else { return }
        shortlists = after.lists
        activeShortlistID = after.active
        persistShortlists()
    }

    func player(id: UInt32) -> Player? { snapshot?[id] }

    /// 비교에 담을 수 있는 인원. 선수 비교 화면의 상한과 **같은 수**다.
    static let compareLimit = 4

    /// 자리가 차서 담기지 못한 마지막 시도. 트레이가 이 말을 한 줄로 낸다.
    ///
    /// 상한에서 다섯째를 누르면 버튼이 눌렸는데 아무 일도 일어나지 않는다 —
    /// 고장으로 읽힌다. 무엇을 해야 담기는지(하나 빼기)를 그 자리에서 말한다.
    var compareRejected: String?

    func toggleCompare(_ player: Player) {
        if let i = comparing.firstIndex(where: { $0.id == player.id }) {
            comparing.remove(at: i)
            compareRejected = nil
        } else if comparing.count < Self.compareLimit {
            comparing.append(player)
            compareRejected = nil
        } else {
            compareRejected = player.displayName
            // 안내가 영영 남으면 다른 화면으로 옮겨도 따라붙는다. 읽을 만큼만 두고 지운다.
            let name = player.displayName
            rejectTask?.cancel()
            rejectTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, let self, self.compareRejected == name else { return }
                self.compareRejected = nil
            }
        }
    }

    @ObservationIgnored private var rejectTask: Task<Void, Never>?

    func isComparing(_ player: Player) -> Bool {
        comparing.contains { $0.id == player.id }
    }

    /// 트레이를 비운다. **되돌릴 수 있는 조작은 확인하지 않는다**(`2n`).
    func clearComparing() {
        comparing = []
        compareRejected = nil
    }

    // ── 질문 ────────────────────────────────────────────────────────────────

    enum AskState: Equatable {
        case idle
        case thinking
        case answered(String)
        case failed(String)
    }

    private(set) var askState: AskState = .idle
    private(set) var lastQuestion = ""
    /// 모델이 질문을 어떻게 읽었는지. 디자인의 "해석된 조건"에 해당하며,
    /// **답변보다 먼저 보여 준다** — 잘못 읽었으면 사용자가 답을 읽기 전에 알아채야 한다.
    private(set) var lastIntent: QuestionIntent?
    /// 뽑아낸 이름을 실제 선수로 푼 결과. 동명이인이 있으므로 후보를 모두 남긴다.
    private(set) var resolved: [(name: String, players: [Player])] = []

    /// 지금 고른 AI 제공자. 설정의 AI 탭에서 바꾼다.
    private(set) var provider = AIProvider.selected()

    /// **쓸 때마다 만든다.** 값 몇 개짜리 구조체라 싸고, 제공자를 바꾼 뒤에 옛 것을 붙잡고
    /// 보내는 일이 생기지 않는다.
    var advisor: RemoteAdvisor { RemoteAdvisor(provider: provider) }

    /// 키가 있는가. **저장된 값이지 매번 세는 값이 아니다.** 헤더와 대시보드 본문에서
    /// 읽는 것이라 계산 프로퍼티로 두면 그릴 때마다 파일을 열게 되고, 그러고도 설정에서
    /// 키가 바뀐 것을 관찰이 알아채지 못해 화면이 그대로 남는다.
    private(set) var advisorAvailable = AIProvider.selected().key.find() != nil

    /// 설정에서 키를 넣거나 지운 뒤에 부른다.
    func refreshAdvisorKey() { advisorAvailable = advisor.isAvailable }

    /// 제공자를 바꾼다. 파일에 남기므로 CLI(`fmscout --ask`)도 같은 것을 쓴다.
    func selectProvider(_ next: AIProvider) throws {
        try AIProvider.select(next)
        provider = next
        aiConsented = UserDefaults.standard.bool(forKey: AppModel.consentKey(next))
        refreshAdvisorKey()
    }

    /// 스쿼드 내용을 밖으로 내보내도 된다고 사람이 말했는가.
    ///
    /// **키를 넣은 것만으로는 부족하다.** 키는 `GEMINI_API_KEY`·`XAI_API_KEY` 환경변수로도
    /// 잡히는데, 그러면 설정의 AI 화면을 한 번도 안 본 사람에게도 대시보드의 질문 칩이 살아
    /// 있다. 그 사람은 칩을 누르는 순간 자기 스쿼드가 밖으로 나간다는 것을 모른다.
    ///
    /// 한 번만 묻는다. 되돌릴 수 있는 조작이라 매번 묻는 것은 방해일 뿐이고,
    /// 알아야 할 것은 처음 한 번에 다 말한다. 다만 **보내는 곳마다 따로 묻는다** —
    /// Google에 보내도 된다고 한 사람이 xAI에도 그러라고 한 것은 아니다.
    private(set) var aiConsented: Bool =
        UserDefaults.standard.bool(forKey: AppModel.consentKey(.selected()))

    func grantAIConsent() {
        aiConsented = true
        UserDefaults.standard.set(true, forKey: AppModel.consentKey(provider))
    }

    /// Gemini 쪽 이름은 제공자를 고를 수 있기 전 그대로다. 이미 동의한 사람에게 다시 묻지 않는다.
    nonisolated private static func consentKey(_ provider: AIProvider) -> String {
        provider == .gemini ? "aiConsented" : "aiConsented.\(provider.rawValue)"
    }

    func ask(_ question: String) async {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, let snapshot, let plan else { return }
        lastQuestion = q
        lastIntent = nil
        resolved = []
        askState = .thinking

        do {
            let context = AdvisorContext.brief(snapshot: snapshot, plan: plan, tactic: tactic,
                                               currency: currency, question: q)
            // 질문 하나에 요청 하나. 나눠 부르면 무료 한도가 그대로 절반이 된다.
            let answer = try await advisor.ask(context: context, question: q)
            lastIntent = answer.intent
            resolved = answer.intent.players.map { ($0, snapshot.find(name: $0, limit: 4)) }

            // 없는 데이터·범위 밖이면 모델이 답을 쓰지 않는다. 문구는 앱이 정한다.
            if answer.text.isEmpty {
                // **이 문구는 한때 사실이었다.** 프로브가 시즌 기록을 싣기 시작한 뒤로
                // 경기 기록도 평점도 재정도 앱이 읽는데, 안내만 옛날에 머물러 있었다.
                askState = .answered(answer.intent.kind == .unsupported
                    ? "스카우트 진행률과 경기 중 상황(패스맵 등)은 못 읽음. "
                        + "능력치·시즌 기록·계약·전술·재정은 답할 수 있음."
                    : "선수단에 대한 질문만 답할 수 있음.")
                return
            }
            askState = .answered(answer.text)
        } catch is CancellationError {
            // 조언자가 다시 물어보는 사이에 취소될 수 있다(킷의 `sendRetrying`).
            // 취소는 실패가 아니므로 Swift 런타임 문구를 답변 자리에 눕히지 않는다.
            askState = .idle
        } catch {
            askState = .failed(error.localizedDescription)
        }
    }

    func clearAnswer() {
        askState = .idle
        lastIntent = nil
        resolved = []
        lastQuestion = ""
    }

    // ── 파생 ────────────────────────────────────────────────────────────────

    var plan: TransferPlan? {
        guard let snapshot else { return nil }
        if let cached = cachedPlan, cachedPlanDate == snapshot.date { return cached }
        let p = TransferPlan(snapshot: snapshot, tactic: tactic)
        cachedPlan = p
        cachedPlanDate = snapshot.date
        return p
    }
    /// 파생값 보관함은 **관찰에서 뺀다.**
    ///
    /// `plan` 같은 계산 프로퍼티는 화면이 그리는 도중에 이 칸을 읽고, 비어 있으면 그 자리에서
    /// 채운다. 이 칸이 관찰되면 그 쓰기가 곧 "바뀌었다"는 신호라, SwiftUI가 방금 그리던
    /// 화면을 무효로 만들고 한 번 더 그린다 — 값은 같은데 패스만 한 번 더 도는 것이다.
    /// 여기 담기는 것은 전부 스냅샷에서 나오고, 스냅샷이 바뀌면 그쪽이 이미 신호를 낸다.
    /// 같은 이유로 작업 핸들·세대 카운터 같은 배관도 함께 뺐다.
    @ObservationIgnored private var cachedPlan: TransferPlan?
    @ObservationIgnored private var cachedPlanDate: FMDate??

    var analysis: SquadAnalysis? {
        guard let snapshot, let plan else { return nil }
        if let cached = cachedAnalysis, cachedAnalysisDate == snapshot.date { return cached }
        let a = SquadAnalysis(snapshot: snapshot, scope: plan.scope, tactic: tactic)
        cachedAnalysis = a
        cachedAnalysisDate = snapshot.date
        return a
    }
    @ObservationIgnored private var cachedAnalysis: SquadAnalysis?
    @ObservationIgnored private var cachedAnalysisDate: FMDate??

    var registration: SquadRegistration? { plan?.registration }

    /// 구단의 아래 팀들 — 리저브와 나이대 팀.
    ///
    /// 전술과 무관하다. 유스는 자리가 굳지 않아 최적 역할로 재므로, 전술을 바꿔도 이 값은
    /// 그대로다 — 그래서 전술 캐시를 버릴 때 이것까지 버리지 않는다.
    var academySides: [AcademySide] {
        guard let snapshot else { return [] }
        if let cached = cachedAcademy, cachedAcademyDate == snapshot.date { return cached }
        let sides = snapshot.academySides
        cachedAcademy = sides
        cachedAcademyDate = snapshot.date
        return sides
    }
    @ObservationIgnored private var cachedAcademy: [AcademySide]?
    @ObservationIgnored private var cachedAcademyDate: FMDate??

    /// 나이·커리어 곡선. 스냅샷 전체를 훑어 만들므로 한 번만 만들어 돌려 쓴다.
    var curves: (growth: DevelopmentCurve, aging: AgeCurve, careers: CareerCurve)? {
        guard let snapshot else { return nil }
        if let cached = cachedCurves, cachedCurvesDate == snapshot.date { return cached }
        let c = (growth: DevelopmentCurve(players: snapshot.players),
                 aging: AgeCurve(players: snapshot.players, today: snapshot.date),
                 careers: CareerCurve(players: snapshot.players, today: snapshot.date))
        cachedCurves = c
        cachedCurvesDate = snapshot.date
        return c
    }
    @ObservationIgnored private var cachedCurves: (growth: DevelopmentCurve, aging: AgeCurve, careers: CareerCurve)?
    @ObservationIgnored private var cachedCurvesDate: FMDate??

    /// 계약이 걸린 선수들의 순서. 이적 계획의 딱지와 달리 **무엇을 먼저 할지**를 말한다.
    var renewals: Renewals? {
        guard let snapshot, let plan else { return nil }
        if let cached = cachedRenewals, cachedRenewalsDate == snapshot.date { return cached }
        let r = Renewals(snapshot: snapshot, plan: plan)
        cachedRenewals = r
        cachedRenewalsDate = snapshot.date
        return r
    }
    @ObservationIgnored private var cachedRenewals: Renewals?
    @ObservationIgnored private var cachedRenewalsDate: FMDate??

    /// 3년 뒤 비는 자리. 지금 약한 자리(=이적 계획)와는 다른 질문이라 따로 낸다.
    var succession: Succession? {
        guard let snapshot else { return nil }
        if let cached = cachedSuccession, cachedSuccessionDate == snapshot.date { return cached }
        let s = Succession(snapshot: snapshot, tactic: tactic)
        cachedSuccession = s
        cachedSuccessionDate = snapshot.date
        return s
    }
    @ObservationIgnored private var cachedSuccession: Succession?
    @ObservationIgnored private var cachedSuccessionDate: FMDate??

    /// 약한 자리마다, **이름값 밖에서** 찾은 후보들.
    ///
    /// 영입 후보는 개선 폭으로 줄을 세운다. 그러면 맨 위는 늘 아는 이름이다.
    /// 실측: 왼쪽 윙백 후보 다섯은 전부 이적 예산의 204~416%였고, 이 세이브에서 CA 150 이상
    /// 255명 중 예산 안에 드는 선수는 17명(6.7%)뿐이다 — 아는 이름일수록 살 수 없다.
    /// 이 목록은 그 반대편을 본다: 세계 명성 상위 10% 밖에서, 오늘 낫거나 몇 해 뒤에 나을 사람.
    /// 값을 매기는 방식은 같고 보는 곳만 다르므로, 둘을 한 줄에 섞지 않고 따로 낸다.
    var lesserKnown: [(position: Position, targets: [TransferPlan.Target])] {
        guard let snapshot else { return [] }
        if let cached = cachedLesserKnown, cachedLesserKnownDate == snapshot.date { return cached }
        let cutoff = snapshot.knownReputationCutoff
        let found = (analysis?.concerns.prefix(3) ?? []).compactMap { report -> (Position, [TransferPlan.Target])? in
            let targets = snapshot.candidates(for: report.position, limit: 3,
                                              maxWorldReputation: cutoff, includeFuture: true)
            return targets.isEmpty ? nil : (report.position, targets)
        }
        cachedLesserKnown = found
        cachedLesserKnownDate = snapshot.date
        return found
    }
    @ObservationIgnored private var cachedLesserKnown: [(position: Position, targets: [TransferPlan.Target])]?
    @ObservationIgnored private var cachedLesserKnownDate: FMDate??

    /// 약한 자리마다, **계약이 1년 안에 끝나는** 후보들.
    ///
    /// 이 세이브의 이적 예산으로 살 수 있는 CA 160 이상 선수는 둘뿐이다. 돈으로 주전을
    /// 올리는 길이 사실상 닫혀 있다는 뜻이고, 그러면 값이 내려가는 계약 만료가 상단 영입이
    /// 열리는 몇 안 되는 통로가 된다. 사용자가 찾아볼 생각을 못 하는 종류의 사실이라
    /// 화면이 먼저 말한다.
    ///
    /// 만료일을 모르는 선수는 빠진다 — 모르는 것을 "얼마 안 남았다"로 셈하지 않는다.
    var expiringTargets: [(position: Position, targets: [TransferPlan.Target])] {
        guard let snapshot else { return [] }
        if let cached = cachedExpiring, cachedExpiringDate == snapshot.date { return cached }
        let found = (analysis?.concerns.prefix(3) ?? []).compactMap { report -> (Position, [TransferPlan.Target])? in
            let targets = snapshot.candidates(for: report.position, limit: 25)
                .filter { ($0.monthsLeftOnContract ?? .max) <= 12 }
                .prefix(3)
            return targets.isEmpty ? nil : (report.position, Array(targets))
        }
        cachedExpiring = found
        cachedExpiringDate = snapshot.date
        return found
    }
    @ObservationIgnored private var cachedExpiring: [(position: Position, targets: [TransferPlan.Target])]?
    @ObservationIgnored private var cachedExpiringDate: FMDate??

    /// 약한 자리마다, **보유 구단이 이적·임대 명단에 올려 둔** 후보들.
    ///
    /// 명단에 오른 선수는 이 세이브에 3,318명이라 그대로는 소음이다. 반대로 우리가 이미
    /// 추려 둔 영입 후보 안에서 찾으면 거의 걸리지 않는다 — 후보가 예순 명인데 명단에
    /// 오른 선수는 전체의 0.6%다. 그래서 **자리에서 출발해** 명단에 오른 선수만 다시 판다.
    /// 값이 내려가 있고 대화가 시작돼 있는 선수들이라, 같은 점수여도 실제로 살 수 있다.
    var listedUpgrades: [TransferPlan.Target] {
        guard let snapshot else { return [] }
        if let cached = cachedListed, cachedListedDate == snapshot.date { return cached }
        let found = (analysis?.concerns.prefix(3) ?? []).flatMap {
            snapshot.candidates(for: $0.position, limit: 3, listedOnly: true)
        }
        cachedListed = found
        cachedListedDate = snapshot.date
        return found
    }
    @ObservationIgnored private var cachedListed: [TransferPlan.Target]?
    @ObservationIgnored private var cachedListedDate: FMDate??

    /// 구단 재정. FMProbe 1.28 이전 덤프에는 없으므로 옵셔널이고, 없을 때 화면은
    /// 0을 그리는 대신 그 칸을 통째로 뺀다.
    var budget: Budget? { snapshot.flatMap(Budget.init(snapshot:)) }

    // ── 표시 통화 ────────────────────────────────────────────────────────────
    // 게임은 통화 설정과 무관하게 모든 금액을 파운드로 저장한다. 그래서 이 설정은
    // 계산에 전혀 관여하지 않고 화면에만 영향을 준다. 환율은 프리게임 에디터에서
    // 바꿀 수 있는 DB 값이라 세이브마다 다를 수 있고, 그래서 상수가 아니라 설정이다.

    var currencyCode: String = UserDefaults.standard.string(forKey: "currency")
        ?? Currency.won.code {
        didSet { UserDefaults.standard.set(currencyCode, forKey: "currency") }
    }

    var currency: Currency { Currency.all.first { $0.code == currencyCode } ?? .won }

    func money(_ pounds: Int) -> String { Money.short(pounds, in: currency) }
    func wage(_ pounds: Int) -> String { Money.weekly(pounds, in: currency) }

    /// 유럽 대회 A리스트는 국내 등록과 별개 명단이라 따로 낸다.
    var continentalRegistration: SquadRegistration? {
        guard let snapshot, let today = snapshot.date,
              RegistrationRules.europeanLeagues.contains(snapshot.me.league) else { return nil }
        return SquadRegistration(squad: snapshot.squad,
                                 rules: .uefaChampionsLeague, on: today)
    }

    // ── 읽기 ────────────────────────────────────────────────────────────────

    /// 게임에서 **새로** 읽어 온다. 파일을 다시 읽는 `refresh()` 와 다르다 —
    /// 이쪽은 실행 중인 게임에 덤프를 요청한다.
    func readFromGame() async {
        guard !isReadingFromGame else { return }
        isReadingFromGame = true
        loadError = nil
        defer { isReadingFromGame = false }
        do {
            _ = try await probe.requestDump(isGameRunning: { [gameIsRunning] in gameIsRunning })
            // 다 읽을 때까지 기다린다 — 여기서 놓아 버리면 버튼이 먼저 살아나고,
            // 사용자는 아직 옛 스냅샷인 화면을 새것으로 읽는다.
            await reload()
        } catch is CancellationError {
            // **취소는 실패가 아니다.** 사용자가 그만뒀거나 다음 읽기가 이걸 밀어낸 것이고,
            // 그때 화면에 빨간 줄이 남으면 고장으로 읽힌다. 아무 말도 하지 않는다.
        } catch {
            loadError = (error as? ProbeBridge.Failure)?.description ?? error.localizedDescription
        }
    }

    private(set) var isReadingFromGame = false

    /// 보관본을 다시 읽는다. **읽기는 메인 스레드에서 하지 않는다.**
    ///
    /// 40MB짜리 JSON 하나를 푸는 데 7초가 걸린다. 예전에는 그 일을 메인 스레드에서 했고,
    /// 그동안 창은 통째로 멎어 있었다 — 앱을 켜면 몇 초 동안 아무것도 눌리지 않았다.
    func refresh() { Task { await reload() } }

    @ObservationIgnored private var reloading: Task<Void, Never>?

    func reload() async {
        reloading?.cancel()
        let task = Task { @MainActor in await self.performReload() }
        reloading = task
        await task.value
    }

    private func performReload() async {
        isLoading = true
        // `defer` 로 끄지 않는다. 읽는 도중에 다시 읽기를 시작하면 이쪽은 취소되는데,
        // 그때 끄면 아직 읽고 있는 새 작업의 표시까지 같이 꺼진다.
        defer { if !Task.isCancelled { isLoading = false } }
        loadError = nil

        let store = self.store
        // 보관·목록·해제·디코드는 전부 디스크와 CPU 일이고 앱 상태를 건드리지 않는다.
        let read = await Task.detached(priority: .userInitiated) { () -> Read in
            // 덤프가 있으면 먼저 보관한다 — 지나간 인게임 날짜는 다시 읽을 수 없다.
            let dump = DumpLoader.defaultURL
            // **보관 결과를 버리지 않는다.** 예전에는 `_ =` 로 흘려보냈다. 그래서 덤프는
            // 멀쩡히 새로 떴는데 인게임 날짜를 못 읽어 보관되지 않으면, 화면이 옛 스냅샷
            // 그대로인 채 아무 말도 하지 않았다 — 사용자에게는 "덤프가 안 된다"로 보인다.
            // 실제로 그 일이 있었다(FindGameDate 가 달력 두 슬롯이 같으면 0을 내던 시절).
            var archiveNote: String?
            if FileManager.default.fileExists(atPath: dump.path) {
                switch try? store.archive(dumpAt: dump) {
                case .undatable:
                    archiveNote = "새로 읽었지만 인게임 날짜를 못 찾아 보관되지 않음. "
                        + "화면은 마지막 스냅샷 그대로."
                default: break
                }
            }
            let refs = store.all()

            // 시즌 아카이브를 함께 갱신한다. **여기서 안 하면 시즌이 지나간 뒤에는
            // 손쓸 수 없다** — 그때 남는 것은 이미 상세가 빠진 게임 화면뿐이다.
            // 같은 스냅샷으로는 아무 일도 안 하므로 매번 불러도 된다.
            try? SeasonArchive(store: store).rebuild()

            // 최신 보관본을 본다. 덤프 파일 자체보다 이쪽이 낫다 — 게임이 꺼져 있어도
            // 마지막으로 본 상태를 그대로 이어서 볼 수 있기 때문이다.
            if let latest = refs.last {
                do {
                    return Read(refs: refs, snapshot: try store.load(latest),
                                lastRead: latest.capturedAt, error: archiveNote)
                } catch {
                    return Read(refs: refs, snapshot: nil, lastRead: nil,
                                error: "스냅샷을 열지 못함: \(error.localizedDescription)")
                }
            }
            if FileManager.default.fileExists(atPath: dump.path) {
                do {
                    return Read(refs: refs, snapshot: try DumpLoader.load(from: dump),
                                lastRead: nil, error: nil)
                } catch {
                    return Read(refs: refs, snapshot: nil, lastRead: nil,
                                error: "게임에서 읽어 온 데이터를 열지 못함: \(error.localizedDescription)")
                }
            }
            return Read(refs: refs, snapshot: nil, lastRead: nil,
                        error: "아직 읽어 온 데이터 없음. 게임 켜고 「게임에서 읽기」 누르기.")
        }.value
        guard !Task.isCancelled else { return }

        snapshots = read.refs
        loadError = read.error
        if let fresh = read.snapshot {
            snapshot = fresh
            connection = gameIsRunning ? .live : .offline(lastRead: read.lastRead)
        } else if read.refs.isEmpty {
            connection = .none
        }

        rebuildDerived()
    }

    /// 스냅샷이 바뀌었을 때 다시 세워야 하는 것들.
    ///
    /// 읽어 오는 길과 **예전 스냅샷을 여는 길**이 같은 일을 해야 해서 꺼냈다 — 한쪽만
    /// 손보면 예전 날짜를 열었을 때 계획이나 검색 결과가 옛것으로 남는다.
    private func rebuildDerived() {
        cachedPlan = nil
        cachedAnalysis = nil
        cachedSuccession = nil
        cachedRenewals = nil
        cachedCurves = nil
        cachedLesserKnown = nil
        cachedExpiring = nil
        cachedListed = nil
        searched = nil
        searchHits = []
        loadShortlists()
        tactic = tacticStore.load()
        computeDiff()
        warmUp()
    }

    /// 한 번 읽은 결과. 백그라운드에서 만들어 메인 스레드로 통째로 건넨다.
    private struct Read: Sendable {
        let refs: [SnapshotStore.Ref]
        let snapshot: Snapshot?
        let lastRead: Date?
        let error: String?
    }

    /// 직전 보관본과의 변화.
    ///
    /// 지금 보고 있는 스냅샷은 **다시 읽지 않는다.** 예전에는 최근 두 벌을 둘 다 디스크에서
    /// 새로 풀었는데, 그중 하나는 방금 읽은 바로 그것이라 7초를 그냥 버리는 일이었다.
    private func computeDiff() {
        diff = nil
        guard snapshots.count >= 2, let to = snapshot else { return }
        let store = self.store
        let previous = snapshots[snapshots.count - 2]
        Task { [weak self] in
            let made = await Task.detached(priority: .utility) { () -> SnapshotDiff? in
                guard let from = try? store.load(previous) else { return nil }
                return SnapshotDiff(from: from, to: to)
            }.value
            guard let self, self.snapshot?.date == to.date else { return }
            self.diff = made
        }
    }

    /// 화면을 열기 전에 무거운 파생값을 미리 만들어 둔다.
    ///
    /// 이적 계획·자리 진단·기준선은 스냅샷만 있으면 계산할 수 있고, 한 번 만들면 스냅샷이
    /// 바뀔 때까지 그대로다. 사용자가 탭을 누른 **뒤에** 만들면 그 시간만큼 화면이 멎으므로,
    /// 읽어 오자마자 뒤에서 만들어 둔다. 이 계산은 스냅샷 안의 공용 보관함도 함께 채워서,
    /// 뒤이어 오는 다른 화면들도 같이 빨라진다.
    private func warmUp() {
        guard let snapshot else { return }
        let tactic = self.tactic
        let key = tactic?.scoringKey
        // 역할을 연달아 바꾸면 여기가 그만큼 불린다. 지난 예열은 이미 답이 아니므로 접는다 —
        // 놓아 두면 쓰이지도 않을 계획을 여러 벌 동시에 만들며 코어를 나눠 쓴다.
        warmTask?.cancel()
        warmTask = Task { [weak self] in
            // **계획만 데우면 반만 데운 것이다.** 이적 계획 화면은 계획 말고도 셋을 더 읽고
            // (덜 알려진 후보 · 계약 임박 · 이적 명단), 그 셋은 자리마다 6만 명을 다시 훑는다.
            // 릴리스로 재어 44 + 50 + 36 ms — 첫 진입에 그만큼 메인 스레드가 멎었다.
            // 어차피 계획을 만드는 김에 같은 자리에서 함께 만든다. 재료가 이미 데워져 있어
            // 셋을 더 만드는 값이 싸다.
            let made = await Task.detached(priority: .utility) { () -> Warm in
                let plan = TransferPlan(snapshot: snapshot, tactic: tactic)
                let analysis = SquadAnalysis(snapshot: snapshot, scope: plan.scope, tactic: tactic)
                let weak3 = Array(analysis.concerns.prefix(3))
                let cutoff = snapshot.knownReputationCutoff
                return Warm(
                    plan: plan,
                    analysis: analysis,
                    lesserKnown: weak3.compactMap { r in
                        let t = snapshot.candidates(for: r.position, limit: 3,
                                                    maxWorldReputation: cutoff, includeFuture: true)
                        return t.isEmpty ? nil : (r.position, t)
                    },
                    expiring: weak3.compactMap { r in
                        let t = snapshot.candidates(for: r.position, limit: 25)
                            .filter { ($0.monthsLeftOnContract ?? .max) <= 12 }.prefix(3)
                        return t.isEmpty ? nil : (r.position, Array(t))
                    },
                    listed: weak3.flatMap {
                        snapshot.candidates(for: $0.position, limit: 3, listedOnly: true)
                    })
            }.value
            // 그 사이에 스냅샷이나 전술이 바뀌었으면 이 답은 이미 답이 아니다.
            guard let self, self.snapshot?.date == snapshot.date,
                  self.tactic?.scoringKey == key, self.cachedPlan == nil else { return }
            self.cachedPlan = made.plan;             self.cachedPlanDate = snapshot.date
            self.cachedAnalysis = made.analysis;     self.cachedAnalysisDate = snapshot.date
            self.cachedLesserKnown = made.lesserKnown; self.cachedLesserKnownDate = snapshot.date
            self.cachedExpiring = made.expiring;     self.cachedExpiringDate = snapshot.date
            self.cachedListed = made.listed;         self.cachedListedDate = snapshot.date
        }
    }

    /// 예열 한 번에 나오는 것들. 메인 스레드로 통째로 건넨다 —
    /// 다섯 번 건너가면 그 사이에 화면이 반쯤 데워진 상태를 본다.
    private struct Warm: Sendable {
        let plan: TransferPlan
        let analysis: SquadAnalysis
        let lesserKnown: [(position: Position, targets: [TransferPlan.Target])]
        let expiring: [(position: Position, targets: [TransferPlan.Target])]
        let listed: [TransferPlan.Target]
    }

    @ObservationIgnored private var warmTask: Task<Void, Never>?

    // ── 게임이 켜지고 꺼지는 것을 지켜본다 ──────────────────────────────────

    /// 게임이 뜨고 지는 것에 맞춰 연결 표시를 스스로 고친다.
    ///
    /// **읽어 오지는 않는다.** 게임이 막 떴을 때는 아직 세이브를 안 불렀을 때라 읽어 봐야
    /// 나올 것이 없다. 스냅샷은 보스가 누를 때 뜬다.
    // ── 선수 사진 ───────────────────────────────────────────────────────────

    /// FM 그래픽 폴더. 팩을 외장 디스크에 두는 사람이 많아 기본값이 안 맞을 수 있다.
    var graphicsFolder: String = UserDefaults.standard.string(forKey: "graphicsFolder")
        ?? (NSHomeDirectory() + "/Documents/Sports Interactive/Football Manager 2026/graphics") {
        didSet {
            UserDefaults.standard.set(graphicsFolder, forKey: "graphicsFolder")
            loadPortraits()
        }
    }

    /// 팩의 이름 규칙. 없으면 사진 대신 이름 첫 글자를 그린다.
    private(set) var portraits: PortraitPacks?

    /// **메인 스레드에서 하지 않는다.** 팩이 외장 디스크에 있으면 폴더를 훑는 데
    /// 1초 남짓 걸리고, 그동안 창이 멎으면 켜자마자 멈춘 것처럼 보인다.
    func loadPortraits() {
        let folder = URL(fileURLWithPath: graphicsFolder)
        Task.detached(priority: .utility) { [weak self] in
            let faces = PortraitPacks(graphicsFolder: folder)
            let logos = EmblemPacks(graphicsFolder: folder)
            await MainActor.run {
                self?.portraits = faces
                self?.emblems = logos
            }
        }
    }

    /// 구단 엠블럼 팩. 얼굴 팩과 같은 폴더를 훑지만 **규칙이 다르다** —
    /// 엠블럼 팩은 `config.xml` 없이 파일 이름만으로 되는 것이 흔하다.
    private(set) var emblems: EmblemPacks?

    /// 이 선수의 사진 파일. 팩이 없거나 그 선수 사진이 없으면 `nil`.
    func portrait(for player: Player) -> URL? { portraits?.url(for: player.id) }

    /// 이 선수 구단의 엠블럼. **구단 번호를 모르면(1.41 이전 덤프) `nil`이다** —
    /// 이름으로 찾지 않는다. 같은 이름의 구단이 여러 나라에 있고 표기도 언어를 탄다.
    func emblem(for player: Player) -> URL? {
        player.clubUid.flatMap { emblems?.url(for: $0) }
    }

    /// 인게임 날짜가 바뀌면 스스로 다시 읽을지. 끄면 예전처럼 버튼을 눌러야 한다.
    var autoRefresh: Bool = UserDefaults.standard.object(forKey: "autoRefresh") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoRefresh, forKey: "autoRefresh") }
    }

    var waitForGame: Bool = UserDefaults.standard.object(forKey: "waitForGame") as? Bool ?? true {
        didSet { UserDefaults.standard.set(waitForGame, forKey: "waitForGame") }
    }

    // ── 밝게 · 어둡게 ──────────────────────────────────────────────────────

    /// 기본은 시스템을 따르는 것이다. 골라 두면 그것이 이긴다.
    ///
    /// 폐기된 셸 토글(`1a`/`1b`)과는 성격이 다르다. 저쪽은 화면 배치가 두 벌이라 한쪽만
    /// 손보다 다른 쪽이 죽었지만, 여기서 갈라지는 것은 `Tokens.swift`의 색 한 쌍뿐이고
    /// 화면 코드에는 분기가 없다. 유지할 두 번째 화면이 생기지 않는다.
    var appearance: Appearance = .saved {
        didSet {
            Appearance.saved = appearance
            appearance.apply()
        }
    }

    @ObservationIgnored private var launchObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var quitObserver: (any NSObjectProtocol)?

    /// 폴링하지 않는다. 예전에는 5초마다 덤프 파일의 수정 시각을 봤는데, 그 파일은 임시
    /// 파일에 쓰고 이름을 바꾸는 방식이 아니라 **15초 동안 제자리에서 조금씩 써진다**.
    /// 그래서 쓰는 도중에 걸려 잘린 JSON을 파싱하려 들었다. FMProbe의 완료 신호는 로그의
    /// `done. total` 이고, 그건 `readFromGame()` 이 이미 기다린다.
    func startWatching() {
        #if canImport(AppKit)
        guard launchObserver == nil else { return }
        let center = NSWorkspace.shared.notificationCenter
        launchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil, queue: .main) { [weak self] note in
                guard Self.isTheGame(note) else { return }
                Task { @MainActor in self?.gameAppeared(true) }
            }
        quitObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil, queue: .main) { [weak self] note in
                guard Self.isTheGame(note) else { return }
                Task { @MainActor in self?.gameAppeared(false) }
            }
        #endif
    }

    #if canImport(AppKit)
    private nonisolated static func isTheGame(_ note: Notification) -> Bool {
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        return (app?.localizedName ?? "").localizedCaseInsensitiveContains("Football Manager")
    }
    #endif

    // ── 날짜가 바뀌면 알아서 다시 읽기 ──────────────────────────────────────

    @ObservationIgnored private var dateWatch: Task<Void, Never>?

    /// 인게임 날짜가 바뀌면 스스로 다시 읽는다. 버튼을 누를 일이 없어진다.
    ///
    /// **날짜만 본다.** 전체 덤프는 96MB에 5초가 걸리므로 주기적으로 뜰 수 없지만,
    /// 프로브가 적어 둔 날짜 하나를 읽는 것은 사실상 공짜다. 무거운 일은 값이
    /// 바뀌었을 때만 한다.
    ///
    /// **창이 앞에 있을 때만 뜬다.** 사용자가 FM 을 하는 동안 뒤에서 5초짜리 덤프를
    /// 시작하면 그쪽이 끊긴다. 남의 도구도 같은 선택을 했다("창 전환 시 자동 새로고침").
    ///
    /// **경기 중에는 어차피 바뀔 것이 없다.** 선수 레코드는 경기가 끝나야 갱신되므로
    /// (FMProbe `OFFSETS-mac.md` 참고), 날짜가 넘어가는 순간이 곧 새로 읽을 순간이다.
    func startAutoRefresh() {
        guard dateWatch == nil else { return }
        dateWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                await self?.refreshIfDayChanged()
            }
        }
    }

    private func refreshIfDayChanged() async {
        guard autoRefresh, !isReadingFromGame, gameIsRunning else { return }
        #if canImport(AppKit)
        guard NSApplication.shared.isActive else { return }
        #endif
        guard let live = probe.gameDate(), let have = snapshot?.date, live != have else { return }
        await readFromGame()
    }

    private func gameAppeared(_ running: Bool) {
        guard waitForGame, snapshot != nil else { return }
        connection = running ? .live : .offline(lastRead: snapshots.last?.capturedAt)
    }

    // ── 스냅샷 관리 ─────────────────────────────────────────────────────────

    /// 보관된 스냅샷 전부의 크기.
    var snapshotByteCount: Int { snapshots.reduce(0) { $0 + $1.byteCount } }

    /// 이 스냅샷 하나만 지운다.
    ///
    /// **전부 지우기밖에 없었다.** 여덟 벌이 쌓이고 크기까지 보여 주면서 한 벌을 덜어낼
    /// 방법이 없으면, 정리하려는 사람에게 남는 선택은 전부 버리는 것뿐이다.
    func deleteSnapshot(_ ref: SnapshotStore.Ref) {
        try? store.remove(ref)
        refresh()
    }

    /// 이 스냅샷을 연다. 지나간 인게임 날짜를 다시 보는 유일한 길이다.
    ///
    /// 목록에 여덟 벌이 있는데 늘 마지막 것만 열렸다 — 행이 눌리지도 않았다.
    func openSnapshot(_ ref: SnapshotStore.Ref) {
        guard ref.date != snapshot?.date else { return }
        let store = self.store
        isLoading = true
        Task { [weak self] in
            let opened = await Task.detached(priority: .userInitiated) {
                try? store.load(ref)
            }.value
            guard let self else { return }
            self.isLoading = false
            guard let opened else {
                self.loadError = "그 스냅샷을 열지 못함."
                return
            }
            self.snapshot = opened
            self.loadError = nil
            self.rebuildDerived()
        }
    }

    /// 보관본을 전부 지운다. 되돌릴 수 없다 — 지나간 인게임 날짜는 다시 읽을 수 없다.
    func deleteAllSnapshots() {
        for ref in snapshots { try? store.remove(ref) }
        refresh()
    }

    /// FM이 돌고 있는지. 프로세스 목록을 직접 보는 대신 실행 중인 앱을 확인한다 —
    /// BepInEx 섀도 번들로 띄우든 Steam으로 띄우든 같은 번들 이름으로 잡힌다.
    var gameIsRunning: Bool {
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
