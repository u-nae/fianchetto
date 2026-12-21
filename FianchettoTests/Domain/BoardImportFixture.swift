import Foundation
@testable import Fianchetto

/// W25 명세 Background의 묶음 "서비스 A 내보내기". 테스트가 칸을 고쳐 쓸 수 있게 사전으로 둔다.
struct BoardImportFixture {
    static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
    }

    static let p1 = id(1)
    static let n1 = id(11), n2 = id(12), n3 = id(13)
    static let r1 = id(21), r2 = id(22)
    static let c1 = id(31), c2 = id(32)
    static let x1 = id(41), x2 = id(42)
    static func revisionID(_ sequence: Int) -> UUID { id(100 + sequence) }
    /// 가져온 시각 T. 묶음의 모든 시각보다 늦다.
    static let importedAt = Date(timeIntervalSinceReferenceDate: 9_000)
    static let x1Bytes = Data(repeating: 0xA5, count: 1_024)
    static let x2Bytes = Data(repeating: 0x5A, count: 2_048)

    var top: [String: Any]
    var project: [String: Any]
    var revisions: [[String: Any]]
    var references: [[String: Any]]
    var checkpoints: [[String: Any]]

    init() {
        let backend: [String: Any] = [
            "id": Self.n1.uuidString, "kind": "folder", "displayName": "backend", "sortIndex": 0,
            "referenceID": Self.r1.uuidString, "recordedPath": "/dev/api", "purpose": "code",
        ]
        var backendV2 = backend
        backendV2["referenceID"] = Self.r2.uuidString
        backendV2["recordedPath"] = "/dev/api-v2"
        let wing: [String: Any] = ["id": Self.n2.uuidString, "kind": "group", "displayName": "개발", "sortIndex": 1]
        let link: [String: Any] = [
            "id": Self.n3.uuidString, "kind": "webLink", "displayName": "명세", "parentID": Self.n2.uuidString,
            "sortIndex": 0, "url": "https://example.com/spec",
        ]
        func revision(_ sequence: Int, _ cause: String, _ nodes: [[String: Any]]) -> [String: Any] {
            [
                "id": Self.revisionID(sequence).uuidString, "sequence": sequence, "recordedAt": Double(sequence) * 1_000,
                "cause": cause, "projectName": "서비스 A", "snapshotSchemaVersion": 2,
                "snapshot": ["schemaVersion": 2, "projectName": "서비스 A", "nodes": nodes] as [String: Any],
            ]
        }
        top = ["format": "fianchetto.board-export", "formatVersion": 1, "exportedAt": 8_000.0]
        project = ["id": Self.p1.uuidString, "createdAt": 500.0, "currentRevisionID": Self.revisionID(5).uuidString]
        revisions = [
            revision(1, "created", []),
            revision(2, "addLinkedItems", [backend, wing]),
            revision(3, "addWebLink", [backend, wing, link]),
            revision(4, "replaceTarget", [backendV2, wing, link]),
            revision(5, "restored", [backend, wing]),
        ]
        revisions[4]["restoredFromRevisionID"] = Self.revisionID(2).uuidString
        references = [
            ["id": Self.r1.uuidString, "kind": "folder", "initialPath": "/dev/api", "lastResolvedPath": "/dev/api-moved"],
            ["id": Self.r2.uuidString, "kind": "folder", "initialPath": "/dev/api-v2"],
        ]
        checkpoints = [
            [
                "id": Self.c1.uuidString, "revisionID": Self.revisionID(3).uuidString, "title": "1차 완료",
                "progressNote": "로그인 흐름\n정리함", "nextSteps": "토큰 갱신 확인", "createdAt": 3_500.0,
                "attachments": [Self.attachment(Self.x1, "attachments/X1.png", "image/png", 1_024, 0)],
            ],
            [
                "id": Self.c2.uuidString, "revisionID": Self.revisionID(4).uuidString, "title": "교체 후",
                "progressNote": "", "nextSteps": "", "createdAt": 4_500.0, "attachments": [[String: Any]](),
            ],
        ]
    }

    static func attachment(_ id: UUID, _ path: String, _ mediaType: String, _ byteCount: Int, _ order: Int) -> [String: Any] {
        ["id": id.uuidString, "path": path, "mediaType": mediaType, "byteCount": byteCount, "order": order]
    }

    // MARK: 고쳐 쓰기

    /// 순번(1부터)의 revision 사전을 고친다.
    mutating func revision(_ sequence: Int, _ change: (inout [String: Any]) -> Void) {
        change(&revisions[sequence - 1])
    }

    mutating func snapshot(_ sequence: Int, _ change: (inout [String: Any]) -> Void) {
        var snapshot = revisions[sequence - 1]["snapshot"] as! [String: Any]
        change(&snapshot)
        revisions[sequence - 1]["snapshot"] = snapshot
    }

    mutating func nodes(_ sequence: Int, _ change: (inout [[String: Any]]) -> Void) {
        snapshot(sequence) { snapshot in
            var nodes = snapshot["nodes"] as! [[String: Any]]
            change(&nodes)
            snapshot["nodes"] = nodes
        }
    }

    /// 그 순번 구성에서 이름이 name인 Node를 고친다.
    mutating func node(_ sequence: Int, _ name: String, _ change: (inout [String: Any]) -> Void) {
        nodes(sequence) { nodes in
            let index = nodes.firstIndex { $0["displayName"] as? String == name }!
            change(&nodes[index])
        }
    }

    mutating func attachments(ofCheckpoint index: Int, _ change: (inout [[String: Any]]) -> Void) {
        var attachments = checkpoints[index]["attachments"] as! [[String: Any]]
        change(&attachments)
        checkpoints[index]["attachments"] = attachments
    }

    /// 모든(또는 고른) revision을 구성 기록 버전 1로 바꾼다. 버전 1에는 용도가 없다.
    mutating func useSchemaVersion1(sequences: ClosedRange<Int> = 1...5) {
        for sequence in sequences {
            revision(sequence) { $0["snapshotSchemaVersion"] = 1 }
            snapshot(sequence) { $0["schemaVersion"] = 1 }
            nodes(sequence) { nodes in
                for index in nodes.indices { nodes[index]["purpose"] = nil }
            }
        }
    }

    // MARK: 내보내기

    var object: [String: Any] {
        var result = top
        result["project"] = project
        result["revisions"] = revisions
        result["references"] = references
        result["checkpoints"] = checkpoints
        return result
    }

    func data() -> Data {
        try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    static func manifest(_ mutate: (inout BoardImportFixture) -> Void = { _ in }) -> Data {
        var fixture = BoardImportFixture()
        mutate(&fixture)
        return fixture.data()
    }

    /// 부를 때마다 다른, 묶음의 어느 ID와도 겹치지 않는 ID를 순서대로 낸다.
    static func sequentialIDs() -> @Sendable () -> UUID {
        let counter = ImportIDCounter()
        return { UUID(uuidString: String(format: "AAAAAAAA-0000-0000-0000-%012d", counter.next()))! }
    }

    /// folder에 manifest.json과 attachments/를 쓴다. attachments가 nil이면 폴더를 만들지 않는다.
    static func writeBundle(at folder: URL, manifest: Data, attachments: [String: Data]? = ["X1.png": x1Bytes]) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try manifest.write(to: folder.appending(path: "manifest.json"))
        guard let attachments else { return }
        let directory = folder.appending(path: "attachments")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, bytes) in attachments {
            try bytes.write(to: directory.appending(path: name))
        }
    }

    /// 묶음 안의 모든 ID(대문자 문자열).
    static let bundleIDs: Set<UUID> = Set(
        [p1, n1, n2, n3, r1, r2, c1, c2, x1, x2] + (1...5).map(revisionID)
    )
}

private final class ImportIDCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> Int {
        lock.lock()
        defer { lock.unlock() }
        value += 1
        return value
    }
}
