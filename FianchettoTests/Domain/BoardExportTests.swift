import Foundation
import Testing
@testable import Fianchetto

/// 묶음 형식 버전 1(0039)과 읽을 수 있는지의 순수 판정, 묶음 폴더 이름 규칙.
@Suite("Board 내보내기 형식과 판정 (W24)")
struct BoardExportTests {
    static let projectID = fixedID(900)
    static let r1 = fixedID(911), r2 = fixedID(912)
    static let refA = fixedID(921), refB = fixedID(922)
    static let exportedAt = Date(timeIntervalSinceReferenceDate: 820_000_000.5)

    static func snapshotData(_ name: String = "서비스 A", nodes: [ConfigurationNode] = []) -> Data {
        try! SnapshotCodec.encode(ConfigurationSnapshot(projectName: name, nodes: nodes))
    }

    static func revision(
        _ id: UUID, _ sequence: Int, at recordedAt: Date = Date(timeIntervalSinceReferenceDate: 810_000_000),
        cause: String = "created", restoredFrom: UUID? = nil, name: String = "서비스 A", version: Int = 2, data: Data? = nil
    ) -> BoardExportSource.StoredRevision {
        .init(
            id: id, sequence: sequence, recordedAt: recordedAt, causeText: cause, restoredFromRevisionID: restoredFrom,
            projectName: name, snapshotSchemaVersion: version, snapshotData: data ?? snapshotData(name)
        )
    }

    static func source(
        revisions: [BoardExportSource.StoredRevision] = [revision(r1, 1)],
        references: [ResourceReferenceRecord] = [], checkpoints: [CheckpointRecord] = [], current: UUID = r1
    ) -> BoardExportSource {
        BoardExportSource(
            project: ProjectRecord(
                id: projectID, createdAt: Date(timeIntervalSinceReferenceDate: 800_000_000), currentRevisionID: current,
                archivedAt: nil, origin: nil
            ),
            revisions: revisions, references: references, checkpoints: checkpoints
        )
    }

    static func reference(_ id: UUID, _ path: String) -> ResourceReferenceRecord {
        ResourceReferenceRecord(id: id, initialPath: path, kind: .folder, bookmarkData: Data("bookmark".utf8), lastResolvedPath: nil)
    }

    static func checkpoint(_ id: UUID, on revisionID: UUID = r1, at createdAt: Date, attachments: [AttachmentRecord] = []) -> CheckpointRecord {
        CheckpointRecord(
            id: id, revisionID: revisionID, title: "1차 완료", progressNote: "메모", nextSteps: "다음",
            createdAt: createdAt, attachments: attachments
        )
    }

    static func readyPlan(_ source: BoardExportSource) -> BoardExportPlan? {
        if case let .ready(plan) = BoardExportPlanner.plan(source, exportedAt: exportedAt) { plan } else { nil }
    }

    static func jsonObject(_ data: Data) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: 형식

    @Test("[W24-manifest-times-lossless] 시각은 1밀리초보다 작은 차이까지 그대로 읽힌다")
    func timesRoundTrip() throws {
        let recorded = Date(timeIntervalSinceReferenceDate: 812_345_678.123_456_7)
        let saved = Date(timeIntervalSinceReferenceDate: 812_345_678.123_756_7)
        let source = Self.source(
            revisions: [Self.revision(Self.r1, 1, at: recorded)],
            checkpoints: [Self.checkpoint(fixedID(931), at: saved)]
        )
        let plan = try #require(Self.readyPlan(source))
        let decoded = try BoardExportManifest.decode(plan.manifest.encoded())
        #expect(decoded.revisions[0].recordedAt == recorded)
        #expect(decoded.checkpoints[0].createdAt == saved)
        #expect(decoded.revisions[0].recordedAt < decoded.checkpoints[0].createdAt)
        #expect(decoded.exportedAt == Self.exportedAt)
        #expect(decoded == plan.manifest)
    }

    @Test("[W24-manifest-deterministic] 같은 원본과 같은 시각이면 바이트가 같고 시각·UUID·목록 순서가 형식대로다")
    func deterministicBytes() throws {
        let node = SnapshotFixtures.folder(fixedID(1), "api", order: 0, reference: Self.refA, path: "/dev/api")
        let other = SnapshotFixtures.folder(fixedID(2), "web", order: 1, reference: Self.refB, path: "/dev/web")
        let sameTime = Date(timeIntervalSinceReferenceDate: 811_000_000)
        let source = Self.source(
            revisions: [Self.revision(Self.r1, 1, data: Self.snapshotData(nodes: [node, other]))],
            references: [Self.reference(Self.refB, "/dev/web"), Self.reference(Self.refA, "/dev/api")],
            checkpoints: [
                Self.checkpoint(fixedID(933), at: sameTime.addingTimeInterval(10)),
                Self.checkpoint(fixedID(932), at: sameTime),
                Self.checkpoint(fixedID(931), at: sameTime),
            ]
        )
        let first = try #require(Self.readyPlan(source))
        let second = try #require(Self.readyPlan(source))
        let bytes = try first.manifest.encoded()
        #expect(try second.manifest.encoded() == bytes)

        #expect(first.manifest.references.map(\.id) == [Self.refA, Self.refB])
        #expect(first.manifest.checkpoints.map(\.id) == [fixedID(931), fixedID(932), fixedID(933)])

        let object = try Self.jsonObject(bytes)
        #expect(object["exportedAt"] is NSNumber)
        #expect((object["exportedAt"] as? NSNumber)?.doubleValue == Self.exportedAt.timeIntervalSinceReferenceDate)
        #expect(object["format"] as? String == "fianchetto.board-export")
        #expect(object["formatVersion"] as? Int == 1)
        let project = try #require(object["project"] as? [String: Any])
        #expect(project["id"] as? String == Self.projectID.uuidString)
        #expect(project["id"] as? String == (project["id"] as? String)?.uppercased())

        let text = try #require(String(data: bytes, encoding: .utf8))
        #expect(text.contains("\n  \"checkpoints\" : ["))
        #expect(text.contains("/dev/api"))
        #expect(!text.contains("\\/"))
        let topLevelKeys = text.split(separator: "\n").filter { $0.hasPrefix("  \"") }.map { $0.split(separator: "\"")[1] }
        #expect(topLevelKeys == ["checkpoints", "exportedAt", "format", "formatVersion", "project", "references", "revisions"])
    }

    @Test("[W24-manifest-snapshot-preserves-unknown] 용도의 모르는 값과 모르는 칸이 값까지 그대로 남는다")
    func snapshotKeepsUnknownValues() throws {
        let json = """
        {"schemaVersion":2,"projectName":"서비스 A","nodes":[{"id":"\(fixedID(1).uuidString)","kind":"folder","displayName":"api",\
        "sortIndex":0,"referenceID":"\(Self.refA.uuidString)","recordedPath":"/dev/api","purpose":"archive-box",\
        "futureField":{"a":[1,"둘",2.5,true,null]}}],"futureTop":"보존"}
        """
        let source = Self.source(
            revisions: [Self.revision(Self.r1, 1, data: Data(json.utf8))], references: [Self.reference(Self.refA, "/dev/api")]
        )
        let plan = try #require(Self.readyPlan(source))
        let decoded = try BoardExportManifest.decode(plan.manifest.encoded())
        guard case let .object(snapshot) = decoded.revisions[0].snapshot, case let .array(nodes)? = snapshot["nodes"],
              case let .object(node)? = nodes.first else {
            Issue.record("구성 기록이 객체로 들어가지 않았다")
            return
        }
        #expect(node["purpose"] == .string("archive-box"))
        #expect(node["futureField"] == .object(["a": .array([.int(1), .string("둘"), .double(2.5), .bool(true), .null])]))
        #expect(snapshot["futureTop"] == .string("보존"))
        #expect(snapshot["schemaVersion"] == .int(2))
    }

    @Test("[W24-minimal-board-empty-lists] revision 하나뿐인 Board는 references·checkpoints를 빈 목록으로 담고 없는 값은 키를 두지 않는다")
    func minimalBoard() throws {
        let plan = try #require(Self.readyPlan(Self.source()))
        #expect(plan.boardName == "서비스 A")
        #expect(plan.attachments.isEmpty)
        let object = try Self.jsonObject(plan.manifest.encoded())
        #expect((object["references"] as? [Any])?.isEmpty == true)
        #expect((object["checkpoints"] as? [Any])?.isEmpty == true)
        let project = try #require(object["project"] as? [String: Any])
        #expect(Set(project.keys) == ["id", "createdAt", "currentRevisionID"])
        let revisions = try #require(object["revisions"] as? [[String: Any]])
        #expect(revisions.count == 1)
        #expect(Set(revisions[0].keys) == ["id", "sequence", "recordedAt", "cause", "projectName", "snapshotSchemaVersion", "snapshot"])
    }

    @Test("첨부는 순서대로 'attachments/<ID>.png|jpg' 경로와 복사 계획을 얻는다")
    func attachmentPlan() throws {
        let png = AttachmentRecord(id: fixedID(941), relativePath: "a/one.png", mediaType: "image/png", byteCount: 11)
        let jpeg = AttachmentRecord(id: fixedID(942), relativePath: "two.jpg", mediaType: "image/jpeg", byteCount: 22)
        let source = Self.source(checkpoints: [Self.checkpoint(fixedID(931), at: Self.exportedAt, attachments: [png, jpeg])])
        let plan = try #require(Self.readyPlan(source))
        #expect(plan.attachments == [
            .init(id: png.id, storedRelativePath: "a/one.png", byteCount: 11, bundleFileName: "\(png.id.uuidString).png"),
            .init(id: jpeg.id, storedRelativePath: "two.jpg", byteCount: 22, bundleFileName: "\(jpeg.id.uuidString).jpg"),
        ])
        #expect(plan.manifest.checkpoints[0].attachments == [
            .init(id: png.id, path: "attachments/\(png.id.uuidString).png", mediaType: "image/png", byteCount: 11, order: 0),
            .init(id: jpeg.id, path: "attachments/\(jpeg.id.uuidString).jpg", mediaType: "image/jpeg", byteCount: 22, order: 1),
        ])
    }

    // MARK: 판정

    enum Unreadable: String, CaseIterable, Sendable {
        case damagedBytes, unsupportedVersion, missingReference, currentPointerOutside, restoreSourceOutside, nameMismatch, versionMismatch

        var source: BoardExportSource {
            switch self {
            case .damagedBytes:
                return BoardExportTests.source(revisions: [BoardExportTests.revision(r1, 1, data: Data("x".utf8))])
            case .unsupportedVersion:
                let json = #"{"schemaVersion":3,"projectName":"서비스 A","nodes":[]}"#
                return BoardExportTests.source(revisions: [BoardExportTests.revision(r1, 1, version: 3, data: Data(json.utf8))])
            case .missingReference:
                let node = SnapshotFixtures.folder(fixedID(1), "api", order: 0, reference: refA, path: "/dev/api")
                return BoardExportTests.source(revisions: [BoardExportTests.revision(r1, 1, data: snapshotData(nodes: [node]))])
            case .currentPointerOutside:
                return BoardExportTests.source(current: fixedID(999))
            case .restoreSourceOutside:
                return BoardExportTests.source(
                    revisions: [BoardExportTests.revision(r1, 1), BoardExportTests.revision(r2, 2, cause: "restored", restoredFrom: fixedID(999))],
                    current: r2
                )
            case .nameMismatch:
                return BoardExportTests.source(revisions: [BoardExportTests.revision(r1, 1, name: "다른 이름", data: snapshotData("서비스 A"))])
            case .versionMismatch:
                return BoardExportTests.source(revisions: [BoardExportTests.revision(r1, 1, version: 1)])
            }
        }
    }

    @Test("읽을 수 없는 기록이 있으면 계획을 만들지 않는다", arguments: Unreadable.allCases)
    func unreadable(_ item: Unreadable) {
        #expect(BoardExportPlanner.plan(item.source, exportedAt: Self.exportedAt) == .unreadableRecord)
    }

    @Test("PNG·JPEG가 아닌 첨부는 옮길 수 없고, 기록 문제가 함께 있으면 기록 문제가 먼저다")
    func attachmentMediaType() {
        let gif = AttachmentRecord(id: fixedID(941), relativePath: "a.gif", mediaType: "image/gif", byteCount: 3)
        let checkpoints = [Self.checkpoint(fixedID(931), at: Self.exportedAt, attachments: [gif])]
        #expect(BoardExportPlanner.plan(Self.source(checkpoints: checkpoints), exportedAt: Self.exportedAt) == .attachmentUnavailable)
        let both = Self.source(checkpoints: checkpoints, current: fixedID(999))
        #expect(BoardExportPlanner.plan(both, exportedAt: Self.exportedAt) == .unreadableRecord)
    }

    @Test("복원 출처가 이 Board의 revision이면 읽을 수 있다")
    func restoreSourceInside() throws {
        let source = Self.source(
            revisions: [Self.revision(Self.r1, 1), Self.revision(Self.r2, 2, cause: "restored", restoredFrom: Self.r1)], current: Self.r2
        )
        let plan = try #require(Self.readyPlan(source))
        #expect(plan.manifest.revisions.map(\.restoredFromRevisionID) == [nil, Self.r1])
        #expect(plan.manifest.revisions.map(\.cause) == ["created", "restored"])
    }

    // MARK: 묶음 폴더 이름

    @Test("[W24-bundle-folder-name] 묶음 폴더 이름 규칙", arguments: [
        ("서비스 A", 1, "서비스 A 내보내기"), ("서비스 A", 2, "서비스 A 내보내기 2"), ("서비스 A", 3, "서비스 A 내보내기 3"),
        ("설계/검토: 1차", 1, "설계-검토- 1차 내보내기"), (".숨김", 1, "숨김 내보내기"), ("...", 1, "Board 내보내기"),
        ("1차\n검토\t안", 1, "1차 검토 안 내보내기"), ("///", 1, "--- 내보내기"), ("  앞뒤  ", 1, "앞뒤 내보내기"),
        (" . .점과 공백", 1, "점과 공백 내보내기"), ("", 1, "Board 내보내기"),
    ])
    func folderName(_ boardName: String, _ index: Int, _ expected: String) {
        #expect(ExportFolderName.name(forBoardNamed: boardName, index: index) == expected)
    }

    @Test("[W24-bundle-folder-name-length] 긴 이름은 글자 경계에서 200바이트 이하로 자른다")
    func folderNameLength() {
        let hangul = String(repeating: "가", count: 100)
        let name = ExportFolderName.name(forBoardNamed: hangul, index: 1)
        #expect(name == String(repeating: "가", count: 66) + " 내보내기")
        #expect(name.utf8.count <= 255)

        let family = "👨‍👩‍👧‍👦"
        let long = String(repeating: "a", count: 190) + family
        #expect(long.utf8.count > 200)
        let cut = ExportFolderName.name(forBoardNamed: long, index: 2)
        #expect(cut == String(repeating: "a", count: 190) + " 내보내기 2")
        let fits = String(repeating: "a", count: 175) + family
        #expect(fits.utf8.count == 200)
        #expect(ExportFolderName.name(forBoardNamed: fits, index: 1) == fits + " 내보내기")
    }

    // MARK: 첨부 위치

    @Test("첨부 상대 경로는 저장 폴더 안으로만 풀린다")
    func attachmentLocation() {
        let directory = URL(filePath: "/store/Attachments", directoryHint: .isDirectory)
        #expect(AttachmentLocation.resolve("a/b.png", under: directory)?.path == "/store/Attachments/a/b.png")
        #expect(AttachmentLocation.resolve("a/../b.png", under: directory)?.path == "/store/Attachments/b.png")
        for outside in ["../밖.png", "/etc/passwd", "a/../../b", "", ".", "a/.."] {
            #expect(AttachmentLocation.resolve(outside, under: directory) == nil, "\(outside)")
        }
    }
}
