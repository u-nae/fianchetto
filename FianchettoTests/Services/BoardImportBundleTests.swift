import Foundation
import Testing
@testable import Fianchetto

/// 첨부 예시 한 줄: 명세 예시 표의 문구, manifest 변경, 묶음을 쓴 뒤의 파일 변경.
struct AttachmentCase: Sendable, CustomTestStringConvertible {
    let name: String
    var mutate: @Sendable (inout BoardImportFixture) -> Void = { _ in }
    /// (묶음 폴더, 묶음 밖 폴더)
    var arrange: @Sendable (URL, URL) throws -> Void = { _, _ in }
    var testDescription: String { name }

    static func path(_ path: String, outside: String? = nil) -> AttachmentCase {
        AttachmentCase(
            name: "X1의 path가 \"\(path)\"",
            mutate: { $0.attachments(ofCheckpoint: 0) { $0[0]["path"] = path } },
            arrange: { bundle, outsideFolder in
                guard let outside else { return }
                // 그 위치에 1,024바이트 파일이 실제로 있어도 받지 않는다.
                let file = outside == "bundle" ? bundle.appending(path: path) : outsideFolder.appending(path: outside)
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                if !FileManager.default.fileExists(atPath: file.path) { try BoardImportFixture.x1Bytes.write(to: file) }
            }
        )
    }
}

@Suite("가져오기 서비스: 묶음에서 새 Board까지 (W25)")
struct BoardImportBundleTests {
    typealias Fixture = BoardImportFixture

    private static func x1(_ bundle: URL) -> URL { bundle.appending(path: "attachments/X1.png") }

    static let attachmentProblems: [AttachmentCase] = [
        AttachmentCase(name: "attachments 폴더에 X1.png가 없다", arrange: { bundle, _ in try FileManager.default.removeItem(at: x1(bundle)) }),
        AttachmentCase(name: "묶음의 attachments가 폴더가 아니라 일반 파일이다", arrange: { bundle, _ in
            let folder = bundle.appending(path: "attachments")
            try FileManager.default.removeItem(at: folder)
            try Data("x".utf8).write(to: folder)
        }),
        AttachmentCase(name: "X1.png의 크기가 1,000바이트다", arrange: { bundle, _ in
            try Data(repeating: 1, count: 1_000).write(to: x1(bundle))
        }),
        .path("attachments/../../secret.png", outside: "secret.png"),
        .path("../X1.png", outside: "X1.png"),
        .path("/tmp/fianchetto-w25-not-read/X1.png"),
        .path("X1.png", outside: "bundle"),
        .path("attachments/sub/X1.png", outside: "bundle"),
        .path("attachments/./X1.png"),
        .path("attachments//X1.png"),
        .path("Attachments/X1.png"),
        .path("attachments/"),
        .path("attachments/.."),
        .path(""),
        AttachmentCase(name: "X1.png가 묶음 밖의 1,024바이트 파일을 가리키는 심볼릭 링크다", arrange: { bundle, outside in
            let target = outside.appending(path: "real.png")
            try Fixture.x1Bytes.write(to: target)
            try FileManager.default.removeItem(at: x1(bundle))
            try FileManager.default.createSymbolicLink(at: x1(bundle), withDestinationURL: target)
        }),
        AttachmentCase(name: "attachments가 묶음 밖 폴더를 가리키는 심볼릭 링크다", arrange: { bundle, outside in
            let folder = outside.appending(path: "elsewhere", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Fixture.x1Bytes.write(to: folder.appending(path: "X1.png"))
            let attachments = bundle.appending(path: "attachments")
            try FileManager.default.removeItem(at: attachments)
            try FileManager.default.createSymbolicLink(at: attachments, withDestinationURL: folder)
        }),
        AttachmentCase(name: "X1.png가 폴더다", arrange: { bundle, _ in
            try FileManager.default.removeItem(at: x1(bundle))
            try FileManager.default.createDirectory(at: x1(bundle), withIntermediateDirectories: false)
        }),
        AttachmentCase(name: "X1의 mediaType이 image/gif다", mutate: { $0.attachments(ofCheckpoint: 0) { $0[0]["mediaType"] = "image/gif" } }),
        AttachmentCase(
            name: "X1의 path가 attachments/X1.jpg이고 mediaType은 image/png다",
            mutate: { $0.attachments(ofCheckpoint: 0) { $0[0]["path"] = "attachments/X1.jpg" } },
            arrange: { bundle, _ in try Fixture.x1Bytes.write(to: bundle.appending(path: "attachments/X1.jpg")) }
        ),
    ]

    @Test("[W25-rejects-attachment-problems] 가져올 수 없는 첨부가 하나라도 있으면 rejected_attachment_unavailable이고 아무것도 만들지 않는다",
          .tags(.A16), arguments: attachmentProblems)
    func rejectsAttachmentProblems(_ example: AttachmentCase) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory, mutate: example.mutate)
            try example.arrange(harness.bundle, harness.bundle.deletingLastPathComponent())
            let before = try harness.rows()
            #expect(await harness.importBundle() == .rejectedAttachmentUnavailable)
            #expect(try harness.rows() == before)
            #expect(harness.attachmentEntries().isEmpty)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W25-rejects-not-a-bundle] 내보낸 묶음이 아닌 폴더는 rejected_not_a_bundle이고 저장소와 첨부 저장 폴더가 그대로다", .tags(.A16))
    func rejectsNotABundle() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = try harness.rows()
            let fileManager = FileManager.default
            func folder(_ name: String, _ build: (URL) throws -> Void) throws -> URL {
                let url = directory.appending(path: "후보/\(name)", directoryHint: .isDirectory)
                try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
                try build(url)
                return url
            }
            let candidates: [URL] = [
                try folder("비어 있다") { _ in },
                try folder("다른 파일만 있다") { try Data("x".utf8).write(to: $0.appending(path: "notes.txt")) },
                try folder("manifest.json이 폴더다") {
                    try fileManager.createDirectory(at: $0.appending(path: "manifest.json"), withIntermediateDirectories: false)
                },
                try folder("manifest.json이 심볼릭 링크다") {
                    try fileManager.createSymbolicLink(at: $0.appending(path: "manifest.json"), withDestinationURL: harness.manifestURL)
                },
                try folder("최상위가 배열이다") { try Data("[1, 2]".utf8).write(to: $0.appending(path: "manifest.json")) },
                try folder("format 칸이 없다") {
                    var object = BoardImportFixture().object
                    object["format"] = nil
                    try JSONSerialization.data(withJSONObject: object).write(to: $0.appending(path: "manifest.json"))
                },
                try folder("format이 다르다") {
                    try Fixture.manifest { $0.top["format"] = "com.example.other" }.write(to: $0.appending(path: "manifest.json"))
                },
                // 묶음을 담은 상위 폴더, 묶음의 attachments 폴더.
                harness.bundle.deletingLastPathComponent(),
                harness.bundleAttachments,
            ]
            for candidate in candidates {
                #expect(await harness.importBundle(at: candidate) == .rejectedNotABundle, "\(candidate.lastPathComponent)")
            }
            #expect(try harness.rows() == before)
            #expect(harness.attachmentEntries().isEmpty)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W25-attachments-copied] 첨부는 새 ID의 이름으로 첨부 저장 폴더에 복사되고 묶음 폴더를 지워도 남는다", .tags(.A15))
    func attachmentsCopied() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let outcome = await harness.importBundle()
            let projectID = try #require(outcome.projectID)
            #expect(outcome == .imported(projectID: projectID, name: "서비스 A", linkedItemCount: 1))

            let attachmentRow = try #require(try harness.rows().first { $0.hasPrefix("A ") })
            let fields = attachmentRow.split(separator: " ").map(String.init)
            let id = try #require(UUID(uuidString: fields[1]))
            #expect(id != Fixture.x1)
            #expect(Array(fields[3...]) == ["\(id.uuidString).png", "image/png", "1024", "0"])
            #expect(harness.attachmentEntries() == ["\(id.uuidString).png"])
            let stored = try #require(AttachmentLocation.resolve(fields[3], under: harness.attachmentsDirectory))
            #expect(try Data(contentsOf: stored) == Fixture.x1Bytes)

            try FileManager.default.removeItem(at: harness.bundle)
            #expect(try Data(contentsOf: stored) == Fixture.x1Bytes)
        }
    }

    @Test("[W25-attachment-order] 한 체크포인트의 첨부 여러 개는 순서 값 순서로 옮겨지고 형식별 확장자를 쓴다")
    func attachmentOrder() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(
                directory: directory, attachments: ["X1.png": Fixture.x1Bytes, "X2.jpg": Fixture.x2Bytes]
            ) { fixture in
                fixture.attachments(ofCheckpoint: 0) {
                    $0.insert(Fixture.attachment(Fixture.x2, "attachments/X2.jpg", "image/jpeg", 2_048, 1), at: 0)
                }
            }
            #expect(await harness.importBundle().vocabulary == "imported")
            let rows = try harness.rows().filter { $0.hasPrefix("A ") }.map { $0.split(separator: " ").map(String.init) }
            let ordered = rows.sorted { $0[6] < $1[6] }
            #expect(ordered.map { $0[4] } == ["image/png", "image/jpeg"])
            #expect(ordered.map { $0[5] } == ["1024", "2048"])
            #expect(ordered.map { $0[6] } == ["0", "1"])
            #expect(harness.attachmentEntries().map { URL(filePath: $0).pathExtension }.sorted() == ["jpg", "png"])
        }
    }

    @Test("[W25-no-attachments-folder] [W25-minimal-bundle] 첨부가 없으면 attachments 폴더가 없어도 가져오고, revision 하나뿐인 묶음은 순번 1과 2의 Board가 된다")
    func minimalBundle() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory, attachments: nil) { fixture in
                fixture.revisions = [fixture.revisions[0]]
                fixture.project["currentRevisionID"] = Fixture.revisionID(1).uuidString
                fixture.references = []
                fixture.checkpoints = []
            }
            let outcome = await harness.importBundle()
            let projectID = try #require(outcome.projectID)
            #expect(outcome == .imported(projectID: projectID, name: "서비스 A", linkedItemCount: 0))
            let summaries = try await harness.store.revisionSummaries(projectID: projectID).sorted { $0.sequence < $1.sequence }
            #expect(summaries.map(\.sequence) == [1, 2])
            #expect(summaries.map(\.cause) == [.created, .imported])
            #expect(try await harness.store.currentSnapshot(projectID: projectID).nodes.isEmpty)
            // 첨부가 없으면 첨부 저장 폴더도 만들지 않는다.
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W25-same-bundle-twice] 같은 묶음을 두 번 가져오면 ID가 하나도 겹치지 않는 Board 둘이 생기고 첨부 파일도 둘이다")
    func sameBundleTwice() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = Set(try harness.rows())
            let first = try #require(await harness.importBundle().projectID)
            let afterFirst = Set(try harness.rows())
            let second = try #require(await harness.importBundle().projectID)
            let afterSecond = Set(try harness.rows())
            #expect(first != second)
            func ids(_ rows: Set<String>) -> Set<String> { Set(rows.map { String($0.split(separator: " ")[1]) }) }
            let firstIDs = ids(afterFirst.subtracting(before)), secondIDs = ids(afterSecond.subtracting(afterFirst))
            #expect(firstIDs.count == secondIDs.count)
            #expect(firstIDs.isDisjoint(with: secondIDs))
            #expect(harness.attachmentEntries().count == 2)
            #expect(afterSecond.filter { $0.hasPrefix("P ") }.count == 3)
        }
    }

    @Test("[W25-does-not-touch-targets] 가져오는 동안 묶음 폴더와 연결 대상은 그대로이고 쓰기는 첨부 저장 폴더 안에서만 일어난다", .tags(.A15))
    func doesNotTouchTargets() async throws {
        try await withTemporaryDirectoryAsync { directory in
            // 묶음이 기록한 경로에 실제 폴더가 있어도 건드리지 않는다.
            let target = directory.appending(path: "대상/api", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try Data("source".utf8).write(to: target.appending(path: "main.swift"))
            let harness = try ImportHarness(directory: directory) { fixture in
                fixture.references[0]["initialPath"] = target.path
                fixture.references[0]["lastResolvedPath"] = target.path
            }
            let bundleBefore = try ImportHarness.fingerprint(harness.bundle)
            let targetBefore = try ImportHarness.fingerprint(target.deletingLastPathComponent())
            #expect(await harness.importBundle().vocabulary == "imported")
            #expect(try ImportHarness.fingerprint(harness.bundle) == bundleBefore)
            #expect(try ImportHarness.fingerprint(target.deletingLastPathComponent()) == targetBefore)
            let root = harness.attachmentsDirectory.standardizedFileURL.path
            #expect(!harness.files.writes.isEmpty)
            #expect(harness.files.writes.allSatisfy { $0.standardizedFileURL.path.hasPrefix(root) })
            // 서비스에는 접근 정보를 만들거나 해석하는 의존이 없다. 가져온 참조에는 접근 정보가 없다.
            #expect(try harness.rows().filter { $0.hasPrefix("F ") && $0.contains(target.path) }.allSatisfy { $0.contains("  ") })
        }
    }

    @Test("[W25-attachment-copy-failure-cleans] 첨부를 복사하다 실패하면 새 Board가 생기지 않고 복사하던 파일도 남지 않는다", .tags(.A16), arguments: [
        ["step": "read", "outcome": "failed_read"], ["step": "write", "outcome": "failed_save"],
        ["step": "directory", "outcome": "failed_save"],
    ])
    func copyFailure(_ example: [String: String]) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(
                directory: directory, attachments: ["X1.png": Fixture.x1Bytes, "X2.jpg": Fixture.x2Bytes]
            ) { fixture in
                fixture.attachments(ofCheckpoint: 0) { $0.append(Fixture.attachment(Fixture.x2, "attachments/X2.jpg", "image/jpeg", 2_048, 1)) }
            }
            let before = try harness.rows()
            switch example["step"] {
            case "read": harness.files.fail(.attachmentRead, atCall: 2)
            case "write": harness.files.fail(.attachmentWrite, atCall: 2)
            default: harness.files.fail(.ensureDirectory)
            }
            #expect(await harness.importBundle().vocabulary == example["outcome"])
            #expect(try harness.rows() == before)
            #expect(harness.attachmentEntries().isEmpty)
        }
    }

    @Test("[W25-save-failure-leaves-nothing] 저장소 커밋이 실패하면 새 Board가 없고 복사한 첨부도 남지 않는다", .tags(.A16))
    func saveFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = try harness.rows()
            harness.stored.fault.failNext()
            #expect(await harness.importBundle() == .failedSave)
            #expect(try harness.rows() == before)
            #expect(harness.attachmentEntries().isEmpty)
            // 다시 가져오면 Board 하나, 첨부 파일 하나만 생긴다.
            #expect(await harness.importBundle().vocabulary == "imported")
            #expect(try harness.rows().filter { $0.hasPrefix("P ") }.count == 2)
            #expect(harness.attachmentEntries().count == 1)
        }
    }

    @Test("[W25-cleanup-failure-no-board] 실패 뒤 복사한 첨부를 지우는 것까지 실패해도 새 Board는 없고 남은 파일은 어느 레코드도 가리키지 않는다",
          .tags(.A16))
    func cleanupFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = try harness.rows()
            harness.stored.fault.failNext()
            harness.files.failAlways(.remove)
            #expect(await harness.importBundle() == .failedSave)
            let after = try harness.rows()
            #expect(after == before)
            let left = harness.attachmentEntries()
            #expect(left.count == 1)
            #expect(!after.contains { row in row.hasPrefix("A ") && left.contains { row.contains($0) } })
        }
    }

    @Test("[W25-save-failure-leaves-nothing] 첨부 저장 폴더에 같은 이름의 파일이 이미 있으면 덮어쓰거나 지우지 않고 failed_save다", .tags(.A16))
    func existingFileKept() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            // 이 하네스의 ID 생성기가 첨부에 줄 ID를 미리 구한다(같은 순서로 ID를 낸다).
            let plan = try ImportStoreHarness.plan()
            let name = "\(plan.checkpoints[0].attachments[0].id.uuidString).png"
            try FileManager.default.createDirectory(at: harness.attachmentsDirectory, withIntermediateDirectories: true)
            let existing = harness.attachmentsDirectory.appending(path: name)
            try Data("someone else".utf8).write(to: existing)
            let before = try harness.rows()
            #expect(await harness.importBundle() == .failedSave)
            #expect(try Data(contentsOf: existing) == Data("someone else".utf8))
            #expect(try harness.rows() == before)
        }
    }

    @Test("[W25-failure-leaves-existing-data] 어떤 거부나 실패에서도 기존 Board·묶음 폴더·연결 대상은 그대로다", .tags(.A16), arguments: [
        ImportInputs("not_a_bundle", "valid", "available", "saved", "rejected_not_a_bundle"),
        ImportInputs("unsupported_version", "valid", "available", "saved", "rejected_unsupported_version"),
        ImportInputs("readable", "invalid", "available", "saved", "rejected_damaged_bundle"),
        ImportInputs("readable", "valid", "unavailable", "saved", "rejected_attachment_unavailable"),
        ImportInputs("readable", "valid", "check_failed", "saved", "failed_read"),
        ImportInputs("readable", "valid", "available", "save_failed", "failed_save"),
    ])
    func failureLeavesExistingData(_ inputs: ImportInputs) async throws {
        try await withTemporaryDirectoryAsync { directory in
            // "기존"의 Bishop이 가리키는 실제 폴더.
            let target = directory.appending(path: "기존 대상/docs", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try Data("notes".utf8).write(to: target.appending(path: "readme.md"))
            let harness = try inputs.harness(in: directory)
            let rowsBefore = try harness.rows()
            let bundleBefore = try ImportHarness.fingerprint(harness.bundle)
            let targetBefore = try ImportHarness.fingerprint(target.deletingLastPathComponent())

            #expect(await harness.importBundle().vocabulary == inputs.outcome)
            // 기존 Board의 레코드(접근 정보·마지막 확인 경로 포함)가 그대로이고 주인 없는 레코드도 생기지 않았다.
            #expect(try harness.rows() == rowsBefore)
            #expect(rowsBefore.contains { $0.hasPrefix("F ") && $0.contains(ImportStoreHarness.existingAccess.base64EncodedString()) })
            #expect(try ImportHarness.fingerprint(harness.bundle) == bundleBefore)
            #expect(try ImportHarness.fingerprint(target.deletingLastPathComponent()) == targetBefore)
        }
    }

    @Test("[W25-roundtrip-from-export] [W25-unknown-values-preserved] W24 내보내기로 만든 묶음을 가져오면 ID만 다르고 값과 관계가 원본과 같으며 다시 내보내도 같다",
          .tags(.A15))
    func roundtrip() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let attachmentID = fixedID(851)
            let bytes = Data(repeating: 0x42, count: 300)
            let source = try ExportHarness(directory: directory.appending(path: "원본")) { seed in
                try seed.attach(attachmentID, to: ExportSeed.c1, bytes: bytes, relativePath: "\(attachmentID.uuidString).png")
                // 앱이 모르는 용도 값과 모르는 칸이 든 구성 기록.
                let revision = try seed.revision(2)
                var object = try #require(JSONSerialization.jsonObject(with: revision.snapshotData) as? [String: Any])
                var nodes = try #require(object["nodes"] as? [[String: Any]])
                nodes[0]["purpose"] = "blueprint"
                nodes[0]["futureField"] = ["items": [1, 2]]
                object["nodes"] = nodes
                object["futureNote"] = "keep"
                revision.snapshotData = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
            }
            let sourceRowsBefore = try source.storeRows()
            let exported = try #require(await source.export().bundle)
            let original = try source.manifest(in: exported)

            let harness = try ImportHarness(directory: directory.appending(path: "받는 저장소"))
            let projectID = try #require(await harness.importBundle(at: exported).projectID)
            #expect(try source.storeRows() == sourceRowsBefore)

            // 가져온 Board를 다시 내보내 원본 묶음과 견준다.
            let again = BoardExportService(
                store: harness.store, files: FoundationExportFileSystem(), attachmentsDirectory: harness.attachmentsDirectory,
                now: { ExportHarness.exportedAt }, makeID: BoardImportFixture.sequentialIDs()
            )
            let destination = directory.appending(path: "다시 내보낸 곳", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
            let reexported = try #require(await again.export(projectID: projectID, to: destination).bundle)
            let copy = try BoardExportManifest.decode(Data(contentsOf: reexported.appending(path: "manifest.json")))

            #expect(copy.project.id != original.project.id)
            #expect(copy.project.origin == .init(kind: "import", projectID: original.project.id, revisionID: original.project.currentRevisionID))
            #expect(copy.revisions.count == original.revisions.count + 1)
            let revisionMap = Dictionary(uniqueKeysWithValues: zip(original.revisions.map(\.id), copy.revisions.map(\.id)))
            func stripped(_ value: JSONValue) -> JSONValue {
                guard case var .object(fields) = value, case let .array(nodes) = fields["nodes"] else { return value }
                fields["nodes"] = .array(nodes.map { node in
                    guard case var .object(node) = node else { return node }
                    for key in ["id", "parentID", "referenceID"] { node[key] = nil }
                    return .object(node)
                })
                return .object(fields)
            }
            for (old, new) in zip(original.revisions, copy.revisions) {
                #expect(new.id != old.id)
                #expect(new.sequence == old.sequence && new.recordedAt == old.recordedAt && new.cause == old.cause)
                #expect(new.projectName == old.projectName && new.snapshotSchemaVersion == old.snapshotSchemaVersion)
                #expect(new.restoredFromRevisionID == old.restoredFromRevisionID.flatMap { revisionMap[$0] })
                #expect(stripped(new.snapshot) == stripped(old.snapshot))
            }
            #expect(copy.revisions.last?.cause == "imported")
            #expect(copy.project.currentRevisionID == copy.revisions.last?.id)
            // 모르는 값이 다시 내보낸 묶음에도 그대로 있다.
            guard case let .object(second) = copy.revisions[1].snapshot, case let .array(nodes) = second["nodes"],
                  case let .object(node) = nodes.first else {
                Issue.record("snapshot shape")
                return
            }
            #expect(second["futureNote"] == .string("keep"))
            #expect(node["purpose"] == .string("blueprint"))
            #expect(node["futureField"] == .object(["items": .array([.int(1), .int(2)])]))

            func paths(_ references: [BoardExportManifest.Reference]) -> [[String?]] {
                references.map { [$0.kind, $0.initialPath, $0.lastResolvedPath] }.sorted { "\($0)" < "\($1)" }
            }
            #expect(paths(copy.references) == paths(original.references))
            #expect(Set(copy.references.map(\.id)).isDisjoint(with: original.references.map(\.id)))
            #expect(copy.checkpoints.count == original.checkpoints.count)
            for (old, new) in zip(original.checkpoints, copy.checkpoints) {
                #expect(new.id != old.id)
                #expect(new.revisionID == revisionMap[old.revisionID])
                #expect(new.title == old.title && new.progressNote == old.progressNote && new.nextSteps == old.nextSteps)
                #expect(new.createdAt == old.createdAt)
                #expect(new.attachments.map(\.mediaType) == old.attachments.map(\.mediaType))
                #expect(new.attachments.map(\.byteCount) == old.attachments.map(\.byteCount))
            }
            let copiedFile = try #require(copy.checkpoints.flatMap(\.attachments).first)
            #expect(try Data(contentsOf: reexported.appending(path: copiedFile.path)) == bytes)
        }
    }
}
