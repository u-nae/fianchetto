import Foundation
import SwiftData
import Synchronization
import Testing
@testable import Fianchetto

/// 가져오기 테스트의 저장소: 임시 디렉토리의 실제 저장소에 Board "기존"(revision 2개, 참조 1개, 체크포인트 1개)이 있다.
struct ImportStoreHarness {
    static let existingProject = fixedID(3000)
    static let existingRevisions = [fixedID(3001), fixedID(3002)]
    static let existingReference = fixedID(3011)
    static let existingCheckpoint = fixedID(3021)
    static let existingNode = fixedID(3031)
    static let existingAccess = Data("existing-access-info".utf8)

    let directory: URL
    let storeURL: URL
    let attachmentsDirectory: URL
    let store: ProjectStore
    let fault = FaultPoint()
    let saves = Counter()
    private let copies = Counter()

    init(directory: URL) throws {
        self.directory = directory
        storeURL = directory.appending(path: "store/Fianchetto.store")
        attachmentsDirectory = StoreOpener.attachmentsDirectory(forStoreAt: storeURL)
        try FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try withStore(at: storeURL) { adapter in
            let empty = ConfigurationSnapshot(projectName: "기존", nodes: [])
            let linked = ConfigurationSnapshot(projectName: "기존", nodes: [
                ConfigurationNode(
                    id: Self.existingNode, kind: .folder, displayName: "docs", sortIndex: 0,
                    referenceID: Self.existingReference, recordedPath: "/dev/docs"
                ),
            ])
            try adapter.insert(ProjectRecord(
                id: Self.existingProject, createdAt: date(0), currentRevisionID: Self.existingRevisions[1], archivedAt: nil, origin: nil
            ))
            try adapter.insertRevision(RevisionDraft(
                id: Self.existingRevisions[0], projectID: Self.existingProject, sequence: 1, recordedAt: date(0), cause: .created,
                snapshot: empty
            ))
            try adapter.insertRevision(RevisionDraft(
                id: Self.existingRevisions[1], projectID: Self.existingProject, sequence: 2, recordedAt: date(10),
                cause: .edited(.addLinkedItems), snapshot: linked
            ))
            try adapter.insert(ResourceReferenceRecord(
                id: Self.existingReference, initialPath: "/dev/docs", kind: .folder, bookmarkData: Self.existingAccess,
                lastResolvedPath: "/dev/docs"
            ))
            try adapter.insert(CheckpointRecord(
                id: Self.existingCheckpoint, revisionID: Self.existingRevisions[1], title: "기존 체크포인트", progressNote: "메모",
                nextSteps: "", createdAt: date(20), attachments: []
            ))
            try adapter.save()
        }
        let fault = self.fault, saves = self.saves
        store = ProjectStore(container: try StoreOpener.open(at: storeURL), beforeSave: {
            _ = saves.next()
            try fault.check()
        })
    }

    /// 저장소의 모든 행(정렬). 새 연결로 읽는다.
    func rows() throws -> [String] {
        try allStoreRows(of: storeURL, copiedTo: directory.appending(path: "rows-\(copies.next())/Fianchetto.store"))
    }

    static func plan(_ mutate: (inout BoardImportFixture) -> Void = { _ in }) throws -> BoardImportPlan {
        try BoardImportPlanner.plan(
            manifest: BoardImportFixture.manifest(mutate), importedAt: BoardImportFixture.importedAt,
            makeID: BoardImportFixture.sequentialIDs()
        ).get()
    }

    /// 계획의 첨부마다 "<새 ID>.<확장자>" 이름.
    static func fileNames(_ plan: BoardImportPlan) -> [UUID: String] {
        var names: [UUID: String] = [:]
        for attachment in plan.checkpoints.flatMap(\.attachments) {
            names[attachment.id] = "\(attachment.id.uuidString).\(attachment.mediaType == "image/png" ? "png" : "jpg")"
        }
        return names
    }
}

@Suite("가져온 Board의 한 저장 단위 커밋 (W25)")
struct ImportStoreTests {
    typealias Fixture = BoardImportFixture

    private func rows(_ all: [String], _ prefix: String, containing text: String) -> [String] {
        all.filter { $0.hasPrefix(prefix + " ") && $0.contains(text) }
    }

    @Test("[W25-creates-new-board] [W25-origin-records-source] [W25-archived-bundle-imports-active] 새 Board 하나가 새 ID·생성 시각 T·보관 안 됨·출처 import로 생기고 기존 Board는 그대로다",
          .tags(.A15))
    func createsBoard() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let before = try harness.rows()
            let plan = try ImportStoreHarness.plan { $0.project["archivedAt"] = 7_000.0 }
            try await harness.store.importProject(plan, attachmentFileNames: ImportStoreHarness.fileNames(plan))

            let project = try #require(try await harness.store.project(plan.project.id))
            #expect(project.id != Fixture.p1)
            #expect(project.createdAt == Fixture.importedAt)
            #expect(project.archivedAt == nil)
            #expect(project.origin == ProjectOrigin(kind: .import, sourceProjectID: Fixture.p1, sourceRevisionID: Fixture.revisionID(5)))
            let after = try harness.rows()
            #expect(after.filter { $0.hasPrefix("P ") }.count == 2)
            // 기존 Board의 행은 값 그대로 남아 있다.
            #expect(Set(before).isSubset(of: Set(after)))
            // 원본 ID를 자기 ID로 쓰는 레코드가 없다.
            for id in Fixture.bundleIDs {
                #expect(!after.contains { $0.split(separator: " ").dropFirst().first.map(String.init) == id.uuidString }, "\(id)")
            }
        }
    }

    @Test("[W25-history-preserved] [W25-import-revision-appended] 원본 이력은 순번·시각·원인·이름·버전 그대로 옮겨지고 뒤에 '가져오기' 기록이 현재 구성이 된다",
          .tags(.A15))
    func history() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let plan = try ImportStoreHarness.plan { $0.useSchemaVersion1(sequences: 1...1) }
            try await harness.store.importProject(plan, attachmentFileNames: ImportStoreHarness.fileNames(plan))

            let summaries = try await harness.store.revisionSummaries(projectID: plan.project.id).sorted { $0.sequence < $1.sequence }
            #expect(summaries.map(\.sequence) == [1, 2, 3, 4, 5, 6])
            #expect(summaries.map(\.recordedAt.timeIntervalSinceReferenceDate) == [1_000, 2_000, 3_000, 4_000, 5_000, 9_000])
            #expect(summaries.map(\.cause) == [
                .created, .edited(.addLinkedItems), .edited(.addWebLink), .edited(.replaceTarget),
                .restored(from: summaries[1].id), .imported,
            ])
            #expect(summaries.allSatisfy { $0.projectName == "서비스 A" })
            #expect(Fixture.bundleIDs.isDisjoint(with: summaries.map(\.id)))
            let project = try #require(try await harness.store.project(plan.project.id))
            #expect(project.currentRevisionID == summaries[5].id)
            // 구성 기록 바이트와 버전 칸은 계획 그대로다(다시 직렬화하지 않는다).
            let all = try harness.rows()
            for revision in plan.revisions {
                let row = try #require(rows(all, "R", containing: revision.id.uuidString).first)
                #expect(row.hasSuffix(" \(revision.snapshotSchemaVersion) \(revision.snapshotData.base64EncodedString())"))
            }
            #expect(plan.revisions.map(\.snapshotSchemaVersion) == [1, 2, 2, 2, 2, 2])
            let current = try await harness.store.currentSnapshot(projectID: plan.project.id)
            #expect(current == (try SnapshotCodec.decode(plan.revisions[4].snapshotData)))
        }
    }

    @Test("[W25-references-recreated-without-access] [W25-checkpoints-preserved] 참조는 접근 정보 없이, 체크포인트는 대응하는 새 revision에 연결되어 들어간다",
          .tags(.A15))
    func referencesAndCheckpoints() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let plan = try ImportStoreHarness.plan()
            try await harness.store.importProject(plan, attachmentFileNames: ImportStoreHarness.fileNames(plan))

            #expect(plan.references.count == 2)
            for planned in plan.references {
                let stored = try #require(try await harness.store.reference(planned.id))
                #expect(stored.bookmarkData.isEmpty)
                #expect(stored.kind == .folder)
                #expect(stored.initialPath == planned.initialPath)
                #expect(stored.lastResolvedPath == planned.lastResolvedPath)
            }
            let existing = try #require(try await harness.store.reference(ImportStoreHarness.existingReference))
            #expect(existing.bookmarkData == ImportStoreHarness.existingAccess)

            let first = try #require(try await harness.store.checkpoint(plan.checkpoints[0].id))
            #expect(first.revisionID == plan.revisions[2].id)
            #expect(first.title == "1차 완료")
            #expect(first.progressNote == "로그인 흐름\n정리함")
            #expect(first.nextSteps == "토큰 갱신 확인")
            #expect(first.createdAt.timeIntervalSinceReferenceDate == 3_500)
            let attachment = try #require(first.attachments.first)
            #expect(first.attachments.count == 1)
            #expect(attachment.id == plan.checkpoints[0].attachments[0].id)
            #expect(attachment.id != Fixture.x1)
            #expect(attachment.relativePath == "\(attachment.id.uuidString).png")
            #expect(attachment.mediaType == "image/png")
            #expect(attachment.byteCount == 1_024)
            let second = try #require(try await harness.store.checkpoint(plan.checkpoints[1].id))
            #expect(second.revisionID == plan.revisions[3].id)
            #expect(second.progressNote.isEmpty && second.nextSteps.isEmpty)
        }
    }

    @Test("[W25-save-failure-leaves-nothing] 저장이 실패하면 레코드가 하나도 더해지지 않고 다시 열어도 새 Board가 없다", .tags(.A16))
    func saveFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let before = try harness.rows()
            let plan = try ImportStoreHarness.plan()
            harness.fault.failNext()
            await #expect(throws: ProjectStoreError.self) {
                try await harness.store.importProject(plan, attachmentFileNames: ImportStoreHarness.fileNames(plan))
            }
            #expect(try harness.rows() == before)
            #expect(try await harness.store.project(plan.project.id) == nil)
            // 실패한 저장 단위가 다음 커밋에 섞이지 않는다.
            try await harness.store.importProject(plan, attachmentFileNames: ImportStoreHarness.fileNames(plan))
            #expect(try harness.rows().filter { $0.hasPrefix("P ") }.count == 2)
        }
    }

    @Test("[W25-save-failure-leaves-nothing] 첨부 파일 이름이 없는 계획은 아무것도 넣지 않고 실패한다", .tags(.A16))
    func missingAttachmentName() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let before = try harness.rows()
            let plan = try ImportStoreHarness.plan()
            await #expect(throws: ProjectStoreError.self) {
                try await harness.store.importProject(plan, attachmentFileNames: [:])
            }
            #expect(try harness.rows() == before)
        }
    }

    @Test("[W25-thousand-revisions] revision 1,000개인 묶음도 한 번의 저장 단위로 들어가고 같은 Node는 모든 구성에서 같은 새 ID다")
    func thousandRevisions() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportStoreHarness(directory: directory)
            let plan = try ImportStoreHarness.plan { fixture in
                let template = fixture.revisions[1]
                fixture.revisions = (1...1_000).map { sequence in
                    var revision = template
                    revision["id"] = Fixture.id(10_000 + sequence).uuidString
                    revision["sequence"] = sequence
                    revision["recordedAt"] = Double(sequence)
                    revision["cause"] = sequence == 1 ? "created" : "renameNode"
                    return revision
                }
                fixture.project["currentRevisionID"] = Fixture.id(11_000).uuidString
                fixture.checkpoints = []
            }
            let savesBefore = harness.saves.next()
            try await harness.store.importProject(plan, attachmentFileNames: [:])
            #expect(harness.saves.next() == savesBefore + 2)

            let summaries = try await harness.store.revisionSummaries(projectID: plan.project.id)
            #expect(summaries.count == 1_001)
            #expect(summaries.map(\.sequence).max() == 1_001)
            let nodeIDs = try Set(plan.revisions.map { try SnapshotCodec.decode($0.snapshotData).nodes.map(\.id) })
            #expect(nodeIDs.count == 1)
        }
    }
}
