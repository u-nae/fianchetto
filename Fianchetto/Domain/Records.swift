import Foundation

/// 복제·가져오기로 만든 프로젝트의 출처. 세 값이 모두 있어야 한다(0005).
struct ProjectOrigin: Hashable, Sendable {
    enum Kind: String, Sendable {
        case duplicate
        case `import`
    }

    var kind: Kind
    var sourceProjectID: UUID
    var sourceRevisionID: UUID
}

/// 프로젝트 목록 관리 정보. 이름과 구성은 현재 revision이 가진다(0007).
struct ProjectRecord: Hashable, Sendable {
    var id: UUID
    var createdAt: Date
    var currentRevisionID: UUID
    var archivedAt: Date?
    var origin: ProjectOrigin?
}

/// revision이 생긴 원인(0005). 복원 출처는 restored에만 있다.
enum RevisionCause: Hashable, Sendable {
    /// W03 편집 연산과 같은 이름.
    enum EditKind: String, CaseIterable, Sendable {
        case renameProject
        case addGroup
        case addLinkedItems
        case addWebLink
        case renameNode
        case changeURL
        case move
        case remove
        case replaceTarget
        case changePurpose
    }

    case created
    case edited(EditKind)
    case restored(from: UUID)
    case duplicated
    case imported
}

extension RevisionCause {
    /// 저장하는 원인 문자열과 복원 출처.
    var storedForm: (text: String, source: UUID?) {
        switch self {
        case .created: ("created", nil)
        case let .edited(kind): (kind.rawValue, nil)
        case let .restored(source): ("restored", source)
        case .duplicated: ("duplicated", nil)
        case .imported: ("imported", nil)
        }
    }

    /// 복원 출처는 restored에만 있어야 한다(0005). 어긋나거나 모르는 값이면 nil.
    init?(storedText: String, source: UUID?) {
        switch (storedText, source) {
        case let ("restored", .some(source)): self = .restored(from: source)
        case (_, .some), ("restored", nil): return nil
        case ("created", nil): self = .created
        case ("duplicated", nil): self = .duplicated
        case ("imported", nil): self = .imported
        default:
            guard let kind = EditKind(rawValue: storedText) else { return nil }
            self = .edited(kind)
        }
    }
}

/// 새 revision 하나. 프로젝트 이름과 스냅샷 schema version은 스냅샷에서 만든다.
struct RevisionDraft: Sendable {
    var id: UUID
    var projectID: UUID
    var sequence: Int
    var recordedAt: Date
    var cause: RevisionCause
    var snapshot: ConfigurationSnapshot
}

/// 스냅샷을 디코딩하지 않고 읽는 revision 목록 정보.
struct RevisionSummary: Hashable, Sendable {
    var id: UUID
    var projectID: UUID
    var sequence: Int
    var recordedAt: Date
    var cause: RevisionCause
    var projectName: String
}

/// 실제 대상 접근 정보. 북마크·마지막 해석 경로는 운영 정보로 갱신되며 revision을 바꾸지 않는다(0003, 불변식 8).
struct ResourceReferenceRecord: Hashable, Sendable {
    var id: UUID
    var initialPath: String
    var kind: LinkedTarget.Kind
    var bookmarkData: Data
    var lastResolvedPath: String?
}

struct AttachmentRecord: Hashable, Sendable {
    var id: UUID
    /// 앱 저장소 안의 상대 경로.
    var relativePath: String
    var mediaType: String
    var byteCount: Int
}

/// 저장 후 불변인 체크포인트. 첨부는 순서대로다.
struct CheckpointRecord: Hashable, Sendable {
    var id: UUID
    var revisionID: UUID
    var title: String
    var progressNote: String
    var nextSteps: String
    var createdAt: Date
    var attachments: [AttachmentRecord]
}

/// 이력 탭 체크포인트 행의 목록 정보(W22). 메모 본문은 싣지 않는다. 연결 revision의 순번을 함께 둔다.
struct CheckpointSummary: Hashable, Sendable, Identifiable {
    var id: UUID
    var revisionID: UUID
    var sequence: Int
    var title: String
    var createdAt: Date
}

/// Board 목록 한 줄. 이름은 현재 revision이 가진다(0007).
struct ProjectListing: Hashable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var createdAt: Date
    var archivedAt: Date?
}
