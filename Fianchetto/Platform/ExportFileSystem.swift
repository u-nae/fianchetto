import Foundation

/// 내보내기가 쓰는 파일 동작(W24). 쓰기 실패를 단계별로 재현할 수 있게 경계로 둔다.
protocol ExportFileSystem: Sendable {
    func itemExists(at url: URL) -> Bool
    /// 일반 파일의 크기. 없거나 일반 파일이 아니면 nil. 상태를 확인할 수 없으면 던진다.
    func fileSize(at url: URL) throws -> Int?
    func readFile(at url: URL) throws -> Data
    /// 중간 폴더를 만들지 않는다. 이미 있으면 던진다.
    func createDirectory(at url: URL) throws
    func writeFile(_ data: Data, to url: URL) throws
    func moveItem(at source: URL, to destination: URL) throws
    func removeItem(at url: URL) throws
}

struct FoundationExportFileSystem: ExportFileSystem {
    func itemExists(at url: URL) -> Bool {
        // 끊어진 심볼릭 링크도 이름을 차지하므로 링크를 따라가지 않고 본다. 폴더 표시(끝의 /)가 붙은 URL로 파일을 물어도 찾도록 path를 쓴다.
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    func fileSize(at url: URL) throws -> Int? {
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
        guard attributes[.type] as? FileAttributeType == .typeRegular else { return nil }
        return (attributes[.size] as? NSNumber)?.intValue
    }

    func readFile(at url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    func createDirectory(at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }

    func writeFile(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .withoutOverwriting)
    }

    func moveItem(at source: URL, to destination: URL) throws {
        try FileManager.default.moveItem(at: source, to: destination)
    }

    func removeItem(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
