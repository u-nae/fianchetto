import Foundation

/// 구성 기록 원문을 값 그대로 옮기기 위한 JSON 값. 모르는 칸과 모르는 값도 잃지 않는다(0039).
/// 숫자는 정수로 읽히면 int, 아니면 double이다.
enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case let .bool(value): try container.encode(value)
        case let .int(value): try container.encode(value)
        case let .double(value): try container.encode(value)
        case let .string(value): try container.encode(value)
        case let .array(value): try container.encode(value)
        case let .object(value): try container.encode(value)
        }
    }
}

/// 내보내기 묶음의 manifest.json, 형식 버전 1(0039).
/// 값이 없는 선택 필드는 키를 두지 않고, 목록은 비어도 키를 둔다.
struct BoardExportManifest: Codable, Equatable, Sendable {
    static let formatName = "fianchetto.board-export"
    static let currentFormatVersion = 1

    struct Origin: Codable, Equatable, Sendable {
        var kind: String
        var projectID: UUID
        var revisionID: UUID
    }

    struct Project: Codable, Equatable, Sendable {
        var id: UUID
        var createdAt: Date
        var currentRevisionID: UUID
        var archivedAt: Date?
        var origin: Origin?
    }

    struct Revision: Codable, Equatable, Sendable {
        var id: UUID
        var sequence: Int
        var recordedAt: Date
        /// 저장된 원인 문자열 그대로.
        var cause: String
        var restoredFromRevisionID: UUID?
        var projectName: String
        var snapshotSchemaVersion: Int
        /// 저장된 구성 기록을 다시 만들지 않고 값 그대로 옮긴 것.
        var snapshot: JSONValue
    }

    /// 접근 정보는 넣지 않는다(다른 기기에서 쓸 수 없고 가져오기는 경로로 다시 연결한다, 0039).
    struct Reference: Codable, Equatable, Sendable {
        var id: UUID
        var kind: String
        var initialPath: String
        var lastResolvedPath: String?
    }

    struct Attachment: Codable, Equatable, Sendable {
        var id: UUID
        /// 묶음 폴더 기준 상대 경로.
        var path: String
        var mediaType: String
        var byteCount: Int
        var order: Int
    }

    struct Checkpoint: Codable, Equatable, Sendable {
        var id: UUID
        var revisionID: UUID
        var title: String
        var progressNote: String
        var nextSteps: String
        var createdAt: Date
        var attachments: [Attachment]
    }

    var format: String
    var formatVersion: Int
    var exportedAt: Date
    var project: Project
    var revisions: [Revision]
    var references: [Reference]
    var checkpoints: [Checkpoint]

    /// UTF-8, 키 정렬, 들여쓰기. 같은 값이면 같은 바이트다.
    /// 시각은 2001-01-01T00:00:00Z 기준 초(소수 포함) 숫자, UUID는 대문자 하이픈 문자열이다.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .deferredToDate
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> BoardExportManifest {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        return try decoder.decode(BoardExportManifest.self, from: data)
    }
}

/// 저장소가 Board 하나에 대해 읽어 준 원본 레코드. 구성 기록은 해석하지 않은 바이트 그대로다.
struct BoardExportSource: Sendable {
    struct StoredRevision: Sendable {
        var id: UUID
        var sequence: Int
        var recordedAt: Date
        var causeText: String
        var restoredFromRevisionID: UUID?
        var projectName: String
        var snapshotSchemaVersion: Int
        var snapshotData: Data
    }

    var project: ProjectRecord
    /// 순번 오름차순.
    var revisions: [StoredRevision]
    /// 어느 revision이든 쓰인 참조 가운데 저장소에서 찾은 것.
    var references: [ResourceReferenceRecord]
    /// 연결 revision이 이 Board의 revision인 것만.
    var checkpoints: [CheckpointRecord]
}

/// 저장소 읽기 결과. 읽기 자체의 실패는 값이 아니라 throw다.
enum BoardExportRead: Sendable {
    case projectNotFound
    /// Board 레코드를 해석할 수 없다(일부만 채운 출처 칸 등).
    case projectDamaged
    /// revision·참조 레코드 가운데 해석할 수 없는 것이 있다.
    case recordsUnreadable
    case found(BoardExportSource)
}

struct BoardExportPlan: Equatable, Sendable {
    /// 묶음에 복사할 첨부 하나.
    struct PlannedAttachment: Equatable, Sendable {
        var id: UUID
        /// 첨부 저장 폴더 기준 상대 경로.
        var storedRelativePath: String
        var byteCount: Int
        /// 묶음의 attachments 폴더 안에서 쓸 이름.
        var bundleFileName: String
    }

    var manifest: BoardExportManifest
    var attachments: [PlannedAttachment]
    /// 현재 revision의 Board 이름. 묶음 폴더 이름의 바탕이다.
    var boardName: String
}

/// 원본 레코드가 값 손실 없이 묶음으로 옮겨지는지 판정하고 manifest를 만든다(0039: 하나라도 읽을 수 없으면 전체 거부).
enum BoardExportPlanner {
    enum Result: Equatable, Sendable {
        case unreadableRecord
        case attachmentUnavailable
        case ready(BoardExportPlan)
    }

    static let attachmentsFolderName = "attachments"
    private static let fileExtensions = ["image/png": "png", "image/jpeg": "jpg"]

    static func plan(_ source: BoardExportSource, exportedAt: Date) -> Result {
        let revisionIDs = Set(source.revisions.map(\.id))
        guard revisionIDs.contains(source.project.currentRevisionID) else { return .unreadableRecord }
        let knownReferences = Set(source.references.map(\.id))

        var revisions: [BoardExportManifest.Revision] = []
        for stored in source.revisions {
            guard let snapshot = try? SnapshotCodec.decode(stored.snapshotData),
                  let raw = try? JSONDecoder().decode(JSONValue.self, from: stored.snapshotData),
                  case let .object(fields) = raw,
                  fields["projectName"] == .string(stored.projectName),
                  fields["schemaVersion"] == .int(stored.snapshotSchemaVersion) else { return .unreadableRecord }
            if let restoredFrom = stored.restoredFromRevisionID, !revisionIDs.contains(restoredFrom) { return .unreadableRecord }
            guard snapshot.nodes.allSatisfy({ $0.referenceID.map(knownReferences.contains) ?? true }) else { return .unreadableRecord }
            revisions.append(.init(
                id: stored.id, sequence: stored.sequence, recordedAt: stored.recordedAt, cause: stored.causeText,
                restoredFromRevisionID: stored.restoredFromRevisionID, projectName: stored.projectName,
                snapshotSchemaVersion: stored.snapshotSchemaVersion, snapshot: raw
            ))
        }
        revisions.sort { $0.sequence < $1.sequence }

        var planned: [BoardExportPlan.PlannedAttachment] = []
        var checkpoints: [BoardExportManifest.Checkpoint] = []
        let ordered = source.checkpoints.sorted {
            $0.createdAt == $1.createdAt ? $0.id.uuidString < $1.id.uuidString : $0.createdAt < $1.createdAt
        }
        for checkpoint in ordered {
            var attachments: [BoardExportManifest.Attachment] = []
            for (order, attachment) in checkpoint.attachments.enumerated() {
                guard let fileExtension = fileExtensions[attachment.mediaType] else { return .attachmentUnavailable }
                let fileName = "\(attachment.id.uuidString).\(fileExtension)"
                planned.append(.init(
                    id: attachment.id, storedRelativePath: attachment.relativePath, byteCount: attachment.byteCount,
                    bundleFileName: fileName
                ))
                attachments.append(.init(
                    id: attachment.id, path: "\(attachmentsFolderName)/\(fileName)", mediaType: attachment.mediaType,
                    byteCount: attachment.byteCount, order: order
                ))
            }
            checkpoints.append(.init(
                id: checkpoint.id, revisionID: checkpoint.revisionID, title: checkpoint.title,
                progressNote: checkpoint.progressNote, nextSteps: checkpoint.nextSteps, createdAt: checkpoint.createdAt,
                attachments: attachments
            ))
        }

        let project = source.project
        let manifest = BoardExportManifest(
            format: BoardExportManifest.formatName, formatVersion: BoardExportManifest.currentFormatVersion, exportedAt: exportedAt,
            project: .init(
                id: project.id, createdAt: project.createdAt, currentRevisionID: project.currentRevisionID,
                archivedAt: project.archivedAt,
                origin: project.origin.map {
                    .init(kind: $0.kind.rawValue, projectID: $0.sourceProjectID, revisionID: $0.sourceRevisionID)
                }
            ),
            revisions: revisions,
            references: source.references.sorted { $0.id.uuidString < $1.id.uuidString }.map {
                .init(id: $0.id, kind: kindText($0.kind), initialPath: $0.initialPath, lastResolvedPath: $0.lastResolvedPath)
            },
            checkpoints: checkpoints
        )
        let boardName = source.revisions.first { $0.id == project.currentRevisionID }?.projectName ?? ""
        return .ready(BoardExportPlan(manifest: manifest, attachments: planned, boardName: boardName))
    }

    private static func kindText(_ kind: LinkedTarget.Kind) -> String {
        switch kind {
        case .file: "file"
        case .folder: "folder"
        }
    }
}

/// 묶음 폴더 이름(0039): 정리한 Board 이름 뒤에 ' 내보내기'를 붙인다.
enum ExportFolderName {
    static let suffix = " 내보내기"
    static let fallback = "Board"
    /// 정리한 Board 이름의 UTF-8 바이트 상한. 접미사와 번호를 더해도 파일 이름 한도(255바이트) 안이다.
    static let maximumNameBytes = 200

    /// index 1은 번호 없음, 2 이상은 뒤에 ' 2', ' 3'…을 붙인다.
    static func name(forBoardNamed boardName: String, index: Int) -> String {
        let base = sanitized(boardName) + suffix
        return index > 1 ? "\(base) \(index)" : base
    }

    /// 경로 구분 글자를 '-'로, 제어 문자를 공백으로 바꾸고, 이어진 공백을 줄이고, 앞쪽 점과 앞뒤 공백을 없애고, 길이를 자른다.
    static func sanitized(_ boardName: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in boardName.unicodeScalars {
            if scalar == "/" || scalar == ":" {
                scalars.append("-")
            } else if scalar.properties.generalCategory == .control || CharacterSet.newlines.contains(scalar) {
                // 서식 문자(글자를 잇는 ZWJ 등)는 제어 문자가 아니므로 그대로 둔다.
                scalars.append(" ")
            } else {
                scalars.append(scalar)
            }
        }
        var name = String(scalars).split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        // 점과 공백이 번갈아 앞에 올 수 있으므로 더 줄지 않을 때까지 없앤다(숨김 폴더가 되지 않게).
        while let first = name.first, first == "." || first == " " { name.removeFirst() }
        var cut = ""
        var bytes = 0
        for character in name {
            let size = String(character).utf8.count
            guard bytes + size <= maximumNameBytes else { break }
            cut.append(character)
            bytes += size
        }
        name = cut.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? fallback : name
    }
}

/// 첨부 레코드의 상대 경로를 첨부 저장 폴더 안의 파일로 푼다. 폴더 밖을 가리키면 풀지 않는다.
enum AttachmentLocation {
    static func resolve(_ relativePath: String, under directory: URL) -> URL? {
        guard !relativePath.isEmpty, !relativePath.hasPrefix("/") else { return nil }
        let root = directory.standardizedFileURL.path(percentEncoded: false)
        let base = root.hasSuffix("/") ? root : root + "/"
        let resolved = directory.appending(path: relativePath, directoryHint: .notDirectory).standardizedFileURL
        let path = resolved.path(percentEncoded: false)
        guard path.hasPrefix(base), path.count > base.count else { return nil }
        return resolved
    }
}
