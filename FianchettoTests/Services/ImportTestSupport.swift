import Foundation
import SwiftData
import Synchronization
import Testing
@testable import Fianchetto

/// 가져오기가 파일 시스템에 하는 일의 단계. 테스트가 단계별 실패를 정한다.
enum ImportFileStep: Hashable, Sendable {
    /// manifest.json이 있는지·어떤 종류인지 확인.
    case manifestKind
    case manifestRead
    /// 묶음의 attachments 폴더나 그 안의 첨부 파일 상태 확인.
    case attachmentKind
    case attachmentRead
    /// 첨부 저장 폴더 만들기.
    case ensureDirectory
    /// 첨부 저장 폴더에 쓰기.
    case attachmentWrite
    case remove
}

/// 실제 파일 시스템을 감싸고, 정한 단계의 정한 번째 호출에서 던진다. 쓰기 대상과 호출 스레드를 기록한다.
final class FaultingImportFileSystem: ImportFileSystem {
    private let real = FoundationImportFileSystem()
    private struct State {
        var failAt: [ImportFileStep: Set<Int>] = [:]
        var always: Set<ImportFileStep> = []
        var calls: [ImportFileStep: Int] = [:]
        var writes: [URL] = []
        var onMain: [Bool] = []
    }

    private let state = Mutex(State())
    /// 첨부 저장 폴더. 이 아래의 상태 확인은 묶음 확인 단계로 세지 않는다.
    let storeAttachments: URL

    init(storeAttachments: URL) { self.storeAttachments = storeAttachments }

    /// 그 단계의 call번째(1부터) 호출이 실패한다.
    func fail(_ step: ImportFileStep, atCall call: Int = 1) { state.withLock { _ = $0.failAt[step, default: []].insert(call) } }
    func failAlways(_ step: ImportFileStep) { state.withLock { _ = $0.always.insert(step) } }
    func stopFailing() { state.withLock { $0.failAt = [:]; $0.always = [] } }

    /// 폴더 만들기·파일 쓰기·지우기의 대상.
    var writes: [URL] { state.withLock { $0.writes } }
    var calledOnMainThread: [Bool] { state.withLock { $0.onMain } }

    private func pass(_ step: ImportFileStep?, write: URL? = nil) throws {
        let fail = state.withLock { state -> Bool in
            state.onMain.append(Thread.isMainThread)
            if let write { state.writes.append(write) }
            guard let step else { return false }
            let call = (state.calls[step] ?? 0) + 1
            state.calls[step] = call
            return state.always.contains(step) || state.failAt[step]?.contains(call) == true
        }
        if fail { throw InjectedSaveFailure() }
    }

    private func isInStore(_ url: URL) -> Bool {
        url.standardizedFileURL.path.hasPrefix(storeAttachments.standardizedFileURL.path)
    }

    func itemKind(at url: URL) throws -> ImportItemKind {
        if isInStore(url) {
            try pass(nil)
        } else {
            try pass(url.lastPathComponent == "manifest.json" ? .manifestKind : .attachmentKind)
        }
        return try real.itemKind(at: url)
    }

    func readFile(at url: URL) throws -> Data {
        try pass(url.lastPathComponent == "manifest.json" ? .manifestRead : .attachmentRead)
        return try real.readFile(at: url)
    }

    func ensureDirectory(at url: URL) throws {
        try pass(.ensureDirectory, write: url)
        try real.ensureDirectory(at: url)
    }

    func writeFile(_ data: Data, to url: URL) throws {
        try pass(.attachmentWrite, write: url)
        try real.writeFile(data, to: url)
    }

    func removeItem(at url: URL) throws {
        try pass(.remove, write: url)
        try real.removeItem(at: url)
    }
}

/// 가져오기 서비스 테스트 묶음: Board "기존"이 든 실제 저장소, 묶음 폴더 "서비스 A 내보내기", 실패를 주입할 수 있는 파일 시스템, 고정 시각 T.
struct ImportHarness {
    let stored: ImportStoreHarness
    let files: FaultingImportFileSystem
    let bundle: URL
    let service: BoardImportService
    var directory: URL { stored.directory }
    var store: ProjectStore { stored.store }
    var attachmentsDirectory: URL { stored.attachmentsDirectory }

    /// attachments가 nil이면 묶음에 attachments 폴더를 만들지 않는다.
    init(
        directory: URL, attachments: [String: Data]? = ["X1.png": BoardImportFixture.x1Bytes],
        mutate: (inout BoardImportFixture) -> Void = { _ in }
    ) throws {
        stored = try ImportStoreHarness(directory: directory)
        files = FaultingImportFileSystem(storeAttachments: stored.attachmentsDirectory)
        bundle = directory.appending(path: "고른 곳/서비스 A 내보내기", directoryHint: .isDirectory)
        try BoardImportFixture.writeBundle(at: bundle, manifest: BoardImportFixture.manifest(mutate), attachments: attachments)
        service = BoardImportService(
            store: stored.store, files: files, attachmentsDirectory: stored.attachmentsDirectory,
            now: { BoardImportFixture.importedAt }, makeID: BoardImportFixture.sequentialIDs()
        )
    }

    func importBundle(at folder: URL? = nil) async -> BoardImportOutcome {
        await service.importBundle(at: folder ?? bundle)
    }

    func rows() throws -> [String] { try stored.rows() }

    /// 첨부 저장 폴더의 이름 목록(정렬). 폴더가 없으면 빈 목록.
    func attachmentEntries() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: attachmentsDirectory.path)) ?? []).sorted()
    }

    var manifestURL: URL { bundle.appending(path: "manifest.json") }
    var bundleAttachments: URL { bundle.appending(path: "attachments", directoryHint: .isDirectory) }

    /// 폴더 아래 모든 항목의 상대 경로, 바이트, 수정 시각.
    static func fingerprint(_ folder: URL) throws -> [String] {
        let names = try FileManager.default.subpathsOfDirectory(atPath: folder.path).sorted()
        return try names.map { name in
            let url = folder.appending(path: name)
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            let modified = (attributes[.modificationDate] as? Date)?.timeIntervalSinceReferenceDate ?? 0
            let bytes = attributes[.type] as? FileAttributeType == .typeRegular ? try Data(contentsOf: url).base64EncodedString() : "-"
            return "\(name) \(modified) \(bytes)"
        }
    }
}

/// 테스트가 정한 시각을 그대로 돌려주는 시계.
final class SettableClock: Sendable {
    private let value: Mutex<Date>
    init(_ date: Date) { value = Mutex(date) }
    func set(_ date: Date) { value.withLock { $0 = date } }
    func now() -> Date { value.withLock { $0 } }
}

extension BoardImportOutcome {
    var projectID: UUID? {
        if case let .imported(projectID, _, _) = self { projectID } else { nil }
    }
}
