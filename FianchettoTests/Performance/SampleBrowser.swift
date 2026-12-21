import Foundation
import Synchronization
import Testing
@testable import Fianchetto

/// 디코딩된 revision과 연 저장소 위치의 기록.
final class DecodeLog: Sendable {
    private let state = Mutex((decoded: Set<UUID>(), urls: [URL]()))

    var decoded: Set<UUID> { state.withLock { $0.decoded } }
    var openedStoreURLs: [URL] { state.withLock { $0.urls } }

    func recordDecode(_ id: UUID) { state.withLock { _ = $0.decoded.insert(id) } }
    func recordOpen(_ url: URL) { state.withLock { $0.urls.append(url) } }
    func resetDecoded() { state.withLock { $0.decoded = [] } }
}

/// 검증 데이터 복제본 위의 실제 화면 모델(W26). 앱 조립(AppComposition.makeModel)과 같은 서비스를 쓰고,
/// 어떤 revision이 디코딩됐는지와 어느 저장소를 열었는지를 모은다.
@MainActor
struct SampleBrowser {
    /// 이력 날짜 구역의 '오늘': 순번 1,000의 기록 시각 뒤 하루.
    static let defaultNow = SampleData.baseDate.addingTimeInterval(3_600 * 999 + 86_400)

    let sample: SampleStore
    let model: BoardBrowserModel
    let lastBoard: InMemoryLastBoard
    private let log = DecodeLog()

    /// start()는 부르지 않는다.
    init(sample: SampleStore, lastBoardID: UUID?, now: Date = SampleBrowser.defaultNow) {
        self.sample = sample
        let lastBoard = InMemoryLastBoard(lastBoardID)
        self.lastBoard = lastBoard
        let log = self.log
        let clock = TestClock(startingAt: now), ids = TestIDs(startingAt: 26_000_001)
        let bookmarks = ScriptedBookmarkSystem()
        let events = AccessEvents()
        let launcher = RecordingLauncher(events: events)
        model = BoardBrowserModel(dependencies: .init(
            storeURL: sample.storeURL,
            openStore: { url throws(StoreOpenError) in
                log.recordOpen(url)
                let store = ProjectStore(container: try StoreOpener.open(at: url), onSnapshotDecode: { log.recordDecode($0) })
                let service = ConfigurationService(store: store, now: { clock.now() }, makeID: { ids.make() })
                let adapter = BookmarkAdapter(system: bookmarks)
                let links = LinkStatusService(store: store, bookmarks: adapter)
                let attachments = StoreOpener.attachmentsDirectory(forStoreAt: url)
                return OpenedStore(
                    store: store, service: service,
                    linking: LinkingService(bookmarks: adapter, configuration: service),
                    replacement: TargetReplacementService(bookmarks: adapter, configuration: service),
                    lifecycle: ProjectLifecycleService(store: store, now: { clock.now() }),
                    opening: TargetOpeningService(
                        store: store, links: links, launcher: launcher, accessScope: { _ in RecordedScope(events: events) }
                    ),
                    links: links,
                    export: BoardExportService(
                        store: store, files: FoundationExportFileSystem(), attachmentsDirectory: attachments,
                        now: { clock.now() }, makeID: { ids.make() }
                    ),
                    importing: BoardImportService(
                        store: store, files: FoundationImportFileSystem(), attachmentsDirectory: attachments,
                        now: { clock.now() }, makeID: { ids.make() }
                    )
                )
            },
            lastBoard: lastBoard,
            revealInFinder: { _ in },
            quit: {},
            pickTargets: { nil },
            pickReplacement: { _ in nil },
            now: { now },
            locale: Locale(identifier: "ko_KR")
        ))
    }

    /// 검증 데이터 복제본을 만들어 앱을 시작한다. 끝나면 cleanUp()으로 복제본을 지운다.
    static func started(lastBoardSelected: Bool = true, seed: UInt64 = SampleData.defaultSeed) async throws -> SampleBrowser {
        let sample = try await SampleStore.clone(seed: seed)
        let browser = SampleBrowser(sample: sample, lastBoardID: lastBoardSelected ? sample.selectedProjectID : nil)
        await browser.model.start()
        return browser
    }

    func cleanUp() {
        try? FileManager.default.removeItem(at: sample.directory)
    }

    var decoded: Set<UUID> { log.decoded }
    var openedStoreURLs: [URL] { log.openedStoreURLs }
    func resetDecoded() { log.resetDecoded() }

    var store: ProjectStore {
        get throws { try #require(model.openedStore?.store) }
    }

    /// 디코딩된 것 가운데 선택 프로젝트의 revision 순번.
    func selectedSequences() async throws -> Set<Int> {
        var sequences: Set<Int> = []
        for id in decoded {
            let summary = try #require(try await store.revisionSummary(id))
            if summary.projectID == sample.selectedProjectID { sequences.insert(summary.sequence) }
        }
        return sequences
    }

    /// 디코딩된 것 가운데 다른 프로젝트의 revision.
    func otherDecoded() async throws -> Set<UUID> {
        var others: Set<UUID> = []
        for id in decoded {
            let summary = try #require(try await store.revisionSummary(id))
            if summary.projectID != sample.selectedProjectID { others.insert(id) }
        }
        return others
    }

    func revisionID(_ sequence: Int) throws -> UUID {
        try #require(sample.revisionIDs[sequence])
    }

    func recordedAt(_ sequence: Int) -> Date {
        SampleData.baseDate.addingTimeInterval(3_600 * Double(sequence - 1))
    }

    /// 이력 탭을 열고 그 순번의 기록을 날짜로 찾아 과거 구성으로 본다.
    func showPast(_ sequence: Int) async throws {
        if model.inspectorTab != .history { await model.toggleHistory() }
        await model.history.lookUp(recordedAt(sequence))
        #expect(model.history.selectedRevisionID == (try revisionID(sequence)))
        #expect(model.isViewingPast)
    }
}
