import Foundation
import SwiftData
import Testing
@testable import Fianchetto

extension BoardExportOutcome {
    /// 연관 값 없는 비교용 종류. 이름은 결정표의 outcome이다.
    enum Kind: String, Sendable {
        case exported, rejected_project_not_found, failed_read, rejected_unreadable_record, rejected_attachment_unavailable, failed_write
    }

    var kind: Kind {
        switch self {
        case .exported: .exported
        case .rejectedProjectNotFound: .rejected_project_not_found
        case .failedRead: .failed_read
        case .rejectedUnreadableRecord: .rejected_unreadable_record
        case .rejectedAttachmentUnavailable: .rejected_attachment_unavailable
        case .failedWrite: .failed_write
        }
    }
}

/// 내보내기 판정(W24): 결정표 export_request_outcome 216칸과 거부·실패 시나리오.
/// 칸마다 실제 저장소를 여러 번 열기 때문에 차례로 돌린다(한꺼번에 돌리면 열린 파일 한도를 넘어 다른 묶음까지 실패한다).
@Suite("Board 내보내기 판정 (W24)", .serialized)
struct BoardExportOutcomeTests {
    static let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x09])
    static let x1 = fixedID(871)

    // MARK: 결정표 (spec-brief export_request_outcome, FIRST)

    enum Project: String, CaseIterable, Sendable { case found, damaged, not_found, read_failed }
    enum BoardState: String, CaseIterable, Sendable { case active, archived }
    enum Records: String, CaseIterable, Sendable { case readable, unreadable, read_failed }
    enum Attachments: String, CaseIterable, Sendable { case available, unavailable, check_failed }
    enum Write: String, CaseIterable, Sendable { case written, attachment_read_failed, write_failed }

    struct Cell: Sendable, CustomTestStringConvertible {
        var project: Project
        var boardState: BoardState
        var records: Records
        var attachments: Attachments
        var write: Write

        /// 결정표의 규칙을 위에서부터 그대로 옮긴 것.
        var rule: String {
            if project == .not_found { return "R1" }
            if project == .read_failed { return "R2" }
            if project == .damaged { return "R3" }
            if records == .read_failed { return "R4" }
            if records == .unreadable { return "R5" }
            if attachments == .check_failed { return "R6" }
            if attachments == .unavailable { return "R7" }
            if write == .attachment_read_failed { return "R8" }
            if write == .write_failed { return "R9" }
            return "R10"
        }

        var expected: BoardExportOutcome.Kind {
            switch rule {
            case "R1": .rejected_project_not_found
            case "R2", "R4", "R6", "R8": .failed_read
            case "R3", "R5": .rejected_unreadable_record
            case "R7": .rejected_attachment_unavailable
            case "R9": .failed_write
            default: .exported
            }
        }

        var testDescription: String {
            "\(rule) project=\(project.rawValue) board_state=\(boardState.rawValue) records=\(records.rawValue) "
                + "attachments=\(attachments.rawValue) destination_write=\(write.rawValue) -> \(expected.rawValue)"
        }
    }

    static let cells: [Cell] = Project.allCases.flatMap { project in
        BoardState.allCases.flatMap { boardState in
            Records.allCases.flatMap { records in
                Attachments.allCases.flatMap { attachments in
                    Write.allCases.map { Cell(project: project, boardState: boardState, records: records, attachments: attachments, write: $0) }
                }
            }
        }
    }

    static func cells(_ rule: String) -> [Cell] { cells.filter { $0.rule == rule } }

    /// 칸의 입력을 실제 저장소·파일·실패 지점으로 만들고 내보낸 뒤, 결과와 고른 위치·저장소 상태를 확인한다.
    static func run(_ cell: Cell) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory) { seed in
                if cell.project == .damaged { try seed.project().originKind = "duplicate" }
                if cell.boardState == .archived { try seed.project().archivedAt = date(500) }
                if cell.records == .unreadable { try seed.revision(3).snapshotData = Data("x".utf8) }
                try seed.attach(x1, to: ExportSeed.c1, bytes: cell.attachments == .unavailable ? nil : png)
            }
            if cell.project == .read_failed { harness.readFault.fail(.project) }
            if cell.records == .read_failed { harness.readFault.fail(.records) }
            if cell.attachments == .check_failed { harness.files.fail(.attachmentStatus) }
            if cell.write == .attachment_read_failed { harness.files.fail(.readAttachment) }
            if cell.write == .write_failed { harness.files.fail(.writeManifest) }
            let rows = try harness.storeRows()

            let outcome = await harness.export(cell.project == .not_found ? fixedID(999) : ExportSeed.projectID)

            #expect(outcome.kind == cell.expected)
            #expect(try harness.entries(harness.destination) == (cell.expected == .exported ? ["서비스 A 내보내기"] : []))
            #expect(try harness.storeRows() == rows)
        }
    }

    @Test("결정표 칸 수는 벡터와 같다")
    func cellCounts() {
        #expect(Self.cells.count == 216)
        let counts = Dictionary(grouping: Self.cells, by: \.rule).mapValues(\.count)
        #expect(counts == ["R1": 54, "R2": 54, "R3": 54, "R4": 18, "R5": 18, "R6": 6, "R7": 6, "R8": 2, "R9": 2, "R10": 2])
    }

    @Test("[W24-export_request_outcome-R1] Board가 저장소에 없으면 rejected_project_not_found", arguments: cells("R1"))
    func ruleR1(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R2] Board를 읽지 못하면 failed_read", arguments: cells("R2"))
    func ruleR2(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R3] Board 레코드가 손상됐으면 rejected_unreadable_record", arguments: cells("R3"))
    func ruleR3(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R4] 기록을 읽지 못하면 failed_read", arguments: cells("R4"))
    func ruleR4(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R5] 읽을 수 없는 기록이 있으면 rejected_unreadable_record", arguments: cells("R5"))
    func ruleR5(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R6] 첨부 상태를 확인하지 못하면 failed_read", arguments: cells("R6"))
    func ruleR6(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R7] 옮길 수 없는 첨부가 있으면 rejected_attachment_unavailable", arguments: cells("R7"))
    func ruleR7(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R8] 복사 중 첨부 원본을 읽지 못하면 failed_read", arguments: cells("R8"))
    func ruleR8(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R9] 고른 위치에 쓰지 못하면 failed_write", arguments: cells("R9"))
    func ruleR9(_ cell: Cell) async throws { try await Self.run(cell) }

    @Test("[W24-export_request_outcome-R10] 읽기·확인·쓰기가 모두 되면 exported", arguments: cells("R10"))
    func ruleR10(_ cell: Cell) async throws { try await Self.run(cell) }

    /// feature '서비스 경계' Examples 11행.
    static let boundaryExamples: [(Cell, BoardExportOutcome.Kind)] = [
        (Cell(project: .not_found, boardState: .active, records: .readable, attachments: .available, write: .written), .rejected_project_not_found),
        (Cell(project: .read_failed, boardState: .archived, records: .unreadable, attachments: .unavailable, write: .write_failed), .failed_read),
        (Cell(project: .damaged, boardState: .active, records: .readable, attachments: .available, write: .written), .rejected_unreadable_record),
        (Cell(project: .found, boardState: .active, records: .read_failed, attachments: .unavailable, write: .written), .failed_read),
        (Cell(project: .found, boardState: .active, records: .unreadable, attachments: .unavailable, write: .written), .rejected_unreadable_record),
        (Cell(project: .found, boardState: .active, records: .readable, attachments: .check_failed, write: .written), .failed_read),
        (Cell(project: .found, boardState: .archived, records: .readable, attachments: .unavailable, write: .written), .rejected_attachment_unavailable),
        (Cell(project: .found, boardState: .active, records: .readable, attachments: .available, write: .attachment_read_failed), .failed_read),
        (Cell(project: .found, boardState: .active, records: .readable, attachments: .available, write: .write_failed), .failed_write),
        (Cell(project: .found, boardState: .active, records: .readable, attachments: .available, write: .written), .exported),
        (Cell(project: .found, boardState: .archived, records: .readable, attachments: .available, write: .written), .exported),
    ]

    @Test("[W24-service-outcome-follows-table] 서비스 경계 예시 11행", arguments: boundaryExamples)
    func boundary(_ cell: Cell, _ outcome: BoardExportOutcome.Kind) async throws {
        #expect(cell.expected == outcome)
        try await Self.run(cell)
    }

    // MARK: 거부

    enum UnreadableCase: String, CaseIterable, Sendable {
        case damagedSnapshot, unsupportedSnapshotVersion, missingReferenceRecord, unknownCause, unknownReferenceKind
        case partialOrigin, currentPointerOutsideBoard, restoreSourceOutsideBoard, nameColumnMismatch, versionColumnMismatch

        func apply(_ seed: ExportSeedContext) throws {
            switch self {
            case .damagedSnapshot:
                try seed.revision(3).snapshotData = Data("x".utf8)
            case .unsupportedSnapshotVersion:
                let revision = try seed.revision(3)
                revision.snapshotData = Data(#"{"schemaVersion":3,"projectName":"서비스 A","nodes":[]}"#.utf8)
                revision.snapshotSchemaVersion = 3
            case .missingReferenceRecord:
                seed.context.delete(try seed.reference(ExportSeed.r2))
            case .unknownCause:
                try seed.revision(4).cause = "알 수 없음"
            case .unknownReferenceKind:
                try seed.reference(ExportSeed.r2).kind = "volume"
            case .partialOrigin:
                try seed.project().originProjectID = fixedID(998)
            case .currentPointerOutsideBoard:
                try seed.project().currentRevisionID = fixedID(999)
            case .restoreSourceOutsideBoard:
                try seed.revision(5).restoredFromRevisionID = fixedID(999)
            case .nameColumnMismatch:
                try seed.revision(3).projectName = "다른 이름"
            case .versionColumnMismatch:
                try seed.revision(3).snapshotSchemaVersion = 1
            }
        }
    }

    @Test("[W24-unreadable-record-rejects] 읽을 수 없는 기록이 하나라도 있으면 묶음을 만들지 않는다", arguments: UnreadableCase.allCases)
    func unreadableRecord(_ item: UnreadableCase) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ExportHarness(directory: directory) { try item.apply($0) }
            let rows = try harness.storeRows()
            #expect(await harness.export() == .rejectedUnreadableRecord)
            #expect(try harness.entries(harness.destination).isEmpty)
            #expect(harness.files.writes.isEmpty)
            #expect(try harness.storeRows() == rows)
        }
    }

    enum AttachmentCase: String, CaseIterable, Sendable { case missingFile, sizeMismatch, outsideStorageFolder, notPNGOrJPEG }

    @Test("[W24-attachment-unavailable-rejects] 첨부를 그대로 옮길 수 없으면 묶음을 만들지 않는다", arguments: AttachmentCase.allCases)
    func attachmentUnavailable(_ item: AttachmentCase) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let outside = directory.appending(path: "store/밖.png")
            let harness = try ExportHarness(directory: directory) { seed in
                switch item {
                case .missingFile:
                    try seed.attach(Self.x1, to: ExportSeed.c1, bytes: nil, byteCount: Self.png.count)
                case .sizeMismatch:
                    try seed.attach(Self.x1, to: ExportSeed.c1, bytes: Self.png + Data([0x00]), byteCount: Self.png.count)
                case .outsideStorageFolder:
                    try seed.attach(Self.x1, to: ExportSeed.c1, bytes: nil, relativePath: "../밖.png", byteCount: Self.png.count)
                case .notPNGOrJPEG:
                    try seed.attach(Self.x1, to: ExportSeed.c1, mediaType: "image/gif", bytes: Self.png)
                }
            }
            try Self.png.write(to: outside)
            #expect(await harness.export() == .rejectedAttachmentUnavailable)
            #expect(try harness.entries(harness.destination).isEmpty)
            #expect(harness.files.writes.isEmpty)
            #expect(harness.files.reads.isEmpty)
            #expect(try Data(contentsOf: outside) == Self.png)
        }
    }

    // MARK: 실패

    static func harnessWithAttachment(_ directory: URL) throws -> ExportHarness {
        let harness = try ExportHarness(directory: directory) { seed in
            try seed.attach(x1, to: ExportSeed.c1, bytes: png)
        }
        try Data("원래 있던 것".utf8).write(to: harness.destination.appending(path: "메모.txt"))
        return harness
    }

    static func expectOnlyMemo(_ harness: ExportHarness) throws {
        #expect(try harness.entries(harness.destination) == ["메모.txt"])
        #expect(try Data(contentsOf: harness.destination.appending(path: "메모.txt")) == Data("원래 있던 것".utf8))
    }

    @Test("[W24-attachment-check-failure] 첨부 상태를 확인할 수 없으면 failed_read이고 아무것도 쓰지 않는다")
    func attachmentCheckFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            harness.files.fail(.attachmentStatus)
            #expect(await harness.export() == .failedRead)
            try Self.expectOnlyMemo(harness)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W24-attachment-source-read-failure] 복사 중 첨부 원본을 읽지 못하면 failed_read이고 아무것도 남지 않는다")
    func attachmentSourceReadFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            harness.files.fail(.readAttachment)
            #expect(await harness.export() == .failedRead)
            try Self.expectOnlyMemo(harness)
        }
    }

    @Test("[W24-write-failure-leaves-nothing] 쓰는 중에 실패하면 고른 위치에 아무것도 남기지 않는다",
          arguments: [ExportFileStep.createStaging, .writeAttachment, .writeManifest, .moveToFinal])
    func writeFailure(_ step: ExportFileStep) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            let rows = try harness.storeRows()
            harness.files.fail(step)
            #expect(await harness.export() == .failedWrite)
            try Self.expectOnlyMemo(harness)
            #expect(try harness.storeRows() == rows)
        }
    }

    @Test("[W24-write-failure-leaves-nothing] 쓸 수 없는 폴더를 고르면 failed_write이고 아무것도 남지 않는다")
    func readOnlyDestination() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: harness.destination.path)
            #expect(await harness.export() == .failedWrite)
            try Self.expectOnlyMemo(harness)
        }
    }

    @Test("[W24-cleanup-failure-no-final-bundle] 임시 폴더 정리까지 실패해도 최종 이름의 묶음은 생기지 않는다")
    func cleanupFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            harness.files.fail(.writeManifest)
            harness.files.fail(.removeStaging)
            #expect(await harness.export() == .failedWrite)
            let entries = try harness.entries(harness.destination)
            #expect(!entries.contains("서비스 A 내보내기"))
            #expect(entries.contains("메모.txt"))
            let leftovers = entries.filter { $0 != "메모.txt" }
            #expect(leftovers.count == 1)
            #expect(leftovers.allSatisfy { $0.hasPrefix(".") })
            #expect(try Data(contentsOf: harness.destination.appending(path: "메모.txt")) == Data("원래 있던 것".utf8))
        }
    }

    @Test("[W24-read-failure] 저장소를 읽지 못하면 failed_read이고 아무것도 쓰지 않는다", arguments: [ExportReadStage.project, .records])
    func readFailure(_ stage: ExportReadStage) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            harness.readFault.fail(stage)
            #expect(await harness.export() == .failedRead)
            try Self.expectOnlyMemo(harness)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W24-project-missing] Board가 저장소에 없으면 rejected_project_not_found이고 아무것도 쓰지 않는다")
    func projectMissing() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try Self.harnessWithAttachment(directory)
            #expect(await harness.export(fixedID(999)) == .rejectedProjectNotFound)
            try Self.expectOnlyMemo(harness)
            #expect(harness.files.writes.isEmpty)
        }
    }
}
