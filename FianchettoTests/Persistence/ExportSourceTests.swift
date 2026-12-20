import Foundation
import SwiftData
import Synchronization
import Testing
@testable import Fianchetto

/// 내보내기 원본 읽기(W24): Board 하나의 범위(체크포인트·참조)와 손상·읽기 실패의 분류.
@Suite("내보내기 원본 읽기 (W24)")
struct ExportSourceTests {
    static let boardA = fixedID(600), boardB = fixedID(601), boardC = fixedID(602)
    static let a1 = fixedID(611), a2 = fixedID(612), a3 = fixedID(613), b1 = fixedID(621), c1 = fixedID(631)
    static let refR1 = fixedID(641), refR2 = fixedID(642), refR9 = fixedID(649)

    final class ReadStages: Sendable {
        private let state = Mutex((seen: [ExportReadStage](), failing: ExportReadStage?.none))
        var seen: [ExportReadStage] { state.withLock { $0.seen } }
        func fail(_ stage: ExportReadStage) { state.withLock { $0.failing = stage } }
        func check(_ stage: ExportReadStage) throws {
            let fail = state.withLock { state -> Bool in
                state.seen.append(stage)
                return state.failing == stage
            }
            if fail { throw InjectedSaveFailure() }
        }
    }

    static func snapshot(_ references: [(UUID, String)], name: String = "서비스 A") -> ConfigurationSnapshot {
        ConfigurationSnapshot(projectName: name, nodes: references.enumerated().map { index, item in
            SnapshotFixtures.folder(fixedID(700 + index), "폴더 \(index)", order: index, reference: item.0, path: item.1)
        })
    }

    static func reference(_ id: UUID, _ path: String) -> ResourceReferenceRecord {
        ResourceReferenceRecord(id: id, initialPath: path, kind: .folder, bookmarkData: Data([0x01]), lastResolvedPath: nil)
    }

    static func checkpoint(_ id: UUID, on revision: UUID, _ title: String, at seconds: TimeInterval) -> CheckpointRecord {
        CheckpointRecord(id: id, revisionID: revision, title: title, progressNote: "", nextSteps: "", createdAt: date(seconds), attachments: [])
    }

    /// Board A: revision 1(빈 구성), 2(R1), 3(R2로 교체, 현재는 다시 R1을 쓰는 4 대신 3까지만). Board B: R1과 R9. Board C: R9.
    static func seed(_ store: StoreAdapter) throws {
        try store.insert(ProjectRecord(id: boardA, createdAt: date(0), currentRevisionID: a3, archivedAt: nil, origin: nil))
        try store.insertRevision(RecordFixtures.revision(a1, project: boardA, sequence: 1, at: 0, snapshot: snapshot([(refR1, "/dev/api")])))
        try store.insertRevision(RecordFixtures.revision(
            a2, project: boardA, sequence: 2, at: 10, cause: .edited(.replaceTarget), snapshot: snapshot([(refR2, "/dev/api-v2")])
        ))
        try store.insertRevision(RecordFixtures.revision(
            a3, project: boardA, sequence: 3, at: 20, cause: .restored(from: a1), snapshot: snapshot([(refR1, "/dev/api")])
        ))
        try store.insert(ProjectRecord(id: boardB, createdAt: date(1), currentRevisionID: b1, archivedAt: nil, origin: nil))
        try store.insertRevision(RecordFixtures.revision(
            b1, project: boardB, sequence: 1, at: 1, snapshot: snapshot([(refR1, "/dev/api"), (refR9, "/dev/other")], name: "서비스 B")
        ))
        try store.insert(ProjectRecord(id: boardC, createdAt: date(2), currentRevisionID: c1, archivedAt: nil, origin: nil))
        try store.insertRevision(RecordFixtures.revision(
            c1, project: boardC, sequence: 1, at: 2, snapshot: snapshot([(refR9, "/dev/other")], name: "서비스 C")
        ))
        try store.insert(reference(refR1, "/dev/api"))
        try store.insert(reference(refR2, "/dev/api-v2"))
        try store.insert(reference(refR9, "/dev/other"))
        try store.insert(checkpoint(fixedID(651), on: a2, "1차 완료", at: 100))
        try store.insert(checkpoint(fixedID(652), on: a3, "교체 후", at: 200))
        try store.insert(checkpoint(fixedID(653), on: b1, "남의 것", at: 150))
        try store.save()
    }

    /// 심은 저장소를 새 연결로 열어 읽는다. mutate는 저장 전에 모델을 직접 고친다(손상 재현).
    static func read(
        _ projectID: UUID, in directory: URL, stages: ReadStages = ReadStages(),
        mutate: (ModelContext) throws -> Void = { _ in }
    ) async throws -> BoardExportRead {
        let seedURL = directory.appending(path: "seed/Fianchetto.store")
        try FileManager.default.createDirectory(at: seedURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let url = directory.appending(path: "open/Fianchetto.store")
        // 씨앗 연결은 복사가 끝날 때까지 열어 둔다(닫히는 도중의 사본은 행이 빠질 수 있다).
        let seedContainer = try StoreOpener.open(at: seedURL)
        try withExtendedLifetime(seedContainer) {
            let store = StoreAdapter(context: ModelContext(seedContainer))
            try seed(store)
            try mutate(store.context)
            try store.context.save()
            try copyStoreFiles(from: seedURL, to: url)
        }
        let store = ProjectStore(container: try StoreOpener.open(at: url), beforeExportRead: { try stages.check($0) })
        return try await store.exportSource(projectID: projectID)
    }

    static func found(_ read: BoardExportRead) throws -> BoardExportSource {
        guard case let .found(source) = read else {
            Issue.record("원본을 찾지 못했다: \(read)")
            throw InjectedSaveFailure()
        }
        return source
    }

    static func revisionModel(_ id: UUID, _ context: ModelContext) throws -> SchemaV1.RevisionModel {
        try #require(try context.fetch(FetchDescriptor<SchemaV1.RevisionModel>(predicate: #Predicate { $0.id == id })).first)
    }

    // MARK: 범위

    @Test("[W24-checkpoint-scope-by-revision] 다른 Board의 체크포인트와 연결이 끊어진 체크포인트는 들어가지 않고 읽기를 막지 않는다")
    func checkpointScope() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let source = try Self.found(try await Self.read(Self.boardA, in: directory) { context in
                context.insert(SchemaV1.CheckpointModel(
                    id: fixedID(654), revisionID: fixedID(999), title: "떠도는 것", progressNote: "", nextSteps: "", createdAt: date(300)
                ))
            })
            #expect(Set(source.checkpoints.map(\.title)) == ["1차 완료", "교체 후"])
            #expect(Set(source.checkpoints.map(\.revisionID)) == [Self.a2, Self.a3])
        }
    }

    @Test("[W24-manifest-references-scope] 과거 revision에만 남은 참조와 함께 쓰는 참조는 담고 쓰지 않는 참조는 담지 않는다")
    func referenceScope() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let a = try Self.found(try await Self.read(Self.boardA, in: directory.appending(path: "a")))
            #expect(Set(a.references.map(\.id)) == [Self.refR1, Self.refR2])
            let b = try Self.found(try await Self.read(Self.boardB, in: directory.appending(path: "b")))
            #expect(Set(b.references.map(\.id)) == [Self.refR1, Self.refR9])
        }
    }

    @Test("revision은 순번 순서로 저장된 칸과 구성 기록 바이트를 그대로 돌려준다")
    func storedRevisions() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let source = try Self.found(try await Self.read(Self.boardA, in: directory))
            #expect(source.project.id == Self.boardA)
            #expect(source.revisions.map(\.id) == [Self.a1, Self.a2, Self.a3])
            #expect(source.revisions.map(\.sequence) == [1, 2, 3])
            #expect(source.revisions.map(\.causeText) == ["created", "replaceTarget", "restored"])
            #expect(source.revisions.map(\.restoredFromRevisionID) == [nil, nil, Self.a1])
            #expect(source.revisions.map(\.recordedAt) == [date(0), date(10), date(20)])
            #expect(source.revisions[1].snapshotData == (try SnapshotCodec.encode(Self.snapshot([(Self.refR2, "/dev/api-v2")]))))
            #expect(source.revisions.allSatisfy { $0.projectName == "서비스 A" && $0.snapshotSchemaVersion == 2 })
        }
    }

    // MARK: 분류

    @Test("Board가 없으면 projectNotFound")
    func missingProject() async throws {
        try await withTemporaryDirectoryAsync { directory in
            guard case .projectNotFound = try await Self.read(fixedID(999), in: directory) else {
                Issue.record("projectNotFound가 아니다")
                return
            }
        }
    }

    @Test("출처 칸을 일부만 채운 Board는 projectDamaged")
    func damagedProject() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let read = try await Self.read(Self.boardA, in: directory) { context in
                let id = Self.boardA
                let model = try #require(try context.fetch(FetchDescriptor<SchemaV1.ProjectModel>(predicate: #Predicate { $0.id == id })).first)
                model.originKind = "duplicate"
            }
            guard case .projectDamaged = read else {
                Issue.record("projectDamaged가 아니다: \(read)")
                return
            }
        }
    }

    enum Damage: String, CaseIterable, Sendable { case cause, referenceKind, snapshotBytes }

    @Test("해석할 수 없는 revision·참조 레코드는 recordsUnreadable", arguments: Damage.allCases)
    func unreadableRecords(_ damage: Damage) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let read = try await Self.read(Self.boardA, in: directory) { context in
                switch damage {
                case .cause:
                    try Self.revisionModel(Self.a2, context).cause = "알 수 없음"
                case .referenceKind:
                    let id = Self.refR2
                    let model = try #require(try context.fetch(
                        FetchDescriptor<SchemaV1.ResourceReferenceModel>(predicate: #Predicate { $0.id == id })
                    ).first)
                    model.kind = "volume"
                case .snapshotBytes:
                    try Self.revisionModel(Self.a2, context).snapshotData = Data("x".utf8)
                }
            }
            guard case .recordsUnreadable = read else {
                Issue.record("recordsUnreadable이 아니다: \(read)")
                return
            }
        }
    }

    @Test("없는 참조 레코드는 원본에서 빠진 채로 돌려준다(판정은 Domain이 한다)")
    func missingReferenceRecord() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let source = try Self.found(try await Self.read(Self.boardA, in: directory) { context in
                let id = Self.refR2
                try context.delete(model: SchemaV1.ResourceReferenceModel.self, where: #Predicate { $0.id == id })
            })
            #expect(Set(source.references.map(\.id)) == [Self.refR1])
            #expect(BoardExportPlanner.plan(source, exportedAt: date(0)) == .unreadableRecord)
        }
    }

    @Test("읽기 실패 지점이 던지면 storeUnavailable로 던진다", arguments: [ExportReadStage.project, .records])
    func readFailure(_ stage: ExportReadStage) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let stages = ReadStages()
            stages.fail(stage)
            await #expect(throws: StoreReadError.storeUnavailable) {
                _ = try await Self.read(Self.boardA, in: directory, stages: stages)
            }
        }
    }

    @Test("revision이 1,000개여도 읽기 단계는 한 번씩만 지난다")
    func manyRevisions() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let stages = ReadStages()
            let source = try Self.found(try await Self.read(Self.boardC, in: directory, stages: stages) { context in
                let data = try SnapshotCodec.encode(Self.snapshot([(Self.refR9, "/dev/other")], name: "서비스 C"))
                for sequence in 2...1000 {
                    context.insert(SchemaV1.RevisionModel(
                        id: fixedID(10_000 + sequence), projectID: Self.boardC, sequence: sequence, recordedAt: date(Double(sequence)),
                        cause: "renameNode", restoredFromRevisionID: nil, projectName: "서비스 C",
                        snapshotSchemaVersion: 2, snapshotData: data
                    ))
                }
            })
            #expect(source.revisions.count == 1000)
            #expect(source.revisions.map(\.sequence) == Array(1...1000))
            #expect(stages.seen == [.project, .records])
        }
    }

    @Test("첨부 저장 폴더는 저장소 파일 옆의 Attachments다")
    func attachmentsDirectory() {
        let url = URL(filePath: "/data/Fianchetto/Fianchetto.store")
        #expect(StoreOpener.attachmentsDirectory(forStoreAt: url).path == "/data/Fianchetto/Attachments")
    }
}
