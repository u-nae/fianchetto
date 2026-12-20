import Foundation
import SwiftData
import Testing
@testable import Fianchetto

/// 내보내기 묶음의 내용(W24, A15): 고른 위치에 생기는 것, manifest의 값, 첨부 복사, 그리고 내보내기가 아무것도 바꾸지 않는다는 것.
@Suite("Board 내보내기 묶음 내용 (W24)")
struct BoardExportBundleTests {
    static let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x01, 0x02, 0x03])
    static let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x10, 0x20, 0x30, 0x40, 0x50])
    static let x1 = fixedID(851), x2 = fixedID(852), x3 = fixedID(853)

    @Test("[W24-export-writes-bundle] 고른 위치 안에 묶음 폴더 하나가 생기고 manifest.json과 attachments만 있다", .tags(.A15))
    func writesBundle() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let outcome = await harness.export()
            #expect(outcome == .exported(bundle: harness.bundle))
            #expect(try harness.entries(harness.destination) == ["서비스 A 내보내기"])
            #expect(try harness.entries(harness.bundle) == ["attachments", "manifest.json"])
            let manifest = try harness.manifest(in: harness.bundle)
            #expect(manifest.format == "fianchetto.board-export")
            #expect(manifest.formatVersion == 1)
            #expect(manifest.exportedAt == ExportHarness.exportedAt)
            #expect(harness.files.calledOnMainThread.allSatisfy { !$0 })
        }
    }

    @Test("[W24-bundle-folder-name] 같은 이름의 항목이 있으면 덮어쓰지 않고 처음 비어 있는 번호를 붙인다")
    func folderNameCollision() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let existing = harness.destination.appending(path: "서비스 A 내보내기")
            try FileManager.default.createDirectory(at: existing, withIntermediateDirectories: false)
            try Data("원래 것".utf8).write(to: existing.appending(path: "메모.txt"))

            let second = await harness.export()
            #expect(second.bundle?.lastPathComponent == "서비스 A 내보내기 2")
            try FileManager.default.removeItem(at: try #require(second.bundle))
            try Data("파일".utf8).write(to: harness.destination.appending(path: "서비스 A 내보내기 2"))

            let third = await harness.export()
            #expect(third.bundle?.lastPathComponent == "서비스 A 내보내기 3")
            #expect(try harness.entries(harness.destination) == ["서비스 A 내보내기", "서비스 A 내보내기 2", "서비스 A 내보내기 3"])
            #expect(try harness.entries(existing) == ["메모.txt"])
            #expect(try Data(contentsOf: existing.appending(path: "메모.txt")) == Data("원래 것".utf8))
            #expect(try Data(contentsOf: harness.destination.appending(path: "서비스 A 내보내기 2")) == Data("파일".utf8))
        }
    }

    @Test("[W24-manifest-project-fields] project는 저장된 ID·생성 시각·현재 revision ID를 담고 없는 값은 키를 두지 않는다", .tags(.A15))
    func projectFields() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let bundle = try #require(await harness.export().bundle)
            let project = try harness.manifest(in: bundle).project
            #expect(project.id == ExportSeed.projectID)
            #expect(project.createdAt == ExportSeed.createdAt)
            #expect(project.currentRevisionID == ExportSeed.revisionIDs[4])
            let object = try #require(try harness.manifestObject(in: bundle)["project"] as? [String: Any])
            #expect(Set(object.keys) == ["id", "createdAt", "currentRevisionID"])
            #expect(object["id"] as? String == ExportSeed.projectID.uuidString)
        }
    }

    @Test("[W24-manifest-origin] 출처가 있는 Board는 종류·원본 Project ID·원본 revision ID를 담는다")
    func origin() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let copyID = fixedID(860), copyRevision = fixedID(861)
            let harness = try ExportHarness(directory: directory) { seed in
                try seed.store.insert(ProjectRecord(
                    id: copyID, createdAt: date(300), currentRevisionID: copyRevision, archivedAt: nil,
                    origin: ProjectOrigin(kind: .duplicate, sourceProjectID: ExportSeed.projectID, sourceRevisionID: ExportSeed.revisionIDs[2])
                ))
                var snapshot = ExportSeed.snapshots[2]
                snapshot.projectName = "서비스 A 사본"
                try seed.store.insertRevision(RevisionDraft(
                    id: copyRevision, projectID: copyID, sequence: 1, recordedAt: date(300), cause: .duplicated, snapshot: snapshot
                ))
            }
            let bundle = try #require(await harness.export(copyID).bundle)
            #expect(bundle.lastPathComponent == "서비스 A 사본 내보내기")
            let manifest = try harness.manifest(in: bundle)
            #expect(manifest.project.origin == .init(kind: "duplicate", projectID: ExportSeed.projectID, revisionID: ExportSeed.revisionIDs[2]))
            #expect(manifest.revisions.map(\.cause) == ["duplicated"])
            // 원본과 참조를 함께 쓴다(0036).
            #expect(manifest.references.map(\.id) == [ExportSeed.r2])
            #expect(manifest.checkpoints.isEmpty)
        }
    }

    @Test("[W24-manifest-revisions-complete] revisions는 순번 순서로 저장된 값을 그대로 옮긴다", .tags(.A15))
    func revisions() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let bundle = try #require(await harness.export().bundle)
            let revisions = try harness.manifest(in: bundle).revisions
            #expect(revisions.map(\.sequence) == [1, 2, 3, 4, 5])
            #expect(revisions.map(\.id) == ExportSeed.revisionIDs)
            #expect(revisions.map(\.recordedAt) == (0..<5).map { date(Double($0) * 10 + 0.125) })
            #expect(revisions.map(\.cause) == ExportSeed.causeTexts)
            #expect(revisions.map(\.restoredFromRevisionID) == [nil, nil, nil, nil, ExportSeed.revisionIDs[1]])
            #expect(revisions.allSatisfy { $0.projectName == ExportSeed.boardName && $0.snapshotSchemaVersion == 2 })
            for (index, revision) in revisions.enumerated() {
                let data = try JSONEncoder().encode(revision.snapshot)
                #expect(try SnapshotCodec.decode(data) == ExportSeed.snapshots[index])
                #expect(try SnapshotCodec.decode(data) == (try await harness.store.snapshot(revisionID: revision.id)))
                guard case let .object(fields) = revision.snapshot else {
                    Issue.record("구성 기록이 객체가 아니다")
                    continue
                }
                #expect(fields["projectName"] == .string(revision.projectName))
                #expect(fields["schemaVersion"] == .int(revision.snapshotSchemaVersion))
            }
        }
    }

    @Test("[W24-manifest-references-without-access-data] references는 쓰인 참조를 모두 담고 접근 정보를 담지 않는다", .tags(.A15))
    func references() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let bundle = try #require(await harness.export().bundle)
            #expect(try harness.manifest(in: bundle).references == [
                .init(id: ExportSeed.r1, kind: "folder", initialPath: "/dev/api", lastResolvedPath: "/dev/api-moved"),
                .init(id: ExportSeed.r2, kind: "folder", initialPath: "/dev/api-v2", lastResolvedPath: nil),
            ])
            let objects = try #require(try harness.manifestObject(in: bundle)["references"] as? [[String: Any]])
            #expect(Set(objects[0].keys) == ["id", "kind", "initialPath", "lastResolvedPath"])
            #expect(Set(objects[1].keys) == ["id", "kind", "initialPath"])
            let data = try Data(contentsOf: bundle.appending(path: "manifest.json"))
            let text = try #require(String(data: data, encoding: .utf8))
            for bookmark in [ExportSeed.bookmarkR1, ExportSeed.bookmarkR2] {
                #expect(!text.contains(bookmark.base64EncodedString()))
                #expect(data.range(of: bookmark) == nil)
            }
        }
    }

    @Test("[W24-manifest-checkpoints] checkpoints는 연결 revision·제목·메모·다음 할 일·저장 시각을 그대로 담는다", .tags(.A15))
    func checkpoints() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let bundle = try #require(await harness.export().bundle)
            #expect(try harness.manifest(in: bundle).checkpoints == [
                .init(
                    id: ExportSeed.c1, revisionID: ExportSeed.revisionIDs[1], title: "1차 완료", progressNote: "토큰 갱신까지 끝냄\n둘째 줄",
                    nextSteps: "권한 화면 연결", createdAt: date(100.5), attachments: []
                ),
                .init(
                    id: ExportSeed.c2, revisionID: ExportSeed.revisionIDs[3], title: "교체 후", progressNote: "", nextSteps: "",
                    createdAt: date(200), attachments: []
                ),
            ])
        }
    }

    @Test("[W24-zero-attachments-bundle-shape] 첨부가 없으면 attachments 폴더는 비어 있고 체크포인트마다 빈 목록을 담는다")
    func zeroAttachments() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory)
            let bundle = try #require(await harness.export().bundle)
            #expect(try harness.entries(bundle.appending(path: "attachments")).isEmpty)
            let checkpoints = try #require(try harness.manifestObject(in: bundle)["checkpoints"] as? [[String: Any]])
            #expect(checkpoints.count == 2)
            #expect(checkpoints.allSatisfy { ($0["attachments"] as? [Any])?.isEmpty == true })
        }
    }

    @Test("[W24-attachments-copied-bytes] 첨부는 '<ID>.png|jpg'로 바이트 그대로 복사되고 원본은 그대로다", .tags(.A15))
    func attachments() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory) { seed in
                try seed.attach(Self.x1, to: ExportSeed.c1, mediaType: "image/png", bytes: Self.png, relativePath: "c1/one.png")
                try seed.attach(Self.x2, to: ExportSeed.c1, mediaType: "image/jpeg", bytes: Self.jpeg, relativePath: "c1/two.jpg")
                // 같은 파일을 가리키는 다른 첨부도 따로 복사된다.
                try seed.attach(Self.x3, to: ExportSeed.c2, mediaType: "image/png", bytes: Self.png, relativePath: "c1/one.png")
            }
            let bundle = try #require(await harness.export().bundle)
            let folder = bundle.appending(path: "attachments")
            let names = ["\(Self.x1.uuidString).png", "\(Self.x2.uuidString).jpg", "\(Self.x3.uuidString).png"]
            #expect(try harness.entries(folder) == names.sorted())
            #expect(try Data(contentsOf: folder.appending(path: names[0])) == Self.png)
            #expect(try Data(contentsOf: folder.appending(path: names[1])) == Self.jpeg)
            #expect(try Data(contentsOf: folder.appending(path: names[2])) == Self.png)

            let checkpoints = try harness.manifest(in: bundle).checkpoints
            #expect(checkpoints[0].attachments == [
                .init(id: Self.x1, path: "attachments/\(names[0])", mediaType: "image/png", byteCount: Self.png.count, order: 0),
                .init(id: Self.x2, path: "attachments/\(names[1])", mediaType: "image/jpeg", byteCount: Self.jpeg.count, order: 1),
            ])
            #expect(checkpoints[1].attachments == [
                .init(id: Self.x3, path: "attachments/\(names[2])", mediaType: "image/png", byteCount: Self.png.count, order: 0),
            ])
            #expect(try Data(contentsOf: harness.attachmentsDirectory.appending(path: "c1/one.png")) == Self.png)
            #expect(try Data(contentsOf: harness.attachmentsDirectory.appending(path: "c1/two.jpg")) == Self.jpeg)
            #expect(try harness.entries(harness.attachmentsDirectory.appending(path: "c1")) == ["one.png", "two.jpg"])
        }
    }

    @Test("[W24-archived-board-exports] 보관된 Board도 내보내고 보관 시각을 담으며 보관 상태는 그대로다")
    func archivedBoard() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let archivedAt = date(500.75)
            let harness = try ExportHarness(directory: directory) { seed in
                try seed.project().archivedAt = archivedAt
            }
            let before = try harness.storeRows()
            let bundle = try #require(await harness.export().bundle)
            let manifest = try harness.manifest(in: bundle)
            #expect(manifest.project.archivedAt == archivedAt)
            #expect(manifest.revisions.count == 5)
            #expect(try await harness.store.project(ExportSeed.projectID)?.archivedAt == archivedAt)
            #expect(try harness.storeRows() == before)
        }
    }

    @Test("[W24-export-changes-nothing-in-store] 내보내기는 revision을 만들지 않고 저장소를 바꾸지 않는다")
    func storeUnchanged() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory) { seed in
                try seed.attach(Self.x1, to: ExportSeed.c1, bytes: Self.png)
            }
            let before = try harness.storeRows()
            #expect(before.count == 11)
            #expect(await harness.export().bundle != nil)
            #expect(try harness.storeRows() == before)
            #expect(try await harness.store.revisionSummaries(projectID: ExportSeed.projectID).count == 5)
            #expect(try await harness.store.project(ExportSeed.projectID)?.currentRevisionID == ExportSeed.revisionIDs[4])
        }
    }

    @Test("[W24-export-no-target-access] 내보내기는 연결 대상에 접근하지 않고 쓰기 위치 접근을 저장하지 않는다")
    func noTargetAccess() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let target = directory.appending(path: "대상/api", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            let file = target.appending(path: "main.swift")
            try Data("원본".utf8).write(to: file)
            let harness = try ExportHarness(directory: directory) { seed in
                let reference = try seed.reference(ExportSeed.r1)
                reference.initialPath = target.path
                reference.lastResolvedPath = target.path
            }
            func state() throws -> [String] {
                let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
                return [
                    try harness.entries(target).joined(separator: ","), String(decoding: try Data(contentsOf: file), as: UTF8.self),
                    String(describing: attributes[.modificationDate]),
                    String(describing: try FileManager.default.attributesOfItem(atPath: target.path)[.modificationDate]),
                ]
            }
            let targetBefore = try state()
            let rowsBefore = try harness.storeRows()
            let storeFolderBefore = try harness.entries(harness.storeURL.deletingLastPathComponent())

            let bundle = try #require(await harness.export().bundle)

            #expect(try state() == targetBefore)
            // 접근 정보와 마지막 확인 경로, 참조 레코드 수가 그대로다(쓰기 위치 접근을 저장하지 않는다).
            #expect(try harness.storeRows() == rowsBefore)
            #expect(try await harness.store.referenceCount() == 2)
            #expect(try harness.entries(harness.storeURL.deletingLastPathComponent()) == storeFolderBefore)
            // 쓴 곳은 모두 고른 위치 안이고, 읽은 파일은 없다(첨부가 없다).
            let root = harness.destination.standardizedFileURL.path + "/"
            #expect(!harness.files.writes.isEmpty)
            #expect(harness.files.writes.allSatisfy { $0.standardizedFileURL.path.hasPrefix(root) })
            #expect(harness.files.reads.isEmpty)
            #expect(try harness.manifest(in: bundle).references.first?.initialPath == target.path)
        }
    }
}
