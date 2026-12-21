import Foundation

/// 묶음 안의 이름 하나가 무엇인지. 심볼릭 링크는 따라가지 않고 링크로 본다.
enum ImportItemKind: Equatable, Sendable {
    case missing
    case regularFile(size: Int)
    case directory
    case symbolicLink
    case other
}

/// 가져오기가 쓰는 파일 동작(W25). 읽기·쓰기 실패를 단계별로 재현할 수 있게 경계로 둔다.
protocol ImportFileSystem: Sendable {
    /// 없으면 missing. 상태를 확인할 수 없으면 던진다(없다고 단정하지 않는다).
    func itemKind(at url: URL) throws -> ImportItemKind
    func readFile(at url: URL) throws -> Data
    /// 중간 폴더까지 만든다. 이미 있으면 아무것도 하지 않는다.
    func ensureDirectory(at url: URL) throws
    /// 이미 있으면 던진다(덮어쓰지 않는다).
    func writeFile(_ data: Data, to url: URL) throws
    func removeItem(at url: URL) throws
}

struct FoundationImportFileSystem: ImportFileSystem {
    func itemKind(at url: URL) throws -> ImportItemKind {
        let attributes: [FileAttributeKey: Any]
        do {
            // 링크를 따라가지 않는다. 폴더 표시(끝의 /)가 붙은 URL로 물어도 찾도록 path를 쓴다.
            attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return .missing
        }
        switch attributes[.type] as? FileAttributeType {
        case .typeRegular: return .regularFile(size: (attributes[.size] as? NSNumber)?.intValue ?? 0)
        case .typeDirectory: return .directory
        case .typeSymbolicLink: return .symbolicLink
        default: return .other
        }
    }

    func readFile(at url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    func ensureDirectory(at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func writeFile(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .withoutOverwriting)
    }

    func removeItem(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
