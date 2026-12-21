import Foundation
import Testing
@testable import Fianchetto

enum MeasurementError: Error, Equatable {
    /// 설치된 Release 앱과 같은 번들 식별자다. 실사용 저장 위치와 같은 곳을 쓰게 되므로 측정하지 않는다.
    case installedBundleIdentifier
    case operationFailed(item: String)
    case incomplete(missing: [String])
}

/// 측정하는 동작 묶음. 실제 동작은 LiveMeasurement가, 실행기 규칙 테스트는 가짜가 준다.
struct MeasurementOperations: Sendable {
    struct Timed: Sendable {
        var item: String
        var subject: String
        /// 반복마다 재기 전에 부른다(재지 않는다).
        var reset: @Sendable () async throws -> Void
        /// 재는 구간.
        var run: @Sendable () async throws -> Void
        /// 재고 난 뒤 동작이 실제로 끝났는지 확인한다(재지 않는다).
        var verify: @Sendable () async throws -> Void
    }

    /// 검증 데이터를 만들고 저장소를 연다.
    var prepare: @Sendable () async throws -> Void
    var timed: [Timed]
    var sizes: @Sendable () async throws -> (databaseBytes: Int, attachmentBytes: Int)
    var revisionCountBeforeSaveLatency: @Sendable () async throws -> Int
    var openedStoreURLs: @Sendable () async -> [URL]
}

/// 자동 측정 실행기(W26). 요청했을 때만 돌고, 시간으로는 실패하지 않으며, 항목이 빠지면 기록을 남기지 않는다.
enum MeasurementRun {
    static let installedBundleIdentifier = "io.github.u-nae.Fianchetto"
    static let requestKey = "FIANCHETTO_MEASURE"
    static let recordFileName = "record.json"

    static func isRequested(_ environment: [String: String]) -> Bool {
        environment[requestKey] == "1"
    }

    /// 요청이 없으면 아무것도 하지 않고 nil. 있으면 output의 이전 기록을 지우고 측정한 뒤 record.json을 쓴다.
    static func run(
        environment: [String: String], bundleIdentifier: String, isDebugBuild: Bool, testabilityEnabled: Bool,
        hardenedRuntimeEnabled: Bool, iterations: Int, seed: UInt64, output: URL, now: Date, osVersion: String, deviceModel: String,
        elapsed: @Sendable (@Sendable () async throws -> Void) async throws -> Duration,
        operations: MeasurementOperations
    ) async throws -> MeasurementRecord? {
        guard isRequested(environment) else { return nil }
        // 어떤 파일도 건드리기 전에 확인한다.
        guard bundleIdentifier != installedBundleIdentifier else { throw MeasurementError.installedBundleIdentifier }
        precondition(iterations >= 5, "each subject is measured at least 5 times")

        let file = output.appending(path: recordFileName)
        if FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }

        var record = MeasurementRecord(conditions: .init(
            scale: SampleData.Scale(), seed: seed,
            buildConfiguration: isDebugBuild ? "Debug" : "Release", notBaseline: isDebugBuild,
            bundleIdentifier: bundleIdentifier, testabilityEnabled: testabilityEnabled,
            hardenedRuntimeEnabled: hardenedRuntimeEnabled,
            osVersion: osVersion, deviceModel: deviceModel, measuredAt: now
        ))

        try await attempt("준비") { try await operations.prepare() }
        record.revisionCountBeforeSaveLatency = try await attempt(MeasurementRecord.saveLatency) {
            try await operations.revisionCountBeforeSaveLatency()
        }
        for timed in operations.timed {
            var samples: [Double] = []
            for _ in 0..<iterations {
                let duration = try await attempt(timed.item) {
                    try await timed.reset()
                    let duration = try await elapsed(timed.run)
                    try await timed.verify()
                    return duration
                }
                samples.append(milliseconds(duration))
            }
            record.timings[timed.item, default: []].append(.init(
                subject: timed.subject, medianMs: median(samples), maxMs: samples.max() ?? 0, count: samples.count
            ))
        }
        let sizes = try await attempt(MeasurementRecord.databaseSize) { try await operations.sizes() }
        record.databaseBytes = sizes.databaseBytes
        record.attachmentBytes = sizes.attachmentBytes
        record.attachmentNote = sizes.attachmentBytes == 0 ? MeasurementRecord.noAttachments : nil

        let missing = record.missingAutomaticItems
        guard missing.isEmpty else { throw MeasurementError.incomplete(missing: missing) }

        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try JSONEncoder.measurement.encode(record).write(to: file, options: .atomic)
        return record
    }

    static func median(_ samples: [Double]) -> Double {
        let sorted = samples.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    static func milliseconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) * 1_000 + Double(duration.components.attoseconds) / 1e15
    }

    /// 동작이 오류로 끝나면 그 항목의 실패로 알린다.
    private static func attempt<T>(_ item: String, _ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch {
            throw MeasurementError.operationFailed(item: item)
        }
    }
}

/// 실제 검증 데이터에서 재는 동작. 읽기 측정은 복제본 하나에서, 저장 지연은 다른 복제본(사본)에서 잰다.
@MainActor
final class LiveMeasurement {
    private struct Unfinished: Error {}

    private let seed: UInt64
    private var read: SampleBrowser?
    private var save: SampleBrowser?
    private var renameCount = 0

    nonisolated init(seed: UInt64) {
        self.seed = seed
    }

    var sampleDirectories: [URL] { [read, save].compactMap { $0?.sample.directory } }
    var readStoreURL: URL? { read?.sample.storeURL }

    func revisionCounts() async throws -> (readStore: Int, saveStore: Int) {
        let read = try browser(read), save = try browser(save)
        return (
            try await read.store.revisionSummaries(projectID: read.sample.selectedProjectID).count,
            try await save.store.revisionSummaries(projectID: save.sample.selectedProjectID).count
        )
    }

    func cleanUp() {
        read?.cleanUp()
        save?.cleanUp()
    }

    nonisolated var operations: MeasurementOperations {
        func timed(
            _ item: String, _ subject: String,
            reset: @escaping @MainActor (LiveMeasurement) async throws -> Void,
            run: @escaping @MainActor (LiveMeasurement) async throws -> Void,
            verify: @escaping @MainActor (LiveMeasurement) async throws -> Void
        ) -> MeasurementOperations.Timed {
            .init(
                item: item, subject: subject,
                reset: { try await reset(self) }, run: { try await run(self) }, verify: { try await verify(self) }
            )
        }
        func past(_ sequence: Int) -> MeasurementOperations.Timed {
            timed(
                MeasurementRecord.pastConfiguration, "순번 \(sequence)",
                reset: { try await $0.showCurrentWithHistory() },
                run: { try await $0.browser($0.read).model.history.select(.revision($0.browser($0.read).revisionID(sequence))) },
                verify: { live in
                    let browser = try live.browser(live.read)
                    try live.require(browser.model.history.selectedRevisionID == browser.revisionID(sequence) && browser.model.isViewingPast)
                }
            )
        }
        func comparison(_ sequence: Int, _ subject: String) -> MeasurementOperations.Timed {
            timed(
                MeasurementRecord.comparison, subject,
                reset: { live in
                    try await live.showCurrentWithHistory()
                    let browser = try live.browser(live.read)
                    await browser.model.history.select(.revision(try browser.revisionID(sequence)))
                    try live.require(browser.model.canCompareWithCurrent)
                },
                run: { await (try $0.browser($0.read)).model.compareWithCurrent() },
                verify: { live in
                    let model = try live.browser(live.read).model
                    try live.require(model.isComparing && model.comparison.diff != nil)
                }
            )
        }
        return MeasurementOperations(
            prepare: { try await self.prepare() },
            timed: [
                timed(
                    MeasurementRecord.boardOpen, "선택 프로젝트",
                    reset: { live in
                        let browser = try live.browser(live.read)
                        await browser.model.select(browser.sample.otherProjectIDs[0])
                        try live.require(browser.model.selectedBoardID == browser.sample.otherProjectIDs[0])
                    },
                    run: { live in
                        let browser = try live.browser(live.read)
                        await browser.model.select(browser.sample.selectedProjectID)
                    },
                    verify: { try $0.requireCurrentShown() }
                ),
                timed(
                    MeasurementRecord.historyFirstPage, "선택 프로젝트",
                    reset: { live in
                        // Board를 다시 골라 이력 목록을 비우고, 이력 탭을 닫아 둔다.
                        let browser = try live.browser(live.read)
                        if browser.model.inspectorTab == .history { await browser.model.toggleHistory() }
                        await browser.model.select(browser.sample.otherProjectIDs[0])
                        await browser.model.select(browser.sample.selectedProjectID)
                        try live.requireCurrentShown()
                        try live.require(browser.model.history.rows.isEmpty)
                    },
                    run: { await (try $0.browser($0.read)).model.toggleHistory() },
                    verify: { live in
                        let history = try live.browser(live.read).model.history
                        try live.require(history.rows.count == HistoryPanelModel.pageSize && history.hasMore)
                    }
                ),
                past(1), past(500), past(999),
                comparison(1, "순번 1과 현재"), comparison(999, "순번 999와 현재"),
                timed(
                    MeasurementRecord.saveLatency, "항목 이름 변경",
                    reset: { live in
                        let model = try live.browser(live.save).model
                        guard case let .loaded(snapshot) = model.current, let node = snapshot.nodes.first else { throw Unfinished() }
                        await model.selectNode(node.id)
                        model.beginRenameNode()
                        live.renameCount += 1
                        model.nodeForm?.name = "측정 \(live.renameCount)"
                        try live.require(model.nodeForm != nil)
                    },
                    run: { await (try $0.browser($0.save)).model.confirmNodeForm() },
                    verify: { live in
                        let browser = try live.browser(live.save)
                        let current = try await browser.store.currentRevisionSummary(projectID: browser.sample.selectedProjectID)
                        try live.require(browser.model.nodeForm == nil && current?.sequence == 1_000 + live.renameCount)
                    }
                ),
            ],
            sizes: { try await self.sizes() },
            revisionCountBeforeSaveLatency: {
                try await self.revisionCounts().saveStore
            },
            openedStoreURLs: { await self.openedStoreURLs }
        )
    }

    private var openedStoreURLs: [URL] { (read?.openedStoreURLs ?? []) + (save?.openedStoreURLs ?? []) }

    private func prepare() async throws {
        read = try await SampleBrowser.started(seed: seed)
        save = try await SampleBrowser.started(seed: seed)
        try requireCurrentShown()
        guard case .loaded = try browser(save).model.current else { throw Unfinished() }
    }

    private func sizes() throws -> (databaseBytes: Int, attachmentBytes: Int) {
        let storeURL = try browser(read).sample.storeURL
        let database = ["", "-wal", "-shm"].map { Self.fileSize(URL(filePath: storeURL.path + $0)) }.reduce(0, +)
        let attachments = StoreOpener.attachmentsDirectory(forStoreAt: storeURL)
        var attachmentBytes = 0
        if let files = FileManager.default.enumerator(at: attachments, includingPropertiesForKeys: nil) {
            for case let file as URL in files { attachmentBytes += Self.fileSize(file) }
        }
        return (database, attachmentBytes)
    }

    private static func fileSize(_ url: URL) -> Int {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), values.isRegularFile == true else { return 0 }
        return values.fileSize ?? 0
    }

    /// 이력 탭을 열고 현재 구성으로 돌아와 비교를 닫는다.
    private func showCurrentWithHistory() async throws {
        let model = try browser(read).model
        model.closeComparison()
        if model.inspectorTab != .history { await model.toggleHistory() }
        await model.history.select(.current)
        try require(!model.isViewingPast && !model.isComparing)
        try requireCurrentShown()
    }

    private func requireCurrentShown() throws {
        let browser = try browser(read)
        guard case .loaded = browser.model.current, browser.model.selectedBoardID == browser.sample.selectedProjectID else {
            throw Unfinished()
        }
    }

    private func browser(_ browser: SampleBrowser?) throws -> SampleBrowser {
        guard let browser else { throw Unfinished() }
        return browser
    }

    private func require(_ condition: Bool) throws {
        if !condition { throw Unfinished() }
    }
}
