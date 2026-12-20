import Foundation
import SwiftData
import Testing
@testable import Fianchetto

/// Board 내보내기 화면 흐름(W24): 시트 단계, 켜짐 값, 위치 선택 창과의 오감, 진행 구간의 명령 차단, 실패 뒤 다시 시도.
@MainActor
@Suite("Board 내보내기 화면 모델 (W24)")
struct ExportModelTests {
    @MainActor
    struct Opened {
        let harness: BrowserHarness
        let project: UUID
        let other: UUID
        var model: BoardBrowserModel { harness.model }
        var store: ProjectStore { model.openedStore!.store }
        var picker: ExportPickerScript { harness.exportPicker }
        var destination: URL { harness.exportDestination }
        var bundle: URL { destination.appending(path: "서비스 A 내보내기", directoryHint: .isDirectory) }

        func revisionID(_ sequence: Int) async throws -> UUID {
            try #require(try await store.revisionSummaries(projectID: project).first { $0.sequence == sequence }).id
        }

        func revisionCount() async throws -> Int { try await store.revisionSummaries(projectID: project).count }

        /// 순번 3(과거 구성)을 고른다.
        func viewPast() async throws {
            await model.selectInspectorTab(.history)
            await model.history.select(.revision(try await revisionID(3)))
        }

        func selectNode(named name: String) async throws {
            await model.selectNode(try #require(model.loadedSnapshot?.node(named: name)).id)
        }

        /// 시트를 열고 위치를 골라 내보낸다.
        func export() async {
            picker.results.append(destination)
            model.beginExport()
            await model.chooseExportLocation()
        }

        func manifest() throws -> BoardExportManifest {
            try BoardExportManifest.decode(Data(contentsOf: bundle.appending(path: "manifest.json")))
        }
    }

    /// 1 Board "서비스 A", 2 Bishop 폴더 backend, 3 Wing 개발, 4 웹 링크 명세, 5 Wing 문서. 현재 순번 5. 다른 Board "서비스 Z".
    private func opened(_ directory: URL, archived: Bool = false, unreadableCurrent: Bool = false) async throws -> Opened {
        let harness = BrowserHarness(directory: directory.appending(path: "browser"), serviceClock: TestClock(startingAt: date(1000)))
        try FileManager.default.createDirectory(at: harness.exportDestination, withIntermediateDirectories: true)
        let backend = try TargetFiles.folder(directory, "targets/backend")
        var ids = (fixedID(1), fixedID(2))
        try await seedStore(in: directory, at: harness.url) { seed in
            let board = try await makeBoard(seed, "서비스 A")
            _ = try await seed.linking.link(LinkRequest(projectID: board, parentID: nil, position: nil, urls: [backend]))
            let development = try #require(try await seed.service.apply(.addGroup(name: "개발", parentID: nil, position: nil), to: board).committed)
                .snapshot.node(named: "개발")!.id
            _ = try await seed.service.apply(
                .addWebLink(name: "명세", url: "https://example.com/spec", parentID: development, position: nil), to: board
            )
            _ = try await seed.service.apply(.addGroup(name: "문서", parentID: nil, position: nil), to: board)
            if archived { try await seed.store.setArchived(board, at: date(100)) }
            let other = try await makeBoard(seed, "서비스 Z")
            ids = (board, other)
        }
        if unreadableCurrent {
            try withStore(at: harness.url) { adapter throws in
                let models = try adapter.context.fetch(FetchDescriptor<SchemaV1.RevisionModel>())
                try #require(models.first { $0.sequence == 5 && $0.projectID == ids.0 }).snapshotData = Data("{".utf8)
                try adapter.save()
            }
        }
        await harness.model.start()
        await harness.model.select(ids.0)
        return Opened(harness: harness, project: ids.0, other: ids.1)
    }

    // MARK: 진입

    @Test("[W24-file-menu-opens-sheet] 시작하면 Board 이름을 부제로 한 확인 단계의 시트가 열리고 아무것도 쓰지 않는다")
    func beginOpensSheet() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            #expect(o.model.canExportBoard)
            o.model.beginExport()
            let draft = try #require(o.model.exportDraft)
            #expect(draft.boardID == o.project)
            #expect(draft.boardName == "서비스 A")
            #expect(draft.phase == .confirming)
            #expect(draft.message == nil)
            #expect(o.model.isExportSheetPresented)
            #expect(o.model.canChooseExportLocation && o.model.canCancelExport)
            #expect(o.picker.calls == 0)
            #expect(try o.harness.exportEntries().isEmpty)
            #expect(try await o.revisionCount() == 5)
        }
    }

    enum Situation: String, CaseIterable, Sendable {
        case current, past, comparing, archived, currentUnreadable
        case noBoard, createSheetOpen, checkpointSheetOpen, exportSheetOpen, choosingLocation

        var enabled: Bool {
            switch self {
            case .current, .past, .comparing, .archived, .currentUnreadable: true
            case .noBoard, .createSheetOpen, .checkpointSheetOpen, .exportSheetOpen, .choosingLocation: false
            }
        }
    }

    @Test("[W24-entry-enablement] 'Board 내보내기…'는 Board를 골랐고 다른 시트·선택 창이 없을 때 켜진다", arguments: Situation.allCases)
    func entryEnablement(_ situation: Situation) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            if situation == .noBoard {
                let harness = BrowserHarness(directory: directory.appending(path: "browser"))
                await harness.model.start()
                #expect(harness.model.selectedBoardID == nil)
                #expect(!harness.model.canExportBoard)
                harness.model.beginExport()
                #expect(harness.model.exportDraft == nil)
                return
            }
            let o = try await opened(directory, archived: situation == .archived, unreadableCurrent: situation == .currentUnreadable)
            var enabled = o.model.canExportBoard
            switch situation {
            case .past:
                try await o.viewPast()
                #expect(o.model.isViewingPast)
                enabled = o.model.canExportBoard
            case .comparing:
                try await o.viewPast()
                await o.model.compareWithCurrent()
                #expect(o.model.isComparing)
                enabled = o.model.canExportBoard
            case .createSheetOpen:
                o.model.beginCreate()
                #expect(o.model.creation != nil)
                enabled = o.model.canExportBoard
            case .checkpointSheetOpen:
                await o.model.beginCheckpoint()
                #expect(o.model.checkpointDraft != nil)
                enabled = o.model.canExportBoard
            case .exportSheetOpen:
                o.model.beginExport()
                enabled = o.model.canExportBoard
            case .choosingLocation:
                o.model.beginExport()
                o.picker.onPick = { enabled = o.model.canExportBoard }
                await o.model.chooseExportLocation()
                #expect(o.picker.calls == 1)
            case .current, .archived, .currentUnreadable, .noBoard:
                break
            }
            #expect(enabled == situation.enabled)
        }
    }

    // MARK: 취소

    @Test("[W24-sheet-cancel-writes-nothing] 취소하면 선택 창을 열지 않고 닫는다")
    func cancelSheet() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.model.beginExport()
            o.model.cancelExport()
            #expect(o.model.exportDraft == nil)
            #expect(!o.model.isExportSheetPresented)
            #expect(o.picker.calls == 0)
            #expect(try o.harness.exportEntries().isEmpty)
            #expect(try await o.revisionCount() == 5)
            #expect(o.model.canExportBoard)
        }
    }

    @Test("[W24-chooser-cancel-returns-to-sheet] 선택 창이 떠 있는 동안 시트는 내려가 있고 취소하면 같은 내용으로 돌아온다")
    func chooserCancel() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.model.beginExport()
            var during: (presented: Bool, phase: BoardBrowserModel.ExportDraft.Phase?) = (true, nil)
            o.picker.results = [nil]
            o.picker.onPick = { during = (o.model.isExportSheetPresented, o.model.exportDraft?.phase) }
            await o.model.chooseExportLocation()
            #expect(during.presented == false)
            #expect(during.phase == .choosingLocation)
            let draft = try #require(o.model.exportDraft)
            #expect(draft.phase == .confirming)
            #expect(draft.boardName == "서비스 A")
            #expect(draft.message == nil)
            #expect(o.model.isExportSheetPresented)
            #expect(o.model.canChooseExportLocation && o.model.canCancelExport)
            #expect(try o.harness.exportEntries().isEmpty)
            #expect(try await o.revisionCount() == 5)
        }
    }

    @Test("선택 창이 떠 있는 동안 다른 Board를 고르면 돌아와서 쓰지 않고 닫는다")
    func boardChangedWhileChoosing() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.model.beginExport()
            o.picker.results = [o.destination]
            o.picker.onPick = { await o.model.select(o.other) }
            await o.model.chooseExportLocation()
            #expect(o.model.exportDraft == nil)
            #expect(o.model.selectedBoardID == o.other)
            #expect(try o.harness.exportEntries().isEmpty)
        }
    }

    // MARK: 진행 구간의 명령 차단

    enum Start: String, CaseIterable, Sendable { case current, past, archived }

    struct Commands: Equatable {
        var addToBoard, renameNode, moveSelected, removeSelected, setPurpose, replaceTarget, reselect: Bool
        var saveCheckpoint, restoreShown, duplicateShown, renameBoard, archive, unarchive, createBoard, exportBoard: Bool

        static let allOff = Commands(
            addToBoard: false, renameNode: false, moveSelected: false, removeSelected: false, setPurpose: false, replaceTarget: false,
            reselect: false, saveCheckpoint: false, restoreShown: false, duplicateShown: false, renameBoard: false, archive: false,
            unarchive: false, createBoard: false, exportBoard: false
        )
    }

    struct Kept: Equatable {
        var open, reveal, refresh, history, viewMode: Bool
    }

    private func commands(_ model: BoardBrowserModel) -> Commands {
        Commands(
            addToBoard: model.canAddToBoard, renameNode: model.canRenameSelectedNode, moveSelected: model.canMoveSelected,
            removeSelected: model.canRemoveSelected, setPurpose: model.canSetPurposeOfSelected,
            replaceTarget: model.canReplaceSelectedTarget, reselect: model.canReselectSelected,
            saveCheckpoint: model.canSaveCheckpoint, restoreShown: model.canRestoreShown, duplicateShown: model.canDuplicateShown,
            renameBoard: model.canRenameSelectedBoard, archive: model.canArchiveSelected, unarchive: model.canUnarchiveSelected,
            createBoard: model.canCreateBoard, exportBoard: model.canExportBoard
        )
    }

    private func kept(_ model: BoardBrowserModel) -> Kept {
        Kept(
            open: model.canOpenSelected, reveal: model.canRevealSelected, refresh: model.canRefreshStatuses,
            history: model.canShowHistory, viewMode: model.canChangeViewMode
        )
    }

    @Test("[W24-export-phase-blocks-commands] 시트가 열려 있거나 선택 창이 떠 있는 동안 편집과 다른 시트 명령은 꺼진다", arguments: Start.allCases)
    func blocksCommands(_ start: Start) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory, archived: start == .archived)
            switch start {
            case .current:
                try await o.selectNode(named: "backend")
                let before = commands(o.model)
                #expect(before.addToBoard && before.renameNode && before.moveSelected && before.removeSelected && before.setPurpose)
                #expect(before.replaceTarget && before.reselect && before.saveCheckpoint && before.renameBoard && before.archive)
            case .past:
                try await o.viewPast()
                let before = commands(o.model)
                #expect(before.restoreShown && before.duplicateShown)
            case .archived:
                #expect(commands(o.model).unarchive)
            }
            #expect(o.model.canCreateBoard && o.model.canExportBoard)
            let keptBefore = kept(o.model)

            o.model.beginExport()
            #expect(commands(o.model) == .allOff)
            #expect(kept(o.model) == keptBefore)
            o.model.beginCreate()
            #expect(o.model.creation == nil)
            await o.model.beginCheckpoint()
            #expect(o.model.checkpointDraft == nil)
            o.model.beginRestore()
            #expect(o.model.restorePreview == nil)
            o.model.beginDuplicate()
            #expect(o.model.duplication == nil)
            o.model.beginAddGroup()
            o.model.beginRename()
            #expect(o.model.nodeForm == nil && o.model.rename == nil)
            await o.model.archiveSelected()
            await o.model.unarchiveSelected()
            // 메뉴가 꺼져 있어도 동작 자체가 선택 창을 띄우거나 기록하지 않는다.
            o.harness.picker.results = [[directory.appending(path: "targets/backend")]]
            await o.model.addBishops()
            #expect(o.harness.picker.calls == 0)

            var during: (Commands, Kept)?
            o.picker.results = [nil]
            o.picker.onPick = { during = (commands(o.model), kept(o.model)) }
            await o.model.chooseExportLocation()
            #expect(during?.0 == .allOff)
            #expect(during?.1 == keptBefore)

            #expect(try await o.revisionCount() == 5)
            #expect((try await o.store.project(o.project)?.archivedAt != nil) == (start == .archived))

            o.model.cancelExport()
            #expect(o.model.canExportBoard)
            #expect(o.model.canCreateBoard)
        }
    }

    @Test("[W24-sheet-keyboard-accessibility] 열린 동안 다시 시작해도 시트는 하나이고 단계가 바뀌지 않는다")
    func singleSheet() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.exportFiles.fail(.writeManifest)
            await o.export()
            let failed = try #require(o.model.exportDraft)
            #expect(failed.message == .writeFailed)
            o.model.beginExport()
            #expect(o.model.exportDraft == failed)
            // 완료 단계가 아니면 '완료'는 아무것도 하지 않는다.
            o.model.finishExport()
            o.model.revealExportedBundle()
            #expect(o.model.exportDraft == failed)
            #expect(o.harness.actions.revealed.isEmpty)
        }
    }

    // MARK: 내보내기

    @Test("[W24-past-mode-exports-whole-board] 과거 구성을 보는 중에도 Board 전체를 내보내고 보던 화면은 그대로다")
    func pastMode() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try await o.viewPast()
            let selection = o.model.history.selection
            await o.export()
            #expect(o.model.exportDraft?.phase == .done(folderName: "서비스 A 내보내기", bundle: o.bundle))
            let manifest = try o.manifest()
            #expect(manifest.revisions.map(\.sequence) == [1, 2, 3, 4, 5])
            #expect(manifest.project.currentRevisionID == (try await o.revisionID(5)))
            #expect(manifest.exportedAt == BrowserHarness.exportedAt)
            #expect(o.model.isViewingPast)
            #expect(o.model.history.selection == selection)
            #expect(try await o.revisionCount() == 5)
        }
    }

    @Test("보관된 Board와 현재 구성을 읽지 못한 Board의 결과", arguments: [(true, false), (false, true)])
    func archivedAndUnreadable(_ archived: Bool, _ unreadable: Bool) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory, archived: archived, unreadableCurrent: unreadable)
            await o.export()
            if unreadable {
                #expect(o.model.exportDraft?.phase == .confirming)
                #expect(o.model.exportDraft?.message == .unreadableRecord)
                #expect(try o.harness.exportEntries().isEmpty)
            } else {
                #expect(o.model.exportDraft?.phase == .done(folderName: "서비스 A 내보내기", bundle: o.bundle))
                #expect(try o.manifest().project.archivedAt == date(100))
            }
        }
    }

    enum Failure: String, CaseIterable, Sendable {
        case unreadableRecord, attachmentUnavailable, writeFailed, readFailed

        var message: BoardBrowserModel.ExportDraft.Message {
            switch self {
            case .unreadableRecord: .unreadableRecord
            case .attachmentUnavailable: .attachmentUnavailable
            case .writeFailed: .writeFailed
            case .readFailed: .failed
            }
        }
    }

    @Test("실패하면 결과에 맞는 문구로 확인 단계에 머문다", arguments: Failure.allCases)
    func failureMessages(_ failure: Failure) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            switch failure {
            case .unreadableRecord:
                try withStore(at: o.harness.url) { adapter throws in
                    let models = try adapter.context.fetch(FetchDescriptor<SchemaV1.RevisionModel>())
                    try #require(models.first { $0.sequence == 2 && $0.projectID == o.project }).cause = "알 수 없음"
                    try adapter.save()
                }
            case .attachmentUnavailable:
                let revision = try await o.revisionID(2)
                try withStore(at: o.harness.url) { adapter throws in
                    try adapter.insert(CheckpointRecord(
                        id: fixedID(7201), revisionID: revision, title: "첨부", progressNote: "", nextSteps: "", createdAt: date(2000),
                        attachments: [AttachmentRecord(id: fixedID(7202), relativePath: "없음.png", mediaType: "image/png", byteCount: 4)]
                    ))
                    try adapter.save()
                }
            case .writeFailed:
                o.harness.exportFiles.fail(.createStaging)
            case .readFailed:
                // 첨부가 없어 읽기 단계가 없으므로 Board가 사라진 경우로 본다(같은 문구).
                break
            }
            if failure == .readFailed {
                #expect(BoardBrowserModel.ExportDraft.Message(.rejectedProjectNotFound) == .failed)
                #expect(BoardBrowserModel.ExportDraft.Message(.failedRead) == .failed)
                #expect(BoardBrowserModel.ExportDraft.Message(.exported(bundle: o.bundle)) == nil)
                return
            }
            await o.export()
            let draft = try #require(o.model.exportDraft)
            #expect(draft.phase == .confirming)
            #expect(draft.message == failure.message)
            #expect(o.model.canChooseExportLocation && o.model.canCancelExport)
            #expect(try o.harness.exportEntries().isEmpty)
        }
    }

    @Test("[W24-failure-then-retry-succeeds] 실패 뒤 같은 시트에서 다시 시도해 성공한다")
    func retry() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.exportFiles.fail(.writeManifest)
            o.picker.results = [o.destination, o.destination]
            o.model.beginExport()
            await o.model.chooseExportLocation()
            #expect(o.model.exportDraft?.phase == .confirming)
            #expect(o.model.exportDraft?.message == .writeFailed)
            #expect(o.model.canChooseExportLocation)
            #expect(try o.harness.exportEntries().isEmpty)

            await o.model.chooseExportLocation()
            #expect(o.model.exportDraft?.phase == .done(folderName: "서비스 A 내보내기", bundle: o.bundle))
            #expect(o.model.exportDraft?.message == nil)
            #expect(try o.harness.exportEntries() == ["서비스 A 내보내기"])
            #expect(o.picker.calls == 2)
            #expect(try await o.revisionCount() == 5)
        }
    }

    @Test("[W24-single-export-while-busy] 내보내는 중에는 버튼이 꺼지고 묶음은 하나만 생긴다")
    func singleExport() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.exportGate.hold(BrowserHarness.exportGateID)
            o.picker.results = [o.destination, o.destination]
            o.model.beginExport()
            let running = Task { await o.model.chooseExportLocation() }
            await o.harness.exportGate.waitUntilWaiting(BrowserHarness.exportGateID)

            #expect(o.model.exportDraft?.phase == .exporting)
            #expect(o.model.isExportSheetPresented)
            #expect(!o.model.canChooseExportLocation && !o.model.canCancelExport)
            o.model.cancelExport()
            o.model.finishExport()
            await o.model.chooseExportLocation()
            #expect(o.model.exportDraft?.phase == .exporting)
            #expect(o.picker.calls == 1)
            #expect(try o.harness.exportEntries().isEmpty)

            o.harness.exportGate.release(BrowserHarness.exportGateID)
            await running.value
            #expect(o.model.exportDraft?.phase == .done(folderName: "서비스 A 내보내기", bundle: o.bundle))
            #expect(try o.harness.exportEntries() == ["서비스 A 내보내기"])
        }
    }

    @Test("[W24-success-state-and-reveal] 성공한 뒤에만 완료를 알리고 Finder 표시 요청이 묶음 경로로 간다")
    func successAndReveal() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.model.beginExport()
            #expect(o.model.exportDraft?.phase == .confirming)
            o.picker.results = [o.destination]
            await o.model.chooseExportLocation()
            #expect(o.model.exportDraft?.phase == .done(folderName: "서비스 A 내보내기", bundle: o.bundle))
            #expect(FileManager.default.fileExists(atPath: o.bundle.appending(path: "manifest.json").path))
            #expect(!o.model.canChooseExportLocation && !o.model.canCancelExport)

            o.model.revealExportedBundle()
            #expect(o.harness.actions.revealed.map(\.standardizedFileURL.path) == [o.bundle.standardizedFileURL.path])
            #expect(o.model.exportDraft != nil)

            o.model.finishExport()
            #expect(o.model.exportDraft == nil)
            #expect(o.model.canExportBoard)
        }
    }
}
