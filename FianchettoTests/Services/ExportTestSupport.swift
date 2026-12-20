import Foundation
import SwiftData
import Synchronization
import Testing
@testable import Fianchetto

/// 내보내기가 파일 시스템에 하는 일의 단계. 테스트가 단계별 실패를 정한다.
enum ExportFileStep: Hashable, Sendable, CaseIterable {
    case attachmentStatus, readAttachment, createStaging, writeAttachment, writeManifest, moveToFinal, removeStaging
}

/// 실제 파일 시스템을 감싸고, 정한 단계에서 정한 횟수만큼 던진다. 쓰기·읽기 대상과 호출 스레드를 기록한다.
final class FaultingExportFileSystem: ExportFileSystem {
    private let real = FoundationExportFileSystem()
    private let state = Mutex((failures: [ExportFileStep: Int](), writes: [URL](), reads: [URL](), onMain: [Bool]()))

    func fail(_ step: ExportFileStep, times: Int = 1) { state.withLock { $0.failures[step] = times } }

    /// 폴더 만들기·파일 쓰기·옮기기의 대상(옮기기는 도착 위치).
    var writes: [URL] { state.withLock { $0.writes } }
    /// 내용을 읽은 파일.
    var reads: [URL] { state.withLock { $0.reads } }
    var calledOnMainThread: [Bool] { state.withLock { $0.onMain } }

    private func pass(_ step: ExportFileStep?) throws {
        let fail = state.withLock { state -> Bool in
            state.onMain.append(Thread.isMainThread)
            guard let step, let left = state.failures[step], left > 0 else { return false }
            state.failures[step] = left - 1
            return true
        }
        if fail { throw InjectedSaveFailure() }
    }

    func itemExists(at url: URL) -> Bool { real.itemExists(at: url) }

    func fileSize(at url: URL) throws -> Int? {
        try pass(.attachmentStatus)
        return try real.fileSize(at: url)
    }

    func readFile(at url: URL) throws -> Data {
        state.withLock { $0.reads.append(url) }
        try pass(.readAttachment)
        return try real.readFile(at: url)
    }

    func createDirectory(at url: URL) throws {
        state.withLock { $0.writes.append(url) }
        try pass(url.lastPathComponent.hasPrefix(".fianchetto-export-") ? .createStaging : nil)
        try real.createDirectory(at: url)
    }

    func writeFile(_ data: Data, to url: URL) throws {
        state.withLock { $0.writes.append(url) }
        try pass(url.lastPathComponent == "manifest.json" ? .writeManifest : .writeAttachment)
        try real.writeFile(data, to: url)
    }

    func moveItem(at source: URL, to destination: URL) throws {
        state.withLock { $0.writes.append(destination) }
        try pass(.moveToFinal)
        try real.moveItem(at: source, to: destination)
    }

    func removeItem(at url: URL) throws {
        try pass(.removeStaging)
        try real.removeItem(at: url)
    }
}

/// 저장소 읽기 단계의 실패 지점.
final class ExportReadFault: Sendable {
    private let failing = Mutex(Set<ExportReadStage>())
    func fail(_ stage: ExportReadStage) { failing.withLock { _ = $0.insert(stage) } }
    func check(_ stage: ExportReadStage) throws {
        if failing.withLock({ $0.contains(stage) }) { throw InjectedSaveFailure() }
    }
}

/// 명세 Background의 Board "서비스 A": revision 5개, 참조 R1·R2, 체크포인트 C1·C2.
enum ExportSeed {
    static let projectID = fixedID(800)
    static let revisionIDs = [fixedID(811), fixedID(812), fixedID(813), fixedID(814), fixedID(815)]
    static let r1 = fixedID(821), r2 = fixedID(822)
    static let c1 = fixedID(831), c2 = fixedID(832)
    static let node = fixedID(841)
    static let bookmarkR1 = Data("bookmark-R1-access-data".utf8), bookmarkR2 = Data("bookmark-R2-access-data".utf8)
    static let createdAt = date(0)
    static let boardName = "서비스 A"

    static func snapshot(reference: UUID?, path: String = "", name: String = "api") -> ConfigurationSnapshot {
        ConfigurationSnapshot(projectName: boardName, nodes: reference.map {
            [ConfigurationNode(id: node, kind: .folder, displayName: name, sortIndex: 0, referenceID: $0, recordedPath: path, purpose: "source")]
        } ?? [])
    }

    static let snapshots: [ConfigurationSnapshot] = [
        snapshot(reference: nil),
        snapshot(reference: r1, path: "/dev/api"),
        snapshot(reference: r2, path: "/dev/api-v2"),
        snapshot(reference: r2, path: "/dev/api-v2", name: "api v2"),
        snapshot(reference: r1, path: "/dev/api"),
    ]
    static let causes: [RevisionCause] = [
        .created, .edited(.addLinkedItems), .edited(.replaceTarget), .edited(.renameNode), .restored(from: revisionIDs[1]),
    ]
    static let causeTexts = ["created", "addLinkedItems", "replaceTarget", "renameNode", "restored"]

    static func insert(into store: StoreAdapter) throws {
        try store.insert(ProjectRecord(id: projectID, createdAt: createdAt, currentRevisionID: revisionIDs[4], archivedAt: nil, origin: nil))
        for index in 0..<5 {
            try store.insertRevision(RevisionDraft(
                id: revisionIDs[index], projectID: projectID, sequence: index + 1, recordedAt: date(Double(index) * 10 + 0.125),
                cause: causes[index], snapshot: snapshots[index]
            ))
        }
        try store.insert(ResourceReferenceRecord(
            id: r1, initialPath: "/dev/api", kind: .folder, bookmarkData: bookmarkR1, lastResolvedPath: "/dev/api-moved"
        ))
        try store.insert(ResourceReferenceRecord(id: r2, initialPath: "/dev/api-v2", kind: .folder, bookmarkData: bookmarkR2, lastResolvedPath: nil))
        try store.insert(CheckpointRecord(
            id: c1, revisionID: revisionIDs[1], title: "1차 완료", progressNote: "토큰 갱신까지 끝냄\n둘째 줄", nextSteps: "권한 화면 연결",
            createdAt: date(100.5), attachments: []
        ))
        try store.insert(CheckpointRecord(
            id: c2, revisionID: revisionIDs[3], title: "교체 후", progressNote: "", nextSteps: "", createdAt: date(200), attachments: []
        ))
    }
}

/// 저장소를 열기 전에 씨앗 데이터를 고치는 자리. 손상 레코드와 첨부를 여기서 만든다.
struct ExportSeedContext {
    let store: StoreAdapter
    let attachmentsDirectory: URL
    var context: ModelContext { store.context }

    func project(_ id: UUID = ExportSeed.projectID) throws -> SchemaV1.ProjectModel {
        try #require(try context.fetch(FetchDescriptor<SchemaV1.ProjectModel>(predicate: #Predicate { $0.id == id })).first)
    }

    func revision(_ sequence: Int) throws -> SchemaV1.RevisionModel {
        let id = ExportSeed.revisionIDs[sequence - 1]
        return try #require(try context.fetch(FetchDescriptor<SchemaV1.RevisionModel>(predicate: #Predicate { $0.id == id })).first)
    }

    func reference(_ id: UUID) throws -> SchemaV1.ResourceReferenceModel {
        try #require(try context.fetch(FetchDescriptor<SchemaV1.ResourceReferenceModel>(predicate: #Predicate { $0.id == id })).first)
    }

    func checkpoint(_ id: UUID) throws -> SchemaV1.CheckpointModel {
        try #require(try context.fetch(FetchDescriptor<SchemaV1.CheckpointModel>(predicate: #Predicate { $0.id == id })).first)
    }

    /// 체크포인트 끝에 첨부 레코드를 붙이고, bytes가 있으면 첨부 저장 폴더의 relativePath에 그 파일을 쓴다.
    @discardableResult
    func attach(
        _ id: UUID, to checkpointID: UUID, mediaType: String = "image/png", bytes: Data?, relativePath: String? = nil,
        byteCount: Int? = nil
    ) throws -> UUID {
        let path = relativePath ?? "\(id.uuidString).bin"
        let checkpoint = try checkpoint(checkpointID)
        checkpoint.attachments.append(SchemaV1.AttachmentModel(
            id: id, relativePath: path, mediaType: mediaType, byteCount: byteCount ?? bytes?.count ?? 0,
            order: checkpoint.attachments.count
        ))
        if let bytes, let file = AttachmentLocation.resolve(path, under: attachmentsDirectory) {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: file.path) { try bytes.write(to: file) }
        }
        return id
    }
}

/// 내보내기 서비스 테스트 묶음: 임시 디렉토리의 실제 저장소(씨앗 데이터 포함), 실패를 주입할 수 있는 파일 시스템과 읽기 단계, 고정 시각.
struct ExportHarness {
    static let exportedAt = Date(timeIntervalSinceReferenceDate: 820_000_000.25)

    let directory: URL
    let storeURL: URL
    let store: ProjectStore
    let files = FaultingExportFileSystem()
    let readFault = ExportReadFault()
    let attachmentsDirectory: URL
    /// 사용자가 고른 위치. 비어 있다.
    let destination: URL
    let service: BoardExportService

    init(directory: URL, prepare: (ExportSeedContext) throws -> Void = { _ in }) throws {
        self.directory = directory
        storeURL = directory.appending(path: "store/Fianchetto.store")
        attachmentsDirectory = StoreOpener.attachmentsDirectory(forStoreAt: storeURL)
        destination = directory.appending(path: "받는 곳", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let seedURL = directory.appending(path: "seed/Fianchetto.store")
        try FileManager.default.createDirectory(at: seedURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let attachments = attachmentsDirectory
        // 씨앗 연결은 복사가 끝날 때까지 열어 둔다. 닫히는 도중에 복사하면 보조 파일이 정리되는 중이라 행이 빠진 사본이 될 수 있다.
        let seedContainer = try StoreOpener.open(at: seedURL)
        let opened = storeURL
        try withExtendedLifetime(seedContainer) {
            let adapter = StoreAdapter(context: ModelContext(seedContainer))
            try ExportSeed.insert(into: adapter)
            try adapter.save()
            try prepare(ExportSeedContext(store: adapter, attachmentsDirectory: attachments))
            try adapter.context.save()
            try copyStoreFiles(from: seedURL, to: opened)
        }
        let readFault = self.readFault
        store = ProjectStore(container: try StoreOpener.open(at: storeURL), beforeExportRead: { try readFault.check($0) })
        let ids = TestIDs(startingAt: 50001)
        service = BoardExportService(
            store: store, files: files, attachmentsDirectory: attachmentsDirectory,
            now: { Self.exportedAt }, makeID: { ids.make() }
        )
    }

    var bundle: URL { destination.appending(path: "서비스 A 내보내기", directoryHint: .isDirectory) }

    func export(_ projectID: UUID = ExportSeed.projectID) async -> BoardExportOutcome {
        await service.export(projectID: projectID, to: destination)
    }

    func manifest(in bundle: URL) throws -> BoardExportManifest {
        try BoardExportManifest.decode(Data(contentsOf: bundle.appending(path: "manifest.json")))
    }

    func manifestObject(in bundle: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: bundle.appending(path: "manifest.json"))
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    /// 정렬한 이름 목록(숨김 항목 포함).
    func entries(_ url: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.path).sorted()
    }

    /// 저장소의 모든 행을 글자로 옮긴 것. 지금까지 저장된 파일을 복사해 새 연결로 읽는다.
    func storeRows() throws -> [String] {
        try allStoreRows(of: storeURL, copiedTo: directory.appending(path: "rows-\(copies.next())/Fianchetto.store"))
    }

    private let copies = Counter()
}

/// 저장소의 모든 행을 글자로 옮긴 것. 지금까지 저장된 파일을 copy로 복사해 새 연결로 읽는다.
func allStoreRows(of storeURL: URL, copiedTo copy: URL) throws -> [String] {
    try copyStoreFiles(from: storeURL, to: copy)
    return try withStore(at: copy) { adapter in
        let context = adapter.context
        var rows: [String] = []
        for model in try context.fetch(FetchDescriptor<SchemaV1.ProjectModel>()) {
            rows.append("P \(model.id) \(model.createdAt.timeIntervalSinceReferenceDate) \(model.currentRevisionID) "
                + "\(String(describing: model.archivedAt)) \(String(describing: model.originKind)) "
                + "\(String(describing: model.originProjectID)) \(String(describing: model.originRevisionID))")
        }
        for model in try context.fetch(FetchDescriptor<SchemaV1.RevisionModel>()) {
            rows.append("R \(model.id) \(model.projectID) \(model.sequence) \(model.recordedAt.timeIntervalSinceReferenceDate) \(model.cause) "
                + "\(String(describing: model.restoredFromRevisionID)) \(model.projectName) \(model.snapshotSchemaVersion) "
                + model.snapshotData.base64EncodedString())
        }
        for model in try context.fetch(FetchDescriptor<SchemaV1.ResourceReferenceModel>()) {
            rows.append("F \(model.id) \(model.kind) \(model.initialPath) \(model.bookmarkData.base64EncodedString()) "
                + String(describing: model.lastResolvedPath))
        }
        for model in try context.fetch(FetchDescriptor<SchemaV1.CheckpointModel>()) {
            rows.append("C \(model.id) \(model.revisionID) \(model.title) \(model.progressNote) \(model.nextSteps) "
                + "\(model.createdAt.timeIntervalSinceReferenceDate)")
            for attachment in model.attachments {
                rows.append("A \(attachment.id) \(model.id) \(attachment.relativePath) \(attachment.mediaType) "
                    + "\(attachment.byteCount) \(attachment.order)")
            }
        }
        return rows.sorted()
    }
}

extension BoardExportOutcome {
    var bundle: URL? {
        if case let .exported(bundle) = self { bundle } else { nil }
    }
}
