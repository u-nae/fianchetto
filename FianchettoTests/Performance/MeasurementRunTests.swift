import Foundation
import Synchronization
import Testing
@testable import Fianchetto

@Suite("측정 실행기 (W26)")
struct MeasurementRunTests {
    private static let requested = ["FIANCHETTO_MEASURE": "1"]
    private static let perfBundle = "io.github.u-nae.Fianchetto.perf"
    private static let measuredAt = Date(timeIntervalSinceReferenceDate: 820_000_000)

    /// 가짜 동작이 불린 횟수.
    private final class Calls: Sendable {
        private let state = Mutex([String: Int]())
        func record(_ name: String) { state.withLock { $0[name, default: 0] += 1 } }
        func count(_ name: String) -> Int { state.withLock { $0[name] ?? 0 } }
        var total: Int { state.withLock { $0.values.reduce(0, +) } }
    }

    /// 정한 값을 차례로 돌려주는 가짜 시계. 동작은 그대로 실행한다.
    private final class ScriptedElapsed: Sendable {
        private let state: Mutex<(values: [Duration], index: Int)>
        init(_ values: [Duration]) { state = Mutex((values, 0)) }
        func measure(_ body: @Sendable () async throws -> Void) async throws -> Duration {
            try await body()
            return state.withLock { state in
                defer { state.index += 1 }
                return state.values[state.index % state.values.count]
            }
        }
    }

    private func temporaryOutput() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "w26-measure-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func fakeOperations(
        calls: Calls, omit: Set<String> = [], failing: String? = nil, attachmentBytes: Int = 0
    ) -> MeasurementOperations {
        struct Failure: Error {}
        let subjects: [(String, String)] = [
            ("Board 열기 시간", "선택 프로젝트"), ("이력 첫 묶음 시간", "선택 프로젝트"),
            ("과거 구성 표시 시간", "순번 1"), ("과거 구성 표시 시간", "순번 500"), ("과거 구성 표시 시간", "순번 999"),
            ("비교 시간", "순번 1과 현재"), ("비교 시간", "순번 999와 현재"), ("revision 저장 지연", "항목 이름 변경"),
        ]
        return MeasurementOperations(
            prepare: { calls.record("prepare") },
            timed: subjects.filter { !omit.contains($0.0) }.map { item, subject in
                MeasurementOperations.Timed(
                    item: item, subject: subject,
                    reset: { calls.record("reset") },
                    run: {
                        calls.record("run")
                        if item == failing { throw Failure() }
                    },
                    verify: { calls.record("verify") }
                )
            },
            sizes: {
                calls.record("sizes")
                return (databaseBytes: 4_096, attachmentBytes: attachmentBytes)
            },
            revisionCountBeforeSaveLatency: { 1_000 },
            openedStoreURLs: { [] }
        )
    }

    private func run(
        environment: [String: String] = requested, bundleIdentifier: String = perfBundle, isDebugBuild: Bool = false,
        output: URL, elapsed: ScriptedElapsed = ScriptedElapsed([.milliseconds(2)]), operations: MeasurementOperations
    ) async throws -> MeasurementRecord? {
        try await MeasurementRun.run(
            environment: environment, bundleIdentifier: bundleIdentifier, isDebugBuild: isDebugBuild, testabilityEnabled: true,
            hardenedRuntimeEnabled: false, iterations: 5, seed: 26, output: output, now: Self.measuredAt, osVersion: "27.0", deviceModel: "Mac16,1",
            elapsed: { try await elapsed.measure($0) }, operations: operations
        )
    }

    private func recordFile(_ output: URL) -> URL { output.appending(path: "record.json") }

    private func liveRun(output: URL, live: LiveMeasurement) async throws -> MeasurementRecord {
        let clock = ContinuousClock()
        let record = try await MeasurementRun.run(
            environment: Self.requested, bundleIdentifier: Self.perfBundle, isDebugBuild: true, testabilityEnabled: true,
            hardenedRuntimeEnabled: false, iterations: 5, seed: SampleData.defaultSeed, output: output, now: Self.measuredAt, osVersion: "27.0", deviceModel: "Mac16,1",
            elapsed: { body in try await clock.measure { try await body() } }, operations: live.operations
        )
        return try #require(record)
    }

    // MARK: 실행기의 규칙

    @Test("[W26-measure-opt-in] 측정 요청이 없으면 실행하지 않고 기록도 만들지 않는다", arguments: [[:], ["FIANCHETTO_MEASURE": "0"], ["FIANCHETTO_MEASURE": ""]])
    func optIn(environment: [String: String]) async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try await run(environment: environment, output: output, operations: fakeOperations(calls: calls))
        #expect(record == nil)
        #expect(calls.total == 0)
        #expect(!FileManager.default.fileExists(atPath: output.path))
        #expect(!MeasurementRun.isRequested(environment))
        #expect(MeasurementRun.isRequested(Self.requested))
    }

    @Test("[W26-measure-refuses-installed-bundle] 설치된 Release 앱과 같은 번들 식별자로는 측정하지 않는다")
    func refusesInstalledBundle() async throws {
        // 검증 데이터를 먼저 만들지 않는다. 가짜 동작이 한 번도 불리지 않는 것으로 본다.
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        await #expect(throws: MeasurementError.installedBundleIdentifier) {
            _ = try await run(bundleIdentifier: "io.github.u-nae.Fianchetto", output: output, operations: fakeOperations(calls: calls))
        }
        #expect(calls.total == 0)
        #expect(!FileManager.default.fileExists(atPath: output.path))
        #expect(MeasurementRun.installedBundleIdentifier == "io.github.u-nae.Fianchetto")
    }

    @Test("[W26-measure-no-threshold] 측정은 시간이 길어도 실패하지 않고 값을 기록한다")
    func noThreshold() async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try #require(try await run(
            output: output, elapsed: ScriptedElapsed([.seconds(3_600)]), operations: fakeOperations(calls: calls)
        ))
        #expect(record.timings.values.flatMap { $0 }.allSatisfy { $0.maxMs == 3_600_000 && $0.medianMs == 3_600_000 })

        // 측정 기록에는 합격 기준이나 목표 수치 칸이 없다.
        func keys(_ value: Any) -> [String] {
            if let object = value as? [String: Any] { return object.keys + object.values.flatMap(keys) }
            if let array = value as? [Any] { return array.flatMap(keys) }
            return []
        }
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: recordFile(output)))
        let forbidden = ["threshold", "target", "goal", "limit", "budget", "pass", "기준값", "목표"]
        let found = keys(json).filter { key in forbidden.contains { key.lowercased().contains($0) } }
        #expect(found.isEmpty)
    }

    @Test("[W26-measure-operation-failure] 측정하는 동작이 실패하면 값 대신 실패를 알린다")
    func operationFailure() async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        // 이전 실행이 남긴 기록이 이번 실행의 것으로 남지 않는다.
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: recordFile(output))

        await #expect(throws: MeasurementError.operationFailed(item: "비교 시간")) {
            _ = try await run(output: output, operations: fakeOperations(calls: calls, failing: "비교 시간"))
        }
        #expect(!FileManager.default.fileExists(atPath: recordFile(output).path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: output.path).isEmpty)
    }

    @Test("[W26-measure-requested-must-record-all] 측정을 요청했는데 항목이 빠지면 실패한다")
    func requestedMustRecordAll() async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        await #expect(throws: MeasurementError.incomplete(missing: ["비교 시간"])) {
            _ = try await run(output: output, operations: fakeOperations(calls: calls, omit: ["비교 시간"]))
        }
        #expect(!FileManager.default.fileExists(atPath: recordFile(output).path))
        #expect(MeasurementRecord.automaticItems == [
            "revision 저장 지연", "과거 구성 표시 시간", "비교 시간", "Board 열기 시간", "이력 첫 묶음 시간", "DB 크기", "첨부 크기",
        ])
    }

    @Test("[W26-measure-timings] 반복한 값에서 중앙값·최댓값·반복 횟수를 밀리초로 남긴다")
    func medianAndMaximum() async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        let elapsed = ScriptedElapsed([5, 1, 9, 3, 7].map { Duration.milliseconds($0) })
        let record = try #require(try await run(output: output, elapsed: elapsed, operations: fakeOperations(calls: calls)))
        for timing in record.timings.values.flatMap({ $0 }) {
            #expect(timing.medianMs == 5)
            #expect(timing.maxMs == 9)
            #expect(timing.count == 5)
        }
        #expect(calls.count("run") == 8 * 5)
        #expect(calls.count("reset") == 8 * 5)
        #expect(calls.count("verify") == 8 * 5)
        #expect(try JSONDecoder.measurement.decode(MeasurementRecord.self, from: Data(contentsOf: recordFile(output))) == record)
    }

    @Test("[W26-measure-sizes] 첨부가 있으면 그 바이트 수를 남기고 '첨부 없음'을 붙이지 않는다")
    func attachmentSizeWithFiles() async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try #require(try await run(output: output, operations: fakeOperations(calls: calls, attachmentBytes: 10)))
        #expect(record.databaseBytes == 4_096)
        #expect(record.attachmentBytes == 10)
        #expect(record.attachmentNote == nil)
    }

    @Test("[W26-measure-debug-not-baseline] Release가 아닌 빌드에서 잰 값은 기준 아님으로 표시한다", arguments: [true, false])
    func debugIsNotBaseline(isDebugBuild: Bool) async throws {
        let output = temporaryOutput(), calls = Calls()
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try #require(try await run(isDebugBuild: isDebugBuild, output: output, operations: fakeOperations(calls: calls)))
        #expect(record.conditions.buildConfiguration == (isDebugBuild ? "Debug" : "Release"))
        #expect(record.conditions.notBaseline == isDebugBuild)
    }

    // MARK: 실제 검증 데이터에서

    @Test("[W26-measure-timings] 자동 측정은 대상마다 반복해서 잰 값을 남긴다")
    func liveTimings() async throws {
        let output = temporaryOutput(), live = LiveMeasurement(seed: SampleData.defaultSeed)
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try await liveRun(output: output, live: live)
        await live.cleanUp()

        #expect(record.timings["과거 구성 표시 시간"]?.map(\.subject) == ["순번 1", "순번 500", "순번 999"])
        #expect(record.timings["비교 시간"]?.map(\.subject) == ["순번 1과 현재", "순번 999와 현재"])
        #expect(record.timings["Board 열기 시간"]?.map(\.subject) == ["선택 프로젝트"])
        #expect(record.timings["이력 첫 묶음 시간"]?.map(\.subject) == ["선택 프로젝트"])
        let all = record.timings.values.flatMap { $0 }
        #expect(all.count == 8)
        #expect(all.allSatisfy { $0.count == 5 && $0.medianMs >= 0 && $0.medianMs <= $0.maxMs })
        #expect(record.missingAutomaticItems.isEmpty)
    }

    @Test("[W26-measure-save-latency] revision 저장 지연은 사본에서 재고 잴 때의 revision 수를 남긴다")
    func liveSaveLatency() async throws {
        let output = temporaryOutput(), live = LiveMeasurement(seed: SampleData.defaultSeed)
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try await liveRun(output: output, live: live)
        let counts = try await live.revisionCounts()
        await live.cleanUp()

        let timing = try #require(record.timings["revision 저장 지연"]?.first)
        #expect(record.timings["revision 저장 지연"]?.count == 1)
        #expect(timing.count == 5)
        #expect(timing.medianMs <= timing.maxMs)
        #expect(record.revisionCountBeforeSaveLatency == 1_000)
        // 다른 측정이 쓰는 저장소는 그대로이고, 사본에는 편집한 만큼 revision이 늘었다.
        #expect(counts.readStore == 1_000)
        #expect(counts.saveStore == 1_005)
    }

    @Test("[W26-measure-sizes] 저장 크기는 저장소 파일과 첨부 저장 폴더의 바이트 수로 남긴다")
    func liveSizes() async throws {
        let output = temporaryOutput(), live = LiveMeasurement(seed: SampleData.defaultSeed)
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try await liveRun(output: output, live: live)
        let storeURL = try #require(await live.readStoreURL)
        var expected = 0
        for suffix in ["", "-wal", "-shm"] {
            let attributes = try? FileManager.default.attributesOfItem(atPath: storeURL.path + suffix)
            expected += (attributes?[.size] as? Int) ?? 0
        }
        await live.cleanUp()

        #expect(record.databaseBytes == expected)
        #expect((record.databaseBytes ?? 0) > 0)
        #expect(record.attachmentBytes == 0)
        #expect(record.attachmentNote == "첨부 없음")
    }

    @Test("[W26-measure-conditions] 측정 기록에는 측정 조건이 남고 검증 데이터의 내용은 남지 않는다")
    func liveConditions() async throws {
        let output = temporaryOutput(), live = LiveMeasurement(seed: SampleData.defaultSeed)
        defer { try? FileManager.default.removeItem(at: output) }
        let record = try await liveRun(output: output, live: live)
        await live.cleanUp()

        #expect(record.conditions.scale == SampleData.Scale())
        #expect(record.conditions.scale == SampleData.Scale(projects: 10, nodes: 500, groups: 50, revisions: 1_000))
        #expect(record.conditions.seed == 26)
        #expect(record.conditions.bundleIdentifier == Self.perfBundle)
        #expect(record.conditions.osVersion == "27.0")
        #expect(record.conditions.deviceModel == "Mac16,1")
        #expect(record.conditions.measuredAt == Self.measuredAt)
        #expect(record.conditions.testabilityEnabled)
        #expect(!record.conditions.hardenedRuntimeEnabled)

        let text = try String(contentsOf: recordFile(output), encoding: .utf8)
        #expect(SampleContent.leaks(in: text, seed: SampleData.defaultSeed).isEmpty)
        #expect(!SampleContent.leaks(in: "이름 검증 프로젝트 1", seed: SampleData.defaultSeed).isEmpty)
    }

    @Test("[W26-measure-opens-sample-store-only] 측정은 검증 데이터를 만든 저장 폴더의 저장소만 연다")
    func liveOpensSampleStoreOnly() async throws {
        let output = temporaryOutput(), live = LiveMeasurement(seed: SampleData.defaultSeed)
        defer { try? FileManager.default.removeItem(at: output) }
        _ = try await liveRun(output: output, live: live)
        let opened = await live.operations.openedStoreURLs()
        let directories = await live.sampleDirectories
        await live.cleanUp()

        #expect(opened.count == 2)
        #expect(directories.count == 2)
        #expect(opened.allSatisfy { url in directories.contains { url.deletingLastPathComponent().standardizedFileURL == $0.standardizedFileURL } })
        let defaultStore = try StoreOpener.defaultStoreURL().standardizedFileURL
        #expect(!opened.contains { $0.standardizedFileURL == defaultStore })
    }
}
