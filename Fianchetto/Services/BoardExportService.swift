import Foundation
import OSLog

/// 내보내기 요청의 결과(W24 결정표 export_request_outcome). exported는 묶음이 최종 이름으로 놓인 뒤에만 돌려준다.
enum BoardExportOutcome: Equatable, Sendable {
    case exported(bundle: URL)
    case rejectedProjectNotFound
    /// 저장소나 첨부 원본을 읽지 못했다.
    case failedRead
    case rejectedUnreadableRecord
    case rejectedAttachmentUnavailable
    case failedWrite
}

/// Board 하나를 사용자가 고른 위치의 새 폴더 묶음으로 쓴다(0039).
/// 읽기와 확인을 모두 마친 뒤에만 고른 위치에 쓰고, 임시 폴더에 다 쓴 다음 최종 이름으로 한 번에 옮긴다.
/// 내보내기는 조회다: revision을 만들지 않고 저장소·접근 정보·연결 대상을 건드리지 않는다.
struct BoardExportService: Sendable {
    let store: ProjectStore
    let files: any ExportFileSystem
    /// 체크포인트 첨부 이미지를 두는 폴더.
    let attachmentsDirectory: URL
    let now: @Sendable () -> Date
    let makeID: @Sendable () -> UUID
    /// 확인을 마치고 쓰기 직전에 부른다. 테스트가 쓰기를 멈췄다 풀 때만 준다.
    var beforeWriting: (@Sendable () async -> Void)?

    static let manifestFileName = "manifest.json"
    static let stagingPrefix = ".fianchetto-export-"
    private static let log = AppLog.logger(.services)

    func export(projectID: UUID, to destination: URL) async -> BoardExportOutcome {
        let outcome = await run(projectID: projectID, destination: destination)
        Self.log.notice("board export finished: \(Self.label(outcome), privacy: .public)")
        return outcome
    }

    private func run(projectID: UUID, destination: URL) async -> BoardExportOutcome {
        let read: BoardExportRead
        do {
            read = try await store.exportSource(projectID: projectID)
        } catch {
            return .failedRead
        }
        let source: BoardExportSource
        switch read {
        case .projectNotFound: return .rejectedProjectNotFound
        case .projectDamaged, .recordsUnreadable: return .rejectedUnreadableRecord
        case let .found(found): source = found
        }

        let planned = BoardExportPlanner.plan(source, exportedAt: now())
        if planned == .unreadableRecord { return .rejectedUnreadableRecord }

        // 첨부 원본이 기록대로 있는지 확인한다. 확인할 수 없는 것(읽기 실패)이 옮길 수 없는 것보다 먼저다(결정표 R6, R7).
        var unavailable = false
        for attachment in source.checkpoints.flatMap(\.attachments) {
            guard let file = AttachmentLocation.resolve(attachment.relativePath, under: attachmentsDirectory) else {
                unavailable = true
                continue
            }
            do {
                if try files.fileSize(at: file) != attachment.byteCount { unavailable = true }
            } catch {
                return .failedRead
            }
        }
        guard !unavailable, case let .ready(plan) = planned else { return .rejectedAttachmentUnavailable }
        let copies = plan.attachments.compactMap { attachment in
            AttachmentLocation.resolve(attachment.storedRelativePath, under: attachmentsDirectory).map {
                (source: $0, fileName: attachment.bundleFileName)
            }
        }

        let manifest: Data
        do {
            manifest = try plan.manifest.encoded()
        } catch {
            return .rejectedUnreadableRecord
        }
        Self.log.info(
            "board export writing: \(source.revisions.count) revisions, \(source.checkpoints.count) checkpoints, \(copies.count) attachments"
        )

        await beforeWriting?()
        return write(manifest: manifest, copies: copies, boardName: plan.boardName, destination: destination)
    }

    private enum WriteFailure: Error {
        case attachmentRead
    }

    private func write(
        manifest: Data, copies: [(source: URL, fileName: String)], boardName: String, destination: URL
    ) -> BoardExportOutcome {
        let staging = destination.appending(path: Self.stagingPrefix + makeID().uuidString, directoryHint: .isDirectory)
        do {
            try files.createDirectory(at: staging)
            let attachments = staging.appending(path: BoardExportPlanner.attachmentsFolderName, directoryHint: .isDirectory)
            try files.createDirectory(at: attachments)
            for copy in copies {
                let data: Data
                do {
                    data = try files.readFile(at: copy.source)
                } catch {
                    throw WriteFailure.attachmentRead
                }
                try files.writeFile(data, to: attachments.appending(path: copy.fileName))
            }
            try files.writeFile(manifest, to: staging.appending(path: Self.manifestFileName))
            // 다 쓴 뒤에 이름을 고른다. 이미 있는 항목은 덮어쓰지 않는다.
            var index = 1
            var bundle = destination.appending(path: ExportFolderName.name(forBoardNamed: boardName, index: index), directoryHint: .isDirectory)
            while files.itemExists(at: bundle) {
                index += 1
                bundle = destination.appending(path: ExportFolderName.name(forBoardNamed: boardName, index: index), directoryHint: .isDirectory)
            }
            try files.moveItem(at: staging, to: bundle)
            return .exported(bundle: bundle)
        } catch {
            do {
                try files.removeItem(at: staging)
            } catch {
                Self.log.error("board export could not remove its staging folder: \(staging.path, privacy: .private)")
            }
            if case WriteFailure.attachmentRead = error { return .failedRead }
            return .failedWrite
        }
    }

    private static func label(_ outcome: BoardExportOutcome) -> String {
        switch outcome {
        case .exported: "exported"
        case .rejectedProjectNotFound: "rejected_project_not_found"
        case .failedRead: "failed_read"
        case .rejectedUnreadableRecord: "rejected_unreadable_record"
        case .rejectedAttachmentUnavailable: "rejected_attachment_unavailable"
        case .failedWrite: "failed_write"
        }
    }
}
