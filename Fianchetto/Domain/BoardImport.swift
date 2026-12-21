import Foundation

/// 묶음을 가져올 수 없는 까닭(0040). 형식 번호를 손상보다 먼저 본다.
enum BoardImportRejection: Error, Equatable, Sendable {
    /// manifest의 최상위가 객체가 아니거나 format이 이 앱의 묶음이 아니다.
    case notABundle
    /// 이 앱이 읽지 못하는 새 형식 번호나 구성 기록 버전이다.
    case unsupportedVersion
    /// 형식 버전 1의 모양, 레코드 사이의 관계, 구성 규칙 가운데 하나를 어겼다.
    case damagedBundle
}

/// 검증을 통과한 묶음에서 만든, 저장할 레코드 값. ID는 모두 새것이고 관계는 새 ID로 이어져 있다.
struct BoardImportPlan: Equatable, Sendable {
    struct Revision: Equatable, Sendable {
        var id: UUID
        var sequence: Int
        var recordedAt: Date
        /// 저장하는 원인 문자열 그대로.
        var causeText: String
        var restoredFromRevisionID: UUID?
        var projectName: String
        var snapshotSchemaVersion: Int
        /// ID 칸만 바꾼 구성 기록. 모르는 칸과 값이 남아 있다.
        var snapshotData: Data
    }

    /// 접근 정보는 없다(0039). 저장소는 빈 값으로 둔다.
    struct Reference: Equatable, Sendable {
        var id: UUID
        var kind: LinkedTarget.Kind
        var initialPath: String
        var lastResolvedPath: String?
    }

    struct Attachment: Equatable, Sendable {
        var id: UUID
        /// manifest에 적힌 묶음 폴더 기준 경로 그대로. 모양은 파일을 볼 때 확인한다.
        var bundlePath: String
        var mediaType: String
        var byteCount: Int
    }

    struct Checkpoint: Equatable, Sendable {
        var id: UUID
        var revisionID: UUID
        var title: String
        var progressNote: String
        var nextSteps: String
        var createdAt: Date
        /// 순서 값 오름차순.
        var attachments: [Attachment]
    }

    /// currentRevisionID는 더한 '가져오기' revision이다.
    var project: ProjectRecord
    /// 순번 오름차순. 마지막이 '가져오기' revision이다.
    var revisions: [Revision]
    /// 어느 revision에서든 쓰인 참조만.
    var references: [Reference]
    var checkpoints: [Checkpoint]
    /// 현재 구성의 Board 이름.
    var boardName: String
    /// 현재 구성에서 파일·폴더를 연결한 항목 수.
    var currentLinkedItemCount: Int
}

/// 묶음의 manifest를 검증하고(형식 번호 → 모양 → 관계 → 구성 규칙) 새 ID로 옮긴 계획을 만든다(0040).
/// 하나라도 맞지 않으면 전체를 거부한다. 첨부 파일 자체는 보지 않는다.
enum BoardImportPlanner {
    private typealias Fields = [String: JSONValue]

    private struct Invalid: Error {}

    static func plan(
        manifest data: Data, importedAt: Date, makeID: () -> UUID
    ) -> Result<BoardImportPlan, BoardImportRejection> {
        guard let root = try? JSONDecoder().decode(JSONValue.self, from: data) else { return .failure(.damagedBundle) }
        guard case let .object(top) = root, top["format"] == .string(BoardExportManifest.formatName) else {
            return .failure(.notABundle)
        }
        // 형식 번호가 1 이상의 정수가 아니면 손상이다. 더 새로운 형식인지는 그다음에 본다.
        guard case let .int(formatVersion) = top["formatVersion"], formatVersion >= 1 else { return .failure(.damagedBundle) }
        if formatVersion > BoardExportManifest.currentFormatVersion { return .failure(.unsupportedVersion) }
        if case let .array(revisions) = top["revisions"] {
            for case let .object(revision) in revisions {
                if case let .int(version) = revision["snapshotSchemaVersion"],
                   version > (SnapshotCodec.readableSchemaVersions.max() ?? 0) {
                    return .failure(.unsupportedVersion)
                }
            }
        }
        do {
            return .success(try build(top, importedAt: importedAt, makeID: makeID))
        } catch {
            return .failure(.damagedBundle)
        }
    }

    /// path가 글자 그대로 "attachments/<파일 이름>"이면 파일 이름. 정리하면 같은 곳을 가리키는 다른 표기는 받지 않는다.
    static func attachmentFileName(_ path: String) -> String? {
        let prefix = BoardExportPlanner.attachmentsFolderName + "/"
        guard path.hasPrefix(prefix) else { return nil }
        let name = String(path.dropFirst(prefix.count))
        guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else { return nil }
        return name
    }

    /// 형식과 파일 이름 확장자가 맞으면 첨부 저장 폴더에서 쓸 확장자.
    static func storedExtension(mediaType: String, fileName: String) -> String? {
        let allowed: [String: (stored: String, accepted: Set<String>)] = [
            "image/png": ("png", ["png"]),
            "image/jpeg": ("jpg", ["jpg", "jpeg"]),
        ]
        guard let rule = allowed[mediaType], let dot = fileName.lastIndex(of: ".") else { return nil }
        let fileExtension = fileName[fileName.index(after: dot)...].lowercased()
        return rule.accepted.contains(fileExtension) ? rule.stored : nil
    }

    // MARK: 칸 읽기

    private static func object(_ value: JSONValue?) throws -> Fields {
        guard case let .object(fields) = value else { throw Invalid() }
        return fields
    }

    private static func objects(_ value: JSONValue?) throws -> [Fields] {
        guard case let .array(items) = value else { throw Invalid() }
        return try items.map { try object($0) }
    }

    private static func string(_ value: JSONValue?) throws -> String {
        guard case let .string(text) = value else { throw Invalid() }
        return text
    }

    private static func integer(_ value: JSONValue?) throws -> Int {
        guard case let .int(number) = value else { throw Invalid() }
        return number
    }

    private static func uuid(_ value: JSONValue?) throws -> UUID {
        guard let id = UUID(uuidString: try string(value)) else { throw Invalid() }
        return id
    }

    private static func optionalUUID(_ value: JSONValue?) throws -> UUID? {
        value == nil ? nil : try uuid(value)
    }

    /// 시각은 2001-01-01T00:00:00Z 기준 초 숫자다(0039).
    private static func date(_ value: JSONValue?) throws -> Date {
        switch value {
        case let .int(seconds): return Date(timeIntervalSinceReferenceDate: TimeInterval(seconds))
        case let .double(seconds) where seconds.isFinite: return Date(timeIntervalSinceReferenceDate: seconds)
        default: throw Invalid()
        }
    }

    private static func require(_ condition: Bool) throws {
        guard condition else { throw Invalid() }
    }

    // MARK: 검증과 재매핑

    private struct SourceRevision {
        var id: UUID
        var sequence: Int
        var recordedAt: Date
        var causeText: String
        var restoredFrom: UUID?
        var projectName: String
        var schemaVersion: Int
        var raw: Fields
        var snapshot: ConfigurationSnapshot
    }

    private static func build(_ top: Fields, importedAt: Date, makeID: () -> UUID) throws -> BoardImportPlan {
        try require(try integer(top["formatVersion"]) == BoardExportManifest.currentFormatVersion)
        _ = try date(top["exportedAt"])

        let project = try object(top["project"])
        let sourceProjectID = try uuid(project["id"])
        _ = try date(project["createdAt"])
        let sourceCurrentID = try uuid(project["currentRevisionID"])
        if let archivedAt = project["archivedAt"] { _ = try date(archivedAt) }
        if let origin = project["origin"] {
            let fields = try object(origin)
            try require(ProjectOrigin.Kind(rawValue: try string(fields["kind"])) != nil)
            _ = try uuid(fields["projectID"])
            _ = try uuid(fields["revisionID"])
        }

        // 모양
        var revisions: [SourceRevision] = []
        for fields in try objects(top["revisions"]) {
            let schemaVersion = try integer(fields["snapshotSchemaVersion"])
            try require(schemaVersion >= 1)
            let raw = try object(fields["snapshot"])
            let id = try uuid(fields["id"])
            let sequence = try integer(fields["sequence"])
            let recordedAt = try date(fields["recordedAt"])
            let causeText = try string(fields["cause"])
            let restoredFrom = try optionalUUID(fields["restoredFromRevisionID"])
            let projectName = try string(fields["projectName"])
            // 관계: 칸과 구성 기록 안의 값이 같아야 하고, 구성 기록을 이 앱이 읽을 수 있어야 한다.
            try require(raw["schemaVersion"] == .int(schemaVersion) && raw["projectName"] == .string(projectName))
            guard let encoded = try? JSONEncoder().encode(JSONValue.object(raw)),
                  let snapshot = try? SnapshotCodec.decode(encoded) else { throw Invalid() }
            revisions.append(SourceRevision(
                id: id, sequence: sequence, recordedAt: recordedAt, causeText: causeText, restoredFrom: restoredFrom,
                projectName: projectName, schemaVersion: schemaVersion, raw: raw, snapshot: snapshot
            ))
        }

        struct SourceReference { var id: UUID; var kind: LinkedTarget.Kind; var initialPath: String; var lastResolvedPath: String? }
        var references: [SourceReference] = []
        for fields in try objects(top["references"]) {
            let kind: LinkedTarget.Kind
            switch try string(fields["kind"]) {
            case "file": kind = .file
            case "folder": kind = .folder
            default: throw Invalid()
            }
            let initialPath = try string(fields["initialPath"])
            let lastResolvedPath = try fields["lastResolvedPath"].map { try string($0) }
            try require(initialPath.hasPrefix("/") && (lastResolvedPath?.hasPrefix("/") ?? true))
            references.append(SourceReference(
                id: try uuid(fields["id"]), kind: kind, initialPath: initialPath, lastResolvedPath: lastResolvedPath
            ))
        }

        struct SourceAttachment { var id: UUID; var path: String; var mediaType: String; var byteCount: Int; var order: Int }
        struct SourceCheckpoint {
            var id: UUID; var revisionID: UUID; var title: String; var progressNote: String; var nextSteps: String
            var createdAt: Date; var attachments: [SourceAttachment]
        }
        var checkpoints: [SourceCheckpoint] = []
        for fields in try objects(top["checkpoints"]) {
            let attachments = try objects(fields["attachments"]).map { item in
                let byteCount = try integer(item["byteCount"])
                try require(byteCount >= 0)
                return SourceAttachment(
                    id: try uuid(item["id"]), path: try string(item["path"]), mediaType: try string(item["mediaType"]),
                    byteCount: byteCount, order: try integer(item["order"])
                )
            }
            try require(Set(attachments.map(\.order)).count == attachments.count)
            checkpoints.append(SourceCheckpoint(
                id: try uuid(fields["id"]), revisionID: try uuid(fields["revisionID"]), title: try string(fields["title"]),
                progressNote: try string(fields["progressNote"]), nextSteps: try string(fields["nextSteps"]),
                createdAt: try date(fields["createdAt"]), attachments: attachments.sorted { $0.order < $1.order }
            ))
        }

        // 관계
        try require(!revisions.isEmpty)
        let revisionIDs = Set(revisions.map(\.id))
        try require(revisionIDs.count == revisions.count && Set(revisions.map(\.sequence)).count == revisions.count)
        try require(revisions.allSatisfy { $0.sequence >= 1 && $0.sequence < Int.max })
        try require(revisionIDs.contains(sourceCurrentID))
        try require(Set(references.map(\.id)).count == references.count)
        try require(Set(checkpoints.map(\.id)).count == checkpoints.count)
        let attachmentIDs = checkpoints.flatMap { $0.attachments.map(\.id) }
        try require(Set(attachmentIDs).count == attachmentIDs.count)
        try require(checkpoints.allSatisfy { revisionIDs.contains($0.revisionID) })

        let referenceKinds = Dictionary(uniqueKeysWithValues: references.map { ($0.id, $0.kind) })
        var nodeKinds: [UUID: NodeKind] = [:]
        var usedReferences = Set<UUID>()
        for revision in revisions {
            try require(RevisionCause(storedText: revision.causeText, source: revision.restoredFrom) != nil)
            try require(revision.restoredFrom.map(revisionIDs.contains) ?? true)
            try require(SnapshotValidator.violations(in: revision.snapshot).isEmpty)
            for node in revision.snapshot.nodes {
                // 같은 Node ID는 묶음 전체에서 한 항목이다. 종류가 달라지면 같은 항목일 수 없다.
                try require(nodeKinds.updateValue(node.kind, forKey: node.id).map { $0 == node.kind } ?? true)
                guard let referenceID = node.referenceID else { continue }
                guard let kind = referenceKinds[referenceID], kind.nodeKind == node.kind else { throw Invalid() }
                usedReferences.insert(referenceID)
            }
        }

        // 재매핑
        revisions.sort { $0.sequence < $1.sequence }
        let newRevisionIDs = Dictionary(uniqueKeysWithValues: revisions.map { ($0.id, makeID()) })
        var newNodeIDs: [UUID: UUID] = [:]
        for revision in revisions {
            for node in revision.snapshot.nodes where newNodeIDs[node.id] == nil {
                newNodeIDs[node.id] = makeID()
            }
        }
        let keptReferences = references.filter { usedReferences.contains($0.id) }
        let newReferenceIDs = Dictionary(uniqueKeysWithValues: keptReferences.map { ($0.id, makeID()) })

        func remapped(_ raw: Fields, schemaVersion: Int) throws -> Data {
            var fields = raw
            fields["schemaVersion"] = .int(schemaVersion)
            guard case let .array(nodes) = raw["nodes"] else { throw Invalid() }
            fields["nodes"] = .array(try nodes.map { value in
                var node = try object(value)
                func replace(_ key: String, with map: [UUID: UUID]) throws {
                    guard let old = node[key] else { return }
                    guard let new = map[try uuid(old)] else { throw Invalid() }
                    node[key] = .string(new.uuidString)
                }
                try replace("id", with: newNodeIDs)
                try replace("parentID", with: newNodeIDs)
                try replace("referenceID", with: newReferenceIDs)
                return .object(node)
            })
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            return try encoder.encode(JSONValue.object(fields))
        }

        var planned: [BoardImportPlan.Revision] = []
        for revision in revisions {
            guard let id = newRevisionIDs[revision.id] else { throw Invalid() }
            planned.append(.init(
                id: id, sequence: revision.sequence, recordedAt: revision.recordedAt, causeText: revision.causeText,
                restoredFromRevisionID: revision.restoredFrom.flatMap { newRevisionIDs[$0] }, projectName: revision.projectName,
                snapshotSchemaVersion: revision.schemaVersion,
                snapshotData: try remapped(revision.raw, schemaVersion: revision.schemaVersion)
            ))
        }
        guard let current = revisions.first(where: { $0.id == sourceCurrentID }), let last = revisions.last else { throw Invalid() }
        // 새로 쓰는 기록이므로 현재 버전으로 쓴다(0021). 버전 1에는 용도가 없어 뜻이 같다.
        let importRevision = BoardImportPlan.Revision(
            id: makeID(), sequence: last.sequence + 1, recordedAt: importedAt, causeText: RevisionCause.imported.storedForm.text,
            restoredFromRevisionID: nil, projectName: current.projectName, snapshotSchemaVersion: SnapshotCodec.currentSchemaVersion,
            snapshotData: try remapped(current.raw, schemaVersion: SnapshotCodec.currentSchemaVersion)
        )
        planned.append(importRevision)

        let plannedCheckpoints = try checkpoints.map { checkpoint in
            guard let revisionID = newRevisionIDs[checkpoint.revisionID] else { throw Invalid() }
            return BoardImportPlan.Checkpoint(
                id: makeID(), revisionID: revisionID, title: checkpoint.title, progressNote: checkpoint.progressNote,
                nextSteps: checkpoint.nextSteps, createdAt: checkpoint.createdAt,
                attachments: checkpoint.attachments.map {
                    .init(id: makeID(), bundlePath: $0.path, mediaType: $0.mediaType, byteCount: $0.byteCount)
                }
            )
        }

        return BoardImportPlan(
            project: ProjectRecord(
                id: makeID(), createdAt: importedAt, currentRevisionID: importRevision.id, archivedAt: nil,
                origin: ProjectOrigin(kind: .import, sourceProjectID: sourceProjectID, sourceRevisionID: sourceCurrentID)
            ),
            revisions: planned,
            references: try keptReferences.map { reference in
                guard let id = newReferenceIDs[reference.id] else { throw Invalid() }
                return .init(id: id, kind: reference.kind, initialPath: reference.initialPath, lastResolvedPath: reference.lastResolvedPath)
            },
            checkpoints: plannedCheckpoints,
            boardName: current.projectName,
            currentLinkedItemCount: current.snapshot.nodes.count { $0.kind == .file || $0.kind == .folder }
        )
    }
}
