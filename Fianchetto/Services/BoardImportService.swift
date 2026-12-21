import Foundation
import OSLog

/// 가져오기 요청의 결과(W25 결정표 import_request_outcome). imported는 저장이 끝난 뒤에만 돌려준다.
enum BoardImportOutcome: Equatable, Sendable {
    case rejectedNotABundle
    case rejectedUnsupportedVersion
    case rejectedDamagedBundle
    case rejectedAttachmentUnavailable
    /// 묶음의 manifest나 첨부를 확인하거나 읽지 못했다.
    case failedRead
    /// 첨부를 복사하거나 저장소에 저장하지 못했다.
    case failedSave
    /// linkedItemCount는 새 Board의 현재 구성에서 다시 연결해야 하는 항목 수다.
    case imported(projectID: UUID, name: String, linkedItemCount: Int)

    /// 결정표의 결과 이름.
    var vocabulary: String {
        switch self {
        case .rejectedNotABundle: "rejected_not_a_bundle"
        case .rejectedUnsupportedVersion: "rejected_unsupported_version"
        case .rejectedDamagedBundle: "rejected_damaged_bundle"
        case .rejectedAttachmentUnavailable: "rejected_attachment_unavailable"
        case .failedRead: "failed_read"
        case .failedSave: "failed_save"
        case .imported: "imported"
        }
    }
}

/// 내보낸 묶음 폴더 하나를 새 Board로 만든다(0040).
/// manifest와 첨부를 모두 확인한 뒤에만 쓰기를 시작하고, 첨부를 복사한 다음 모든 레코드를 한 저장 단위로 커밋한다.
/// 연결 대상에 접근하지 않고 접근 정보를 만들거나 해석하지 않는다. 묶음 폴더에는 쓰지 않는다.
struct BoardImportService: Sendable {
    let store: ProjectStore
    let files: any ImportFileSystem
    /// 체크포인트 첨부 이미지를 두는 폴더.
    let attachmentsDirectory: URL
    let now: @Sendable () -> Date
    let makeID: @Sendable () -> UUID
    /// 확인을 마치고 쓰기 직전에 부른다. 테스트가 쓰기를 멈췄다 풀 때만 준다.
    var beforeWriting: (@Sendable () async -> Void)?

    private static let log = AppLog.logger(.services)

    func importBundle(at folder: URL) async -> BoardImportOutcome {
        let outcome = await run(folder)
        Self.log.notice("board import finished: \(outcome.vocabulary, privacy: .public)")
        return outcome
    }

    private struct Copy {
        var attachmentID: UUID
        var source: URL
        var fileName: String
        var byteCount: Int
    }

    private func run(_ folder: URL) async -> BoardImportOutcome {
        // manifest: 있는지와 종류를 먼저 본다. 확인하지 못했으면 없다고 단정하지 않는다(R1~R3).
        let manifestURL = folder.appending(path: BoardExportService.manifestFileName, directoryHint: .notDirectory)
        let data: Data
        do {
            guard case .regularFile = try files.itemKind(at: manifestURL) else { return .rejectedNotABundle }
            data = try files.readFile(at: manifestURL)
        } catch {
            return .failedRead
        }

        let plan: BoardImportPlan
        switch BoardImportPlanner.plan(manifest: data, importedAt: now(), makeID: makeID) {
        case .failure(.notABundle): return .rejectedNotABundle
        case .failure(.unsupportedVersion): return .rejectedUnsupportedVersion
        case .failure(.damagedBundle): return .rejectedDamagedBundle
        case let .success(ready): plan = ready
        }

        // 첨부: 모두 본 뒤에 정한다. 확인할 수 없는 것이 옮길 수 없는 것보다 먼저다(R7, R8).
        let attachments = plan.checkpoints.flatMap(\.attachments)
        let bundleAttachments = folder.appending(path: BoardExportPlanner.attachmentsFolderName, directoryHint: .isDirectory)
        var copies: [Copy] = []
        var unavailable = false, checkFailed = false
        if !attachments.isEmpty {
            do {
                // attachments가 묶음 밖을 가리키는 링크면 그 안의 파일도 묶음 밖이다.
                if try files.itemKind(at: bundleAttachments) != .directory { unavailable = true }
            } catch {
                checkFailed = true
            }
        }
        // attachments 폴더가 없거나 폴더가 아니면 그 안의 파일은 없는 것이다. 파일별 확인을 하지 않는다.
        for attachment in (unavailable || checkFailed ? [] : attachments) {
            guard let name = BoardImportPlanner.attachmentFileName(attachment.bundlePath),
                  let fileExtension = BoardImportPlanner.storedExtension(mediaType: attachment.mediaType, fileName: name)
            else {
                unavailable = true
                continue
            }
            let source = bundleAttachments.appending(path: name, directoryHint: .notDirectory)
            do {
                if try files.itemKind(at: source) != .regularFile(size: attachment.byteCount) { unavailable = true }
            } catch {
                checkFailed = true
            }
            copies.append(Copy(
                attachmentID: attachment.id, source: source, fileName: "\(attachment.id.uuidString).\(fileExtension)",
                byteCount: attachment.byteCount
            ))
        }
        if checkFailed { return .failedRead }
        if unavailable { return .rejectedAttachmentUnavailable }

        await beforeWriting?()

        // 쓰기: 첨부를 복사한 뒤 한 저장 단위로 커밋한다. 실패하면 이번에 쓴 파일만 지운다.
        var written: [URL] = []
        func cleanUp() {
            for file in written {
                try? files.removeItem(at: file)
            }
        }
        if !copies.isEmpty {
            do {
                try files.ensureDirectory(at: attachmentsDirectory)
            } catch {
                return .failedSave
            }
        }
        for copy in copies {
            let bytes: Data
            do {
                bytes = try files.readFile(at: copy.source)
            } catch {
                cleanUp()
                return .failedRead
            }
            // 확인한 뒤 바뀐 파일은 기록과 다른 첨부다.
            guard bytes.count == copy.byteCount else {
                cleanUp()
                return .rejectedAttachmentUnavailable
            }
            let destination = attachmentsDirectory.appending(path: copy.fileName, directoryHint: .notDirectory)
            do {
                // 이미 있는 파일은 덮어쓰지 않고, 이번에 만든 것이 아니므로 지우지도 않는다.
                guard try files.itemKind(at: destination) == .missing else {
                    cleanUp()
                    return .failedSave
                }
                written.append(destination)
                try files.writeFile(bytes, to: destination)
            } catch {
                cleanUp()
                return .failedSave
            }
        }
        do {
            try await store.importProject(
                plan, attachmentFileNames: Dictionary(uniqueKeysWithValues: copies.map { ($0.attachmentID, $0.fileName) })
            )
        } catch {
            cleanUp()
            return .failedSave
        }
        return .imported(projectID: plan.project.id, name: plan.boardName, linkedItemCount: plan.currentLinkedItemCount)
    }
}
