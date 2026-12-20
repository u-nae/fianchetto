import Foundation
import Testing
@testable import Fianchetto

/// 거부 예시 한 줄: 명세 예시 표의 문구와 그 상태를 만드는 변경.
struct ImportCase: Sendable, CustomTestStringConvertible {
    let name: String
    let mutate: @Sendable (inout BoardImportFixture) -> Void
    var testDescription: String { name }

    init(_ name: String, _ mutate: @escaping @Sendable (inout BoardImportFixture) -> Void) {
        self.name = name
        self.mutate = mutate
    }
}

@Suite("가져오기 묶음의 검증과 ID 재매핑")
struct BoardImportPlannerTests {
    typealias Fixture = BoardImportFixture

    private func plan(
        at importedAt: Date = Fixture.importedAt, _ mutate: (inout Fixture) -> Void = { _ in }
    ) -> Result<BoardImportPlan, BoardImportRejection> {
        BoardImportPlanner.plan(manifest: Fixture.manifest(mutate), importedAt: importedAt, makeID: Fixture.sequentialIDs())
    }

    private func imported(_ mutate: (inout Fixture) -> Void = { _ in }) throws -> BoardImportPlan {
        try plan(mutate).get()
    }

    private func snapshot(_ plan: BoardImportPlan, _ sequence: Int) throws -> ConfigurationSnapshot {
        try SnapshotCodec.decode(#require(plan.revisions.first { $0.sequence == sequence }).snapshotData)
    }

    private func raw(_ plan: BoardImportPlan, _ sequence: Int) throws -> [String: JSONValue] {
        let data = try #require(plan.revisions.first { $0.sequence == sequence }).snapshotData
        guard case let .object(fields) = try JSONDecoder().decode(JSONValue.self, from: data) else {
            Issue.record("snapshot is not an object")
            return [:]
        }
        return fields
    }

    // MARK: 거부

    static let unsupported: [ImportCase] = [
        ImportCase("formatVersion 2") { $0.top["formatVersion"] = 2 },
        ImportCase("formatVersion 99") { $0.top["formatVersion"] = 99 },
        ImportCase("순번 3 revision의 snapshotSchemaVersion 3") { $0.revision(3) { $0["snapshotSchemaVersion"] = 3 } },
    ]

    @Test("[W25-rejects-unsupported-version] 새 형식 번호나 구성 기록 버전 3 이상은 지원하지 않는 버전으로 거부한다",
          .tags(.A16), arguments: unsupported)
    func rejectsUnsupportedVersion(_ example: ImportCase) {
        #expect(plan(example.mutate) == .failure(.unsupportedVersion))
    }

    @Test("[W25-version-before-damage] 새 형식 번호와 손상이 함께 있으면 형식 번호를 먼저 알린다", .tags(.A16))
    func versionBeforeDamage() {
        #expect(plan { $0.top["formatVersion"] = 2; $0.top["project"] = "x"; $0.revisions = [] } == .failure(.unsupportedVersion))
        // 형식 번호가 1 이상의 정수가 아니면 구성 기록 버전을 보기 전에 손상이다(결정표 manifest 입력의 malformed(2)).
        for broken: Any in [0, "1", 1.5] {
            #expect(plan { $0.top["formatVersion"] = broken; $0.revisions[0]["snapshotSchemaVersion"] = 3 } == .failure(.damagedBundle))
        }
        #expect(plan { $0.top["formatVersion"] = nil; $0.revisions[0]["snapshotSchemaVersion"] = 3 } == .failure(.damagedBundle))
        #expect(plan {
            $0.revision(3) { $0["snapshotSchemaVersion"] = 3 }
            $0.project["currentRevisionID"] = Fixture.id(999).uuidString
        } == .failure(.unsupportedVersion))
    }

    static let malformed: [ImportCase] = [
        ImportCase("formatVersion 칸이 없다") { $0.top["formatVersion"] = nil },
        ImportCase("formatVersion이 0이다") { $0.top["formatVersion"] = 0 },
        ImportCase("formatVersion이 문자열 \"1\"이다") { $0.top["formatVersion"] = "1" },
        ImportCase("formatVersion이 1.5다") { $0.top["formatVersion"] = 1.5 },
        ImportCase("project.id가 UUID 형식 문자열이 아니다") { $0.project["id"] = "not-a-uuid" },
        ImportCase("순번 2 revision의 recordedAt이 문자열이다") { $0.revision(2) { $0["recordedAt"] = "2026-01-01" } },
        ImportCase("순번 2 revision의 sequence가 2.5다") { $0.revision(2) { $0["sequence"] = 2.5 } },
        ImportCase("순번 2 revision의 snapshotSchemaVersion 칸이 0이다") { $0.revision(2) { $0["snapshotSchemaVersion"] = 0 } },
        ImportCase("순번 2 revision의 snapshotSchemaVersion 칸이 -1이다") { $0.revision(2) { $0["snapshotSchemaVersion"] = -1 } },
        ImportCase("순번 2 revision의 snapshotSchemaVersion 칸이 문자열 \"2\"다") { $0.revision(2) { $0["snapshotSchemaVersion"] = "2" } },
        ImportCase("순번 2 revision에 snapshot 칸이 없다") { $0.revision(2) { $0["snapshot"] = nil } },
        ImportCase("project.origin의 종류가 \"copy\"다") {
            $0.project["origin"] = ["kind": "copy", "projectID": Fixture.id(900).uuidString, "revisionID": Fixture.id(901).uuidString]
        },
        ImportCase("project.origin에 원본 revision ID가 없다") {
            $0.project["origin"] = ["kind": "duplicate", "projectID": Fixture.id(900).uuidString]
        },
        ImportCase("체크포인트 C1의 첨부 X1에 byteCount 칸이 없다") { $0.attachments(ofCheckpoint: 0) { $0[0]["byteCount"] = nil } },
    ]

    @Test("[W25-rejects-malformed-manifest] 형식 버전 1의 모양을 어긴 manifest는 손상으로 거부한다", .tags(.A16), arguments: malformed)
    func rejectsMalformed(_ example: ImportCase) {
        #expect(plan(example.mutate) == .failure(.damagedBundle))
    }

    @Test("[W25-rejects-malformed-manifest] JSON으로 해석되지 않거나 최상위 칸이 없는 manifest는 손상으로 거부한다", .tags(.A16))
    func rejectsUnparsable() {
        func outcome(_ data: Data) -> Result<BoardImportPlan, BoardImportRejection> {
            BoardImportPlanner.plan(manifest: data, importedAt: Fixture.importedAt, makeID: Fixture.sequentialIDs())
        }
        let whole = Fixture.manifest()
        #expect(outcome(whole.prefix(whole.count / 2)) == .failure(.damagedBundle))
        #expect(outcome(Data()) == .failure(.damagedBundle))
        for key in ["project", "checkpoints", "references", "revisions"] {
            var object = BoardImportFixture().object
            object[key] = nil
            #expect(outcome(try! JSONSerialization.data(withJSONObject: object)) == .failure(.damagedBundle), "\(key)")
        }
        var object = BoardImportFixture().object
        object["revisions"] = ["a": 1]
        #expect(outcome(try! JSONSerialization.data(withJSONObject: object)) == .failure(.damagedBundle))
    }

    @Test("[W25-rejects-malformed-manifest] 최상위가 객체가 아니거나 format이 다르면 묶음이 아니다", .tags(.A16))
    func notABundle() {
        func outcome(_ object: Any) -> Result<BoardImportPlan, BoardImportRejection> {
            BoardImportPlanner.plan(
                manifest: try! JSONSerialization.data(withJSONObject: object), importedAt: Fixture.importedAt,
                makeID: Fixture.sequentialIDs()
            )
        }
        #expect(outcome([1, 2]) == .failure(.notABundle))
        var object = BoardImportFixture().object
        object["format"] = nil
        #expect(outcome(object) == .failure(.notABundle))
        object["format"] = "com.example.other"
        #expect(outcome(object) == .failure(.notABundle))
    }

    static let invalidRecords: [ImportCase] = [
        ImportCase("revisions가 빈 목록이다") { $0.revisions = [] },
        ImportCase("현재 revision ID가 묶음의 어느 revision도 아니다") { $0.project["currentRevisionID"] = Fixture.id(999).uuidString },
        ImportCase("순번 3과 순번 4 revision의 ID가 같다") { $0.revision(4) { $0["id"] = Fixture.revisionID(3).uuidString } },
        ImportCase("순번 4 revision의 순번이 3이라 순번 3이 둘이다") { $0.revision(4) { $0["sequence"] = 3 } },
        ImportCase("순번 1 revision의 순번이 0이다") { $0.revision(1) { $0["sequence"] = 0 } },
        ImportCase("순번 5 revision의 순번이 정수 최댓값이다") { $0.revision(5) { $0["sequence"] = Int.max } },
        ImportCase("칸은 2인데 snapshot 안의 버전이 3이다") { $0.snapshot(3) { $0["schemaVersion"] = 3 } },
        ImportCase("snapshot 안에 버전 칸이 없다") { $0.snapshot(3) { $0["schemaVersion"] = nil } },
        ImportCase("원인 문자열이 \"sorted\"다") { $0.revision(2) { $0["cause"] = "sorted" } },
        ImportCase("restored에 복원 출처가 없다") { $0.revision(5) { $0["restoredFromRevisionID"] = nil } },
        ImportCase("복원 출처가 묶음의 어느 revision도 아니다") {
            $0.revision(5) { $0["restoredFromRevisionID"] = Fixture.id(999).uuidString }
        },
        ImportCase("addWebLink에 복원 출처가 있다") { $0.revision(3) { $0["restoredFromRevisionID"] = Fixture.revisionID(2).uuidString } },
        ImportCase("snapshot에 nodes 칸이 없다") { $0.snapshot(3) { $0["nodes"] = nil } },
        ImportCase("snapshot 안의 버전이 1인데 칸은 2다") { $0.snapshot(3) { $0["schemaVersion"] = 1 } },
        ImportCase("projectName 칸이 snapshot 안의 Board 이름과 다르다") { $0.revision(3) { $0["projectName"] = "다른 이름" } },
        ImportCase("순번 4의 backend가 references에 없는 참조를 가리킨다") {
            $0.node(4, "backend") { $0["referenceID"] = Fixture.id(999).uuidString }
        },
        ImportCase("references에 같은 ID의 항목이 둘 있다") { $0.references.append($0.references[0]) },
        ImportCase("참조 R1의 종류가 \"volume\"이다") { $0.references[0]["kind"] = "volume" },
        ImportCase("참조 R1의 종류가 file인데 backend는 폴더다") { $0.references[0]["kind"] = "file" },
        ImportCase("참조 R1의 최초 경로가 빈 문자열이다") { $0.references[0]["initialPath"] = "" },
        ImportCase("참조 R1의 최초 경로가 상대 경로다") { $0.references[0]["initialPath"] = "dev/api" },
        ImportCase("참조 R1의 마지막 확인 경로가 빈 문자열이다") { $0.references[0]["lastResolvedPath"] = "" },
        ImportCase("체크포인트 C1의 연결 revision ID가 묶음의 어느 revision도 아니다") {
            $0.checkpoints[0]["revisionID"] = Fixture.id(999).uuidString
        },
        ImportCase("체크포인트 C1과 C2의 ID가 같다") { $0.checkpoints[1]["id"] = Fixture.c1.uuidString },
        ImportCase("서로 다른 체크포인트의 첨부 둘이 같은 ID를 쓴다") {
            $0.attachments(ofCheckpoint: 1) { $0.append(Fixture.attachment(Fixture.x1, "attachments/X2.jpg", "image/jpeg", 2_048, 0)) }
        },
        ImportCase("체크포인트 C1의 첨부 둘의 순서 값이 같다") {
            $0.attachments(ofCheckpoint: 0) { $0.append(Fixture.attachment(Fixture.x2, "attachments/X2.jpg", "image/jpeg", 2_048, 0)) }
        },
        ImportCase("순번 2에서 Wing인 Node ID가 순번 3에서는 웹 링크다") {
            $0.nodes(3) { nodes in
                nodes[1] = ["id": Fixture.n2.uuidString, "kind": "webLink", "displayName": "개발", "sortIndex": 1, "url": "https://example.com"]
                nodes[2]["parentID"] = nil
                nodes[2]["sortIndex"] = 2
            }
        },
    ]

    @Test("[W25-rejects-invalid-records] 관계나 기록이 맞지 않는 묶음은 손상으로 거부한다", .tags(.A16), arguments: invalidRecords)
    func rejectsInvalidRecords(_ example: ImportCase) {
        #expect(plan(example.mutate) == .failure(.damagedBundle))
    }

    private static func cycle(_ sequence: Int) -> @Sendable (inout BoardImportFixture) -> Void {
        { fixture in
            fixture.nodes(sequence) { nodes in
                let other = Fixture.id(14).uuidString
                nodes.append(["id": other, "kind": "group", "displayName": "둘째", "parentID": Fixture.n2.uuidString, "sortIndex": 0])
                let index = nodes.firstIndex { $0["displayName"] as? String == "개발" }!
                nodes[index]["parentID"] = other
                nodes[index]["sortIndex"] = 0
                for position in nodes.indices where nodes[position]["displayName"] as? String == "명세" {
                    nodes[position]["sortIndex"] = 1
                }
            }
        }
    }

    static let invalidTrees: [ImportCase] = [
        ImportCase("순번 3: Wing 둘이 서로의 부모라 순환이 있다", cycle(3)),
        ImportCase("순번 3: 명세의 부모 ID가 그 구성에 없는 Node다") { $0.node(3, "명세") { $0["parentID"] = Fixture.id(999).uuidString } },
        ImportCase("순번 3: 명세의 부모가 Bishop 폴더 backend다") { $0.node(3, "명세") { $0["parentID"] = Fixture.n1.uuidString } },
        ImportCase("순번 3: 같은 Node ID가 두 번 나온다") { $0.nodes(3) { $0.append($0[1]) } },
        ImportCase("순번 3: 최상위 형제의 순서 값이 0, 2다") { $0.node(3, "개발") { $0["sortIndex"] = 2 } },
        ImportCase("순번 2: backend의 이름이 공백뿐이다") { $0.node(2, "backend") { $0["displayName"] = "   " } },
        ImportCase("순번 2: backend의 이름 앞에 공백이 있다") { $0.node(2, "backend") { $0["displayName"] = " backend" } },
        ImportCase("순번 2: Bishop backend에 참조 ID가 없다") { $0.node(2, "backend") { $0["referenceID"] = nil } },
        ImportCase("순번 2: Bishop backend에 당시 경로가 없다") { $0.node(2, "backend") { $0["recordedPath"] = nil } },
        ImportCase("순번 2: Wing 개발에 참조 ID가 있다") { $0.node(2, "개발") { $0["referenceID"] = Fixture.r1.uuidString } },
        ImportCase("순번 3: 웹 링크 명세의 URL이 example이다") { $0.node(3, "명세") { $0["url"] = "example" } },
        ImportCase("순번 3: 웹 링크 명세에 URL이 없다") { $0.node(3, "명세") { $0["url"] = nil } },
        ImportCase("순번 2: Wing 개발에 용도 code가 있다") { $0.node(2, "개발") { $0["purpose"] = "code" } },
        ImportCase("순번 3: 웹 링크 명세에 용도 document가 있다") { $0.node(3, "명세") { $0["purpose"] = "document" } },
        ImportCase("순번 5: Board 이름이 공백뿐이다") {
            $0.revision(5) { $0["projectName"] = "  " }
            $0.snapshot(5) { $0["projectName"] = "  " }
        },
        ImportCase("순번 5: Wing 둘이 서로의 부모라 순환이 있다", cycle(5)),
    ]

    @Test("[W25-rejects-invalid-tree] 과거든 현재든 구성 규칙을 어긴 revision이 있으면 손상으로 거부한다",
          .tags(.A16), arguments: invalidTrees)
    func rejectsInvalidTree(_ example: ImportCase) {
        #expect(plan(example.mutate) == .failure(.damagedBundle))
    }

    // MARK: 재매핑

    @Test("[W25-node-identity-across-revisions] 같은 원본 Node는 모든 revision에서 같은 새 ID를 받고 부모 관계가 새 ID로 이어진다",
          .tags(.A15))
    func nodeIdentity() throws {
        let plan = try imported()
        func node(_ sequence: Int, _ name: String) throws -> ConfigurationNode {
            try #require(snapshot(plan, sequence).nodes.first { $0.displayName == name })
        }
        let backend = try node(2, "backend").id
        for sequence in [3, 4, 5, 6] {
            #expect(try node(sequence, "backend").id == backend)
        }
        let wing = try node(2, "개발").id, link = try node(3, "명세").id
        #expect(Set([backend, wing, link]).count == 3)
        #expect(Fixture.bundleIDs.isDisjoint(with: [backend, wing, link]))
        #expect(try node(3, "명세").parentID == wing)
        let diff = ConfigurationDiffer.diff(try snapshot(plan, 3), try snapshot(plan, 4))
        #expect(diff.changes.map(\.nodeID) == [backend])
        #expect(diff.changes.first?.kinds == [.targetReplaced])
    }

    @Test("[W25-snapshot-fields-preserved] 구성의 이름·종류·순서·URL·당시 경로·용도는 그대로 옮겨진다", .tags(.A15))
    func snapshotFields() throws {
        let plan = try imported()
        let source = BoardImportFixture()
        for sequence in 1...5 {
            let original = try JSONDecoder().decode(
                [ConfigurationNode].self,
                from: JSONSerialization.data(
                    withJSONObject: (source.revisions[sequence - 1]["snapshot"] as! [String: Any])["nodes"] as Any
                )
            )
            let copied = try snapshot(plan, sequence)
            #expect(copied.projectName == "서비스 A")
            func values(_ nodes: [ConfigurationNode]) -> [[String?]] {
                nodes.map { [$0.displayName, $0.kind.rawValue, String($0.sortIndex), $0.url, $0.recordedPath, $0.purpose] }
            }
            #expect(values(copied.nodes) == values(original), "순번 \(sequence)")
        }
        let backend = try #require(snapshot(plan, 2).nodes.first { $0.displayName == "backend" })
        #expect(backend.purpose == "code")
        #expect(backend.recordedPath == "/dev/api")
    }

    @Test("[W25-unknown-values-preserved] 앱이 모르는 용도 값과 모르는 칸은 구성 기록에 남는다")
    func unknownValues() throws {
        let future: [String: Any] = ["items": [1, "two", ["deep": true]]]
        let plan = try imported {
            $0.node(2, "backend") { $0["purpose"] = "blueprint"; $0["futureField"] = future }
            $0.snapshot(2) { $0["futureNote"] = "keep me" }
        }
        let fields = try raw(plan, 2)
        #expect(fields["futureNote"] == .string("keep me"))
        guard case let .array(nodes) = fields["nodes"], case let .object(backend) = nodes.first else {
            Issue.record("nodes missing")
            return
        }
        #expect(backend["purpose"] == .string("blueprint"))
        #expect(backend["futureField"] == .object(["items": .array([.int(1), .string("two"), .object(["deep": .bool(true)])])]))
        #expect(backend["id"] != .string(Fixture.n1.uuidString))
    }

    @Test("[W25-version1-records-kept] 버전 1 구성 기록은 그대로 옮기고 더하는 '가져오기' 기록은 버전 2로 쓴다")
    func version1() throws {
        let plan = try imported { $0.useSchemaVersion1() }
        for sequence in 1...5 {
            #expect(plan.revisions[sequence - 1].snapshotSchemaVersion == 1)
            #expect(try raw(plan, sequence)["schemaVersion"] == .int(1))
        }
        #expect(plan.revisions[5].snapshotSchemaVersion == 2)
        #expect(try raw(plan, 6)["schemaVersion"] == .int(2))
        #expect(try snapshot(plan, 6).nodes == snapshot(plan, 5).nodes)
        #expect(try snapshot(plan, 5) == snapshot(plan, 6))
    }

    @Test("[W25-mixed-versions-kept] 버전 1과 2가 섞인 묶음은 revision마다 제 버전을 유지한다")
    func mixedVersions() throws {
        let plan = try imported { $0.useSchemaVersion1(sequences: 1...3) }
        #expect(plan.revisions.map(\.snapshotSchemaVersion) == [1, 1, 1, 2, 2, 2])
        #expect(try (1...6).map { try raw(plan, $0)["schemaVersion"] } == [1, 1, 1, 2, 2, 2].map { JSONValue.int($0) })
    }

    @Test("[W25-import-revision-uses-current] 현재 revision이 가장 큰 순번이 아니어도 '가져오기' 기록은 현재 revision의 구성을 쓴다")
    func usesCurrent() throws {
        let plan = try imported { $0.project["currentRevisionID"] = Fixture.revisionID(3).uuidString }
        #expect(plan.revisions.count == 6)
        let last = try #require(plan.revisions.last)
        #expect(last.sequence == 6)
        #expect(last.causeText == "imported")
        #expect(last.restoredFromRevisionID == nil)
        #expect(last.recordedAt == Fixture.importedAt)
        #expect(try snapshot(plan, 6) == snapshot(plan, 3))
        #expect(plan.project.currentRevisionID == last.id)
        #expect(plan.currentLinkedItemCount == 1)
        #expect(plan.boardName == "서비스 A")
    }

    @Test("[W25-origin-replaces-bundle-origin] 묶음에 출처가 있어도 새 Board의 출처는 이번 가져오기를 가리킨다")
    func origin() throws {
        let plan = try imported {
            $0.project["origin"] = ["kind": "duplicate", "projectID": Fixture.id(900).uuidString, "revisionID": Fixture.id(901).uuidString]
            $0.project["archivedAt"] = 7_000.0
        }
        #expect(plan.project.origin == ProjectOrigin(kind: .import, sourceProjectID: Fixture.p1, sourceRevisionID: Fixture.revisionID(5)))
        #expect(plan.project.archivedAt == nil)
        #expect(plan.project.createdAt == Fixture.importedAt)
        #expect(plan.project.id != Fixture.p1)
    }

    @Test("[W25-unknown-manifest-keys-ignored] 형식 버전 1이 정하지 않은 manifest 칸은 무시한다")
    func unknownManifestKeys() throws {
        let plan = try imported {
            $0.top["futureTop"] = ["a": 1]
            $0.project["futureProject"] = true
            $0.revision(2) { $0["futureRevision"] = "x" }
            $0.references[0]["futureReference"] = 3
            $0.checkpoints[0]["futureCheckpoint"] = [1]
            $0.attachments(ofCheckpoint: 0) { $0[0]["futureAttachment"] = "y" }
        }
        #expect(plan.revisions.count == 6)
    }

    @Test("[W25-unused-reference-not-imported] 어느 revision에서도 쓰이지 않는 참조는 만들지 않는다")
    func unusedReference() throws {
        let plan = try imported {
            $0.references.append(["id": Fixture.id(29).uuidString, "kind": "file", "initialPath": "/dev/unused.txt"])
        }
        #expect(plan.references.count == 2)
        #expect(Set(plan.references.map(\.initialPath)) == ["/dev/api", "/dev/api-v2"])
    }

    @Test("[W25-minimal-bundle] revision 하나뿐이고 참조·체크포인트가 없는 묶음도 계획이 된다")
    func minimal() throws {
        let plan = try imported {
            $0.revisions = [$0.revisions[0]]
            $0.project["currentRevisionID"] = Fixture.revisionID(1).uuidString
            $0.references = []
            $0.checkpoints = []
        }
        #expect(plan.revisions.map(\.sequence) == [1, 2])
        #expect(plan.revisions.map(\.causeText) == ["created", "imported"])
        #expect(plan.references.isEmpty)
        #expect(plan.checkpoints.isEmpty)
        #expect(plan.currentLinkedItemCount == 0)
    }

    @Test("[W25-node-identity-across-revisions] 새 ID는 묶음의 어느 ID와도 겹치지 않고 관계는 새 ID로 이어진다")
    func recordIDs() throws {
        let plan = try imported()
        var ids = [plan.project.id] + plan.revisions.map(\.id) + plan.references.map(\.id) + plan.checkpoints.map(\.id)
        ids += plan.checkpoints.flatMap { $0.attachments.map(\.id) }
        #expect(Set(ids).count == ids.count)
        #expect(Fixture.bundleIDs.isDisjoint(with: ids))
        #expect(plan.revisions[4].restoredFromRevisionID == plan.revisions[1].id)
        #expect(plan.revisions.map(\.causeText) == ["created", "addLinkedItems", "addWebLink", "replaceTarget", "restored", "imported"])
        #expect(plan.revisions.prefix(5).map(\.recordedAt.timeIntervalSinceReferenceDate) == [1_000, 2_000, 3_000, 4_000, 5_000])
        #expect(plan.checkpoints.map(\.revisionID) == [plan.revisions[2].id, plan.revisions[3].id])
        #expect(plan.checkpoints[0].title == "1차 완료")
        #expect(plan.checkpoints[0].progressNote == "로그인 흐름\n정리함")
        #expect(plan.checkpoints[0].attachments.map(\.bundlePath) == ["attachments/X1.png"])
        let r1 = try #require(plan.references.first { $0.initialPath == "/dev/api" })
        #expect(r1.lastResolvedPath == "/dev/api-moved")
        #expect(r1.kind == .folder)
        #expect(try snapshot(plan, 2).nodes.first { $0.displayName == "backend" }?.referenceID == r1.id)
        let r2 = try #require(plan.references.first { $0.initialPath == "/dev/api-v2" })
        #expect(try snapshot(plan, 4).nodes.first { $0.displayName == "backend" }?.referenceID == r2.id)
    }

    @Test("[W25-rejects-attachment-problems] 첨부 path는 글자 그대로 attachments/<파일 이름>일 때만 파일 이름을 준다")
    func attachmentFileName() {
        #expect(BoardImportPlanner.attachmentFileName("attachments/X1.png") == "X1.png")
        for path in [
            "attachments/../../secret.png", "../X1.png", "/tmp/X1.png", "X1.png", "attachments/sub/X1.png",
            "attachments/./X1.png", "attachments//X1.png", "Attachments/X1.png", "attachments/", "attachments/..",
            "attachments/.", "",
        ] {
            #expect(BoardImportPlanner.attachmentFileName(path) == nil, "\(path)")
        }
    }

    @Test("[W25-rejects-attachment-problems] 저장 확장자는 형식과 파일 이름 확장자가 맞을 때만 정해진다")
    func storedExtension() {
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/png", fileName: "X1.png") == "png")
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/png", fileName: "X1.PNG") == "png")
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/jpeg", fileName: "X2.jpg") == "jpg")
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/jpeg", fileName: "X2.jpeg") == "jpg")
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/gif", fileName: "X1.gif") == nil)
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/png", fileName: "X1.jpg") == nil)
        #expect(BoardImportPlanner.storedExtension(mediaType: "image/png", fileName: "X1") == nil)
    }
}
