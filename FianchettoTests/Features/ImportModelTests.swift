import Foundation
import SwiftData
import Testing
@testable import Fianchetto

/// Board 가져오기 화면 흐름(W25): 폴더 선택 창부터 시작하는 진행 구간, 켜짐 값, 명령 차단, 실패 뒤 다시 고르기,
/// 가져온 Board의 표시(권한 필요)와 '다시 선택…'.
@MainActor
@Suite("Board 가져오기 화면 모델 (W25)")
struct ImportModelTests {
    typealias Message = BoardBrowserModel.ImportDraft.Message
    typealias Phase = BoardBrowserModel.ImportDraft.Phase

    @MainActor
    struct Opened {
        let harness: BrowserHarness
        let directory: URL
        /// Board "기존".
        let existing: UUID
        var model: BoardBrowserModel { harness.model }
        var store: ProjectStore { model.openedStore!.store }
        var picker: ExportPickerScript { harness.importPicker }
        var bundle: URL { directory.appending(path: "고른 곳/서비스 A 내보내기", directoryHint: .isDirectory) }
        var here: URL { directory.appending(path: "here", directoryHint: .isDirectory) }

        func writeBundle(_ mutate: (inout BoardImportFixture) -> Void = { _ in }, attachments: [String: Data]? = ["X1.png": BoardImportFixture.x1Bytes]) throws {
            try BoardImportFixture.writeBundle(at: bundle, manifest: BoardImportFixture.manifest(mutate), attachments: attachments)
        }

        /// 메뉴를 실행해 묶음을 고른다.
        func importBundle() async {
            picker.results.append(bundle)
            await model.beginImport()
        }

        /// 묶음을 가져오고 완료 시트를 닫는다. 새 Board의 ID를 돌려준다.
        func imported() async throws -> UUID {
            await importBundle()
            guard case .done = model.importDraft?.phase else {
                Issue.record("import did not finish: \(String(describing: model.importDraft?.phase))")
                throw CancellationError()
            }
            model.finishImport()
            return try #require(model.selectedBoardID)
        }

        func revisionID(_ sequence: Int, of board: UUID) async throws -> UUID {
            try #require(try await store.revisionSummaries(projectID: board).first { $0.sequence == sequence }).id
        }

        func revisionCount(_ board: UUID) async throws -> Int { try await store.revisionSummaries(projectID: board).count }

        func viewPast(_ sequence: Int, of board: UUID) async throws {
            await model.selectInspectorTab(.history)
            await model.history.select(.revision(try await revisionID(sequence, of: board)))
        }

        func selectNode(named name: String) async throws {
            let snapshot = model.history.selectedSnapshot ?? model.loadedSnapshot
            await model.selectNode(try #require(snapshot?.node(named: name)).id)
        }

        /// 고른 항목이 가리키는 참조.
        func selectedReference() async throws -> ResourceReferenceRecord {
            let id = try #require(selectedNode?.referenceID)
            return try #require(try await store.reference(id))
        }

        /// 지금 보이는 구성(과거 구성을 보고 있으면 그 구성)에서 고른 항목.
        var selectedNode: ConfigurationNode? {
            let snapshot = model.history.selectedSnapshot ?? model.loadedSnapshot
            return snapshot?.nodes.first { $0.id == model.selectedNodeID }
        }

        func noticeText() -> String? { model.linkNotice.map(model.noticeText) }

        /// 보관되지 않은 Board 이름(이름순).
        func boardNames() -> [String] { model.activeBoards.map(\.name).sorted() }
    }

    /// 저장소에 Board "기존"(revision 2개, 참조 1개, 체크포인트 1개). 묶음 폴더 "서비스 A 내보내기"는 Background 그대로다.
    private func opened(_ directory: URL, archived: Bool = false, select: Bool = true) async throws -> Opened {
        let harness = BrowserHarness(directory: directory.appending(path: "browser"), serviceClock: TestClock(startingAt: date(1000)))
        let legacy = try TargetFiles.folder(directory, "targets/legacy")
        var existing = fixedID(1)
        try await seedStore(in: directory, at: harness.url) { seed in
            existing = try await makeBoard(seed, "기존")
            _ = try await seed.linking.link(LinkRequest(projectID: existing, parentID: nil, position: nil, urls: [legacy]))
        }
        await harness.model.start()
        await harness.model.select(existing)
        await harness.model.beginCheckpoint()
        harness.model.checkpointDraft?.title = "기존 지점"
        await harness.model.confirmCheckpoint()
        #expect(harness.model.checkpointDraft == nil)
        if archived { await harness.model.archiveSelected() }
        let o = Opened(harness: harness, directory: directory, existing: existing)
        try o.writeBundle()
        if !select {
            let fresh = BrowserHarness(directory: directory.appending(path: "fresh"))
            try copyStoreFiles(from: harness.url, to: fresh.url)
            await fresh.model.start()
            return Opened(harness: fresh, directory: directory, existing: existing)
        }
        return o
    }

    // MARK: 진입

    enum Situation: String, CaseIterable, Sendable {
        case current, noSelection, emptyStore, past, comparing, archived, checkpointPanel
        case loading, storeRecovery, listUnavailable
        case createSheet, checkpointSheet, restoreSheet, duplicateSheet, replacementConfirmation, nodeDialogs
        case exportFlow, importChooser, importSheet

        var enabled: Bool {
            switch self {
            case .current, .noSelection, .emptyStore, .past, .comparing, .archived, .checkpointPanel: true
            default: false
            }
        }
    }

    @Test("[W25-entry-enablement] 'Board 가져오기…'는 Board 목록이 보이고 다른 시트·확인 창·선택 창이 없을 때 켜진다", arguments: Situation.allCases)
    func entryEnablement(_ situation: Situation) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            switch situation {
            case .emptyStore:
                let harness = BrowserHarness(directory: directory.appending(path: "browser"))
                await harness.model.start()
                #expect(harness.model.activeBoards.isEmpty)
                #expect(harness.model.canImportBoard)
                return
            case .loading:
                let harness = BrowserHarness(directory: directory.appending(path: "browser"))
                #expect(harness.model.phase == .loading)
                #expect(!harness.model.canImportBoard)
                await harness.model.beginImport()
                #expect(harness.importPicker.calls == 0)
                return
            case .storeRecovery:
                let harness = BrowserHarness(directory: directory.appending(path: "browser"), script: OpenScript([.damaged]))
                await harness.model.start()
                #expect(harness.model.phase == .storeUnavailable(.damaged))
                #expect(!harness.model.canImportBoard)
                await harness.model.beginImport()
                #expect(harness.importPicker.calls == 0)
                return
            case .listUnavailable:
                let seed = BrowserHarness(directory: directory.appending(path: "seed"))
                try await seedStore(in: directory, at: seed.url) { _ = try await makeBoard($0) }
                try withStore(at: seed.url) { store throws in
                    store.context.insert(SchemaV1.ProjectModel(
                        id: fixedID(599), createdAt: date(5), currentRevisionID: fixedID(598), archivedAt: nil,
                        originKind: "fork", originProjectID: nil, originRevisionID: nil
                    ))
                    try store.save()
                }
                let harness = BrowserHarness(directory: directory.appending(path: "browser"))
                try copyStoreFiles(from: seed.url, to: harness.url)
                await harness.model.start()
                #expect(harness.model.phase == .listUnavailable)
                #expect(!harness.model.canImportBoard)
                await harness.model.beginImport()
                #expect(harness.importPicker.calls == 0)
                return
            default:
                break
            }
            let o = try await opened(directory, archived: situation == .archived, select: situation != .noSelection)
            var enabled: Bool?
            switch situation {
            case .current, .archived:
                #expect(o.model.selectedBoardID == o.existing)
            case .noSelection:
                #expect(o.model.selectedBoardID == nil)
            case .past:
                try await o.viewPast(1, of: o.existing)
                #expect(o.model.isViewingPast)
            case .comparing:
                try await o.viewPast(1, of: o.existing)
                await o.model.compareWithCurrent()
                #expect(o.model.isComparing)
            case .checkpointPanel:
                await o.model.selectInspectorTab(.history)
                let summary = try #require(o.model.history.checkpoints.first)
                await o.model.history.select(.checkpoint(summary.id))
                #expect(o.model.history.selectedCheckpoint != nil)
            case .createSheet:
                o.model.beginCreate()
                #expect(o.model.creation != nil)
            case .checkpointSheet:
                await o.model.beginCheckpoint()
                #expect(o.model.checkpointDraft != nil)
            case .restoreSheet:
                try await o.viewPast(1, of: o.existing)
                o.model.beginRestore()
                #expect(o.model.restorePreview != nil)
            case .duplicateSheet:
                try await o.viewPast(1, of: o.existing)
                o.model.beginDuplicate()
                #expect(o.model.duplication != nil)
            case .replacementConfirmation:
                try await o.selectNode(named: "legacy")
                o.harness.picker.replacementResults = [try TargetFiles.folder(directory, "targets/other")]
                await o.model.beginReplaceTarget()
                #expect(o.model.replacement != nil)
            case .nodeDialogs:
                try await o.selectNode(named: "legacy")
                o.model.beginRename()
                #expect(o.model.rename != nil)
                #expect(!o.model.canImportBoard)
                o.model.cancelRename()
                o.model.beginRenameNode()
                #expect(o.model.nodeForm != nil)
                #expect(!o.model.canImportBoard)
                o.model.nodeForm = nil
                o.model.beginMove()
                #expect(o.model.moveDialog != nil)
                #expect(!o.model.canImportBoard)
                o.model.cancelMove()
                o.model.beginRemove()
                #expect(o.model.removal != nil)
            case .exportFlow:
                o.model.beginExport()
                #expect(!o.model.canImportBoard)
                o.harness.exportPicker.onPick = { enabled = o.model.canImportBoard }
                await o.model.chooseExportLocation()
                #expect(o.harness.exportPicker.calls == 1)
                enabled = (enabled ?? true) || o.model.canImportBoard
            case .importChooser:
                o.picker.results = [nil]
                o.picker.onPick = { enabled = o.model.canImportBoard }
                await o.model.beginImport()
                #expect(o.picker.calls == 1)
            case .importSheet:
                await o.importBundle()
                #expect(o.model.isImportSheetPresented)
            default:
                break
            }
            #expect((enabled ?? o.model.canImportBoard) == situation.enabled)
            if !situation.enabled, situation != .importChooser {
                // 꺼져 있을 때는 동작을 직접 불러도 선택 창이 새로 뜨지 않는다.
                let calls = o.picker.calls
                await o.model.beginImport()
                #expect(o.picker.calls == calls)
            }
        }
    }

    @Test("[W25-chooser-cancel-changes-nothing] 폴더 선택 창을 취소하면 시트도 안내도 없이 끝나고 아무것도 바뀌지 않는다")
    func chooserCancel() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let rows = try allStoreRows(of: o.harness.url, copiedTo: directory.appending(path: "rows-before"))
            var during: (presented: Bool, phase: Phase?) = (true, nil)
            o.picker.results = [nil]
            o.picker.onPick = { during = (o.model.isImportSheetPresented, o.model.importDraft?.phase) }

            await o.model.beginImport()

            #expect(during.presented == false)
            #expect(during.phase == .choosingFolder)
            #expect(o.model.importDraft == nil)
            #expect(!o.model.isImportSheetPresented)
            #expect(o.model.linkNotice == nil)
            #expect(o.boardNames() == ["기존"])
            #expect(o.model.selectedBoardID == o.existing)
            #expect(try allStoreRows(of: o.harness.url, copiedTo: directory.appending(path: "rows-after")) == rows)
            #expect(o.harness.importFiles.writes.isEmpty)
            #expect(o.model.canImportBoard)
        }
    }

    // MARK: 진행 구간의 명령 차단

    enum Stage: String, CaseIterable, Sendable { case chooser, progress, failure, done }

    struct Commands: Equatable {
        var addToBoard, renameNode, moveSelected, removeSelected, setPurpose, replaceTarget, reselect: Bool
        var saveCheckpoint, renameBoard, archive, createBoard, exportBoard, importBoard: Bool

        static let allOff = Commands(
            addToBoard: false, renameNode: false, moveSelected: false, removeSelected: false, setPurpose: false, replaceTarget: false,
            reselect: false, saveCheckpoint: false, renameBoard: false, archive: false, createBoard: false, exportBoard: false,
            importBoard: false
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
            saveCheckpoint: model.canSaveCheckpoint, renameBoard: model.canRenameSelectedBoard, archive: model.canArchiveSelected,
            createBoard: model.canCreateBoard, exportBoard: model.canExportBoard, importBoard: model.canImportBoard
        )
    }

    private func kept(_ model: BoardBrowserModel) -> Kept {
        Kept(
            open: model.canOpenSelected, reveal: model.canRevealSelected, refresh: model.canRefreshStatuses,
            history: model.canShowHistory, viewMode: model.canChangeViewMode
        )
    }

    /// 꺼진 명령의 동작을 직접 부른다. 선택 창이나 시트가 뜨면 안 된다.
    private func callBlockedActions(_ o: Opened, directory: URL) async {
        o.model.beginCreate()
        await o.model.beginCheckpoint()
        o.model.beginRestore()
        o.model.beginDuplicate()
        o.model.beginAddGroup()
        o.model.beginRename()
        o.model.beginRenameNode()
        o.model.beginMove()
        o.model.beginRemove()
        o.model.beginExport()
        await o.model.archiveSelected()
        await o.model.beginReplaceTarget()
        await o.model.reselectSelectedTarget()
        o.harness.picker.results = [[directory.appending(path: "targets/legacy")]]
        await o.model.addBishops()
    }

    private func expectNothingOpened(_ o: Opened, _ stage: Stage) {
        #expect(o.model.creation == nil && o.model.checkpointDraft == nil && o.model.restorePreview == nil, "\(stage)")
        #expect(o.model.duplication == nil && o.model.nodeForm == nil && o.model.rename == nil, "\(stage)")
        #expect(o.model.moveDialog == nil && o.model.removal == nil && o.model.replacement == nil && o.model.exportDraft == nil, "\(stage)")
        #expect(o.harness.picker.calls == 0 && o.harness.picker.replacementKinds.isEmpty, "\(stage)")
        #expect(o.harness.exportPicker.calls == 0, "\(stage)")
    }

    @Test("[W25-import-phase-blocks-commands] 폴더 선택 창이 떠 있거나 시트가 열려 있는 동안 편집과 다른 시트 명령은 꺼지고 동작하지 않는다",
          arguments: Stage.allCases)
    func blocksCommands(_ stage: Stage) async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try await o.selectNode(named: "legacy")
            let before = commands(o.model)
            #expect(before.addToBoard && before.renameNode && before.moveSelected && before.removeSelected && before.setPurpose)
            #expect(before.replaceTarget && before.reselect && before.saveCheckpoint && before.renameBoard && before.archive)
            #expect(before.createBoard && before.exportBoard && before.importBoard)
            let keptBefore = kept(o.model)
            #expect(keptBefore.open && keptBefore.reveal && keptBefore.refresh && keptBefore.history && keptBefore.viewMode)

            switch stage {
            case .chooser:
                var during: (Commands, Kept)?
                o.picker.results = [nil]
                o.picker.onPick = {
                    during = (commands(o.model), kept(o.model))
                    await callBlockedActions(o, directory: directory)
                    expectNothingOpened(o, stage)
                }
                await o.model.beginImport()
                #expect(during?.0 == .allOff)
                #expect(during?.1 == keptBefore)
                #expect(o.picker.calls == 1)
            case .progress:
                o.harness.importGate.hold(BrowserHarness.importGateID)
                o.picker.results = [o.bundle]
                async let running: Void = o.model.beginImport()
                await o.harness.importGate.waitUntilWaiting(BrowserHarness.importGateID)
                #expect(o.model.importDraft?.phase == .importing)
                #expect(commands(o.model) == .allOff)
                #expect(kept(o.model) == keptBefore)
                await callBlockedActions(o, directory: directory)
                expectNothingOpened(o, stage)
                o.harness.importGate.release(BrowserHarness.importGateID)
                await running
            case .failure:
                o.picker.results = [directory.appending(path: "targets")]
                await o.model.beginImport()
                #expect(o.model.importDraft?.phase == .failed(.notABundle))
                #expect(commands(o.model) == .allOff)
                #expect(kept(o.model) == keptBefore)
                await callBlockedActions(o, directory: directory)
                expectNothingOpened(o, stage)
            case .done:
                await o.importBundle()
                #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 1))
                #expect(commands(o.model) == .allOff)
                #expect(o.model.canShowHistory && o.model.canChangeViewMode && o.model.canRefreshStatuses)
                await callBlockedActions(o, directory: directory)
                expectNothingOpened(o, stage)
            }
            #expect(try await o.revisionCount(o.existing) == 2)
            #expect(try await o.store.project(o.existing)?.archivedAt == nil)
        }
    }

    @Test("[W25-store-closed-during-chooser] 폴더 선택 창이 떠 있는 사이 저장소가 닫히면 가져오지 않는다")
    func storeClosedDuringChooser() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.picker.results = [o.bundle]
            // 저장소가 닫혔다가 다시 열린 뒤 선택 창이 폴더를 돌려준다.
            o.picker.onPick = { await o.model.start() }

            await o.model.beginImport()

            #expect(o.model.importDraft == nil)
            #expect(!o.model.isImportSheetPresented)
            #expect(o.harness.importFiles.calledOnMainThread.isEmpty)
            #expect(o.harness.importFiles.writes.isEmpty)
            #expect(o.boardNames() == ["기존"])
        }
    }

    // MARK: 진행과 결과 표시

    @Test("[W25-progress-sheet] 폴더를 고르면 진행 중인 시트가 열리고 끝나기 전에는 닫을 수 없다")
    func progressSheet() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.importGate.hold(BrowserHarness.importGateID)
            o.picker.results = [o.bundle]
            var presentedWhileChoosing = true
            o.picker.onPick = { presentedWhileChoosing = o.model.isImportSheetPresented }

            async let running: Void = o.model.beginImport()
            await o.harness.importGate.waitUntilWaiting(BrowserHarness.importGateID)

            #expect(!presentedWhileChoosing)
            #expect(o.model.isImportSheetPresented)
            #expect(o.model.importDraft?.phase == .importing)
            #expect(!o.model.canCloseImport && !o.model.canChooseAnotherImportFolder)
            // 닫기·완료·다른 폴더 선택을 직접 불러도 진행 중인 시트는 그대로다.
            o.model.closeImport()
            o.model.finishImport()
            await o.model.chooseAnotherImportFolder()
            #expect(o.model.importDraft?.phase == .importing)
            #expect(o.picker.calls == 1)
            #expect(o.boardNames() == ["기존"])

            o.harness.importGate.release(BrowserHarness.importGateID)
            await running
            #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 1))
        }
    }

    @Test("[W25-success-sheet-selects-board] 가져오기가 끝나면 시트가 완료를 알리고 새 Board가 선택된다", .tags(.A15))
    func successSelectsBoard() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try await o.viewPast(1, of: o.existing)
            #expect(o.model.isViewingPast)

            await o.importBundle()

            #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 1))
            #expect(o.model.isImportSheetPresented)
            #expect(!o.model.canCloseImport && !o.model.canChooseAnotherImportFolder)
            #expect(o.boardNames() == ["기존", "서비스 A"])
            let imported = try #require(o.model.selectedBoardID)
            #expect(imported != o.existing && imported != BoardImportFixture.p1)
            #expect(!o.model.isViewingPast)
            #expect(o.model.loadedSnapshot?.nodes.map(\.displayName).sorted() == ["backend", "개발"])
            // 실패 단계의 '닫기'는 완료 시트를 닫지 않는다.
            o.model.closeImport()
            #expect(o.model.importDraft != nil)

            o.model.finishImport()
            #expect(o.model.importDraft == nil)
            #expect(!o.model.isImportSheetPresented)
            #expect(o.model.canAddToBoard && o.model.canSaveCheckpoint && o.model.canCreateBoard && o.model.canImportBoard)
        }
    }

    @Test("[W25-done-only-after-save] 저장이 실패하면 완료를 보이지 않고 Board 목록과 선택은 그대로다")
    func doneOnlyAfterSave() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.fault.failNext()
            await o.importBundle()
            #expect(o.model.importDraft?.phase == .failed(.saveFailed))
            #expect(o.boardNames() == ["기존"])
            #expect(o.model.selectedBoardID == o.existing)
            #expect(try await o.store.projectListings().count == 1)
        }
    }

    @Test("[W25-success-without-linked-items] 현재 구성에 Bishop이 없는 Board를 가져오면 다시 연결할 항목 수는 0이다")
    func successWithoutLinkedItems() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try o.writeBundle({ fixture in
                fixture.revisions = [fixture.revisions[0]]
                fixture.project["currentRevisionID"] = BoardImportFixture.revisionID(1).uuidString
                fixture.references = []
                fixture.checkpoints = []
            }, attachments: nil)
            await o.importBundle()
            #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 0))
        }
    }

    // MARK: 실패

    private func prepare(_ message: Message, _ o: Opened) throws {
        switch message {
        case .notABundle:
            try FileManager.default.removeItem(at: o.bundle.appending(path: "manifest.json"))
        case .unsupportedVersion:
            try o.writeBundle { $0.top["formatVersion"] = 2 }
        case .damagedBundle:
            try o.writeBundle { $0.revisions.removeLast() }
        case .attachmentUnavailable:
            try FileManager.default.removeItem(at: o.bundle.appending(path: "attachments/X1.png"))
        case .readFailed:
            o.harness.importFiles.fail(.manifestRead)
        case .saveFailed:
            o.harness.fault.failNext()
        }
    }

    @Test("[W25-failure-messages] 가져오지 못하면 시트가 이유를 보이고 닫기와 다른 폴더 선택이 켜진다", arguments: Message.allCases)
    func failureMessages(_ message: Message) async throws {
        let texts: [Message: String] = [
            .notABundle: "고른 폴더는 Fianchetto에서 내보낸 폴더가 아닙니다.",
            .unsupportedVersion: "이 버전의 Fianchetto에서 열 수 없는 형식입니다.",
            .damagedBundle: "내보낸 내용이 손상되어 가져오지 못했습니다.",
            .attachmentUnavailable: "첨부 이미지가 없거나 손상되어 가져오지 못했습니다.",
            .readFailed: "고른 폴더를 읽지 못했습니다. 다시 시도하세요.",
            .saveFailed: "가져온 내용을 저장하지 못했습니다. 다시 시도하세요.",
        ]
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try prepare(message, o)

            await o.importBundle()

            #expect(o.model.importDraft?.phase == .failed(message))
            #expect(message.text == texts[message])
            #expect(o.model.isImportSheetPresented)
            #expect(o.model.canCloseImport && o.model.canChooseAnotherImportFolder)
            #expect(o.boardNames() == ["기존"])
            #expect(o.model.selectedBoardID == o.existing)
            // '완료'는 실패 시트를 닫지 않는다.
            o.model.finishImport()
            #expect(o.model.importDraft != nil)
            o.model.closeImport()
            #expect(o.model.importDraft == nil)
            #expect(o.model.canImportBoard)
        }
    }

    @Test("[W25-failure-retry-other-folder] 실패한 뒤 다른 폴더를 골라 성공하면 새 Board는 하나만 생긴다")
    func retryOtherFolder() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let empty = try TargetFiles.folder(directory, "빈 폴더")
            o.picker.results = [empty, o.bundle]
            await o.model.beginImport()
            #expect(o.model.importDraft?.phase == .failed(.notABundle))

            var during: (presented: Bool, phase: Phase?) = (true, nil)
            o.picker.onPick = { during = (o.model.isImportSheetPresented, o.model.importDraft?.phase) }
            await o.model.chooseAnotherImportFolder()

            #expect(during.presented == false)
            #expect(during.phase == .choosingFolder)
            #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 1))
            #expect(o.boardNames() == ["기존", "서비스 A"])
            #expect(try await o.store.projectListings().count == 2)
        }
    }

    @Test("[W25-failure-retry-other-folder] 다시 고른 뒤 진행 중에는 실패 안내 없이 진행 표시만 보인다")
    func retryShowsProgress() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let empty = try TargetFiles.folder(directory, "빈 폴더")
            o.picker.results = [empty, o.bundle]
            await o.model.beginImport()
            o.harness.importGate.hold(BrowserHarness.importGateID)
            async let running: Void = o.model.chooseAnotherImportFolder()
            await o.harness.importGate.waitUntilWaiting(BrowserHarness.importGateID)
            #expect(o.model.importDraft?.phase == .importing)
            #expect(o.model.isImportSheetPresented)
            o.harness.importGate.release(BrowserHarness.importGateID)
            await running
        }
    }

    @Test("[W25-failure-retry-cancel] 다른 폴더 선택 창을 취소하면 같은 실패 안내로 돌아온다")
    func retryCancel() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let empty = try TargetFiles.folder(directory, "빈 폴더")
            o.picker.results = [empty, nil]
            await o.model.beginImport()
            let rows = try allStoreRows(of: o.harness.url, copiedTo: directory.appending(path: "rows-before"))

            await o.model.chooseAnotherImportFolder()

            #expect(o.picker.calls == 2)
            #expect(o.model.importDraft?.phase == .failed(.notABundle))
            #expect(o.model.isImportSheetPresented)
            #expect(o.model.canCloseImport && o.model.canChooseAnotherImportFolder)
            #expect(try allStoreRows(of: o.harness.url, copiedTo: directory.appending(path: "rows-after")) == rows)
        }
    }

    @Test("[W25-save-failure-retry] 저장 실패 뒤 같은 폴더를 다시 고르면 가져오고 Board는 하나만 생긴다")
    func saveFailureRetry() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.fault.failNext()
            o.picker.results = [o.bundle, o.bundle]
            await o.model.beginImport()
            #expect(o.model.importDraft?.phase == .failed(.saveFailed))

            await o.model.chooseAnotherImportFolder()

            #expect(o.model.importDraft?.phase == .done(name: "서비스 A", linkedItemCount: 1))
            #expect(o.boardNames() == ["기존", "서비스 A"])
            #expect(try await o.store.projectListings().count == 2)
        }
    }

    // MARK: 가져온 Board의 표시와 다시 선택

    @Test("[W25-imported-items-show-access-required] 가져온 Bishop은 현재·과거 구성에서 '권한 필요'로 보이고 다른 항목과 기존 Board는 그대로다",
          .tags(.A15))
    func accessRequired() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let legacy = try #require(o.model.loadedSnapshot?.node(named: "legacy")).id
            await o.model.refreshStatuses()
            // 정상이면 상태 표시가 없다.
            #expect(o.model.displayedStatus(of: legacy) == nil)

            let imported = try await o.imported()
            await o.model.refreshStatuses()
            let snapshot = try #require(o.model.loadedSnapshot)
            let backend = try #require(snapshot.node(named: "backend")).id
            #expect(o.model.displayedStatus(of: backend) == .accessRequired)
            #expect(o.model.statusText(.accessRequired) == "권한 필요")
            #expect(o.model.displayedStatus(of: try #require(snapshot.node(named: "개발")).id) == nil)

            try await o.viewPast(4, of: imported)
            try await o.selectNode(named: "backend")
            #expect(o.model.displayedStatus(of: backend) == .accessRequired)

            await o.model.select(o.existing)
            await o.model.refreshStatuses()
            #expect(o.model.displayedStatus(of: legacy) == nil)
        }
    }

    @Test("[W25-open-without-access] 접근 정보가 없는 Bishop의 열기와 Finder에서 보기는 '권한 필요' 안내를 보이고 대상에 접근하지 않는다")
    func openWithoutAccess() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            try await o.selectNode(named: "backend")
            let before = try await o.selectedReference()

            await o.model.openSelected()
            #expect(o.noticeText() == "열지 못했습니다. 상태: 권한 필요")
            #expect(o.harness.launcher.opened.isEmpty)
            o.model.dismissLinkNotice()

            await o.model.revealSelected()
            #expect(o.noticeText() == "열지 못했습니다. 상태: 권한 필요")
            #expect(o.harness.launcher.revealed.isEmpty)
            #expect(try await o.revisionCount(imported) == 6)
            #expect(try await o.selectedReference() == before)
            #expect(o.harness.bookmarks.scopedResolutions.allSatisfy { $0 == "legacy" })
        }
    }

    @Test("[W25-reselect-chooser-cancel] '다시 선택…'의 대상 선택 창을 취소하면 아무것도 바뀌지 않는다")
    func reselectCancel() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            try await o.selectNode(named: "backend")
            o.harness.picker.replacementResults = [nil]

            await o.model.reselectSelectedTarget()

            #expect(o.harness.picker.replacementKinds == [.folder])
            #expect(try await o.selectedReference().bookmarkData.isEmpty)
            #expect(o.model.displayedStatus(of: try #require(o.model.selectedNodeID)) == .accessRequired)
            #expect(o.model.linkNotice == nil && o.model.replacement == nil)
            #expect(try await o.revisionCount(imported) == 6)
        }
    }

    @Test("[W25-reselect-fills-access-without-revision] 현재 화면의 '다시 선택…'은 확인 창 없이 접근 정보를 채우고 정상으로 보인다")
    func reselectFills() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            try await o.selectNode(named: "backend")
            o.harness.picker.replacementResults = [try TargetFiles.folder(o.here, "api")]

            await o.model.reselectSelectedTarget()

            #expect(o.model.replacement == nil && o.model.linkNotice == nil)
            #expect(try await o.selectedReference().bookmarkData.isEmpty == false)
            // 정상이면 상태 표시가 없다.
            #expect(o.model.displayedStatus(of: try #require(o.model.selectedNodeID)) == nil)
            #expect(try await o.revisionCount(imported) == 6)
        }
    }

    @Test("[W25-fill-from-past-view] 과거 구성에만 남은 참조도 과거 화면의 '다시 선택…'으로 채우고 같은 대상 안내는 보이지 않는다")
    func fillFromPastView() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            let current = try await o.store.project(imported)?.currentRevisionID
            try await o.viewPast(4, of: imported)
            try await o.selectNode(named: "backend")
            let pastSnapshot = o.model.history.selectedSnapshot
            #expect(o.selectedNode?.recordedPath == "/dev/api-v2")
            o.harness.picker.replacementResults = [try TargetFiles.folder(o.here, "api-v2")]

            await o.model.reselectSelectedTarget()

            #expect(o.model.linkNotice == nil)
            #expect(try await o.selectedReference().bookmarkData.isEmpty == false)
            // 정상이면 상태 표시가 없다.
            #expect(o.model.displayedStatus(of: try #require(o.model.selectedNodeID)) == nil)
            #expect(try await o.revisionCount(imported) == 6)
            #expect(try await o.store.project(imported)?.currentRevisionID == current)
            #expect(o.model.history.selectedSnapshot == pastSnapshot)
            #expect(o.model.isViewingPast)
        }
    }

    @Test("[W25-fill-on-archived] 보관한 가져온 Board에서도 '다시 선택…'으로 채우고 보관 안내는 보이지 않는다")
    func fillOnArchived() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            await o.model.archiveSelected()
            #expect(try await o.store.project(imported)?.archivedAt != nil)
            await o.model.select(imported)
            try await o.selectNode(named: "backend")
            o.harness.picker.replacementResults = [try TargetFiles.folder(o.here, "api")]

            await o.model.reselectSelectedTarget()

            #expect(o.model.linkNotice == nil)
            #expect(try await o.selectedReference().bookmarkData.isEmpty == false)
            #expect(try await o.revisionCount(imported) == 6)
        }
    }

    @Test("[W25-fill-rejects-unusable-target] 연결할 수 없는 대상을 고르면 채우지 않고 기존 안내를 보인다")
    func fillRejectsUnusable() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            try await o.selectNode(named: "backend")
            let locked = try TargetFiles.folder(o.here, "locked")
            o.harness.bookmarks.fail(["locked"])
            o.harness.picker.replacementResults = [try TargetFiles.file(o.here, "readme.md"), locked]

            await o.model.reselectSelectedTarget()
            #expect(o.noticeText() == "연결 대상을 바꾸지 못했습니다.")
            o.model.dismissLinkNotice()
            await o.model.reselectSelectedTarget()
            #expect(o.noticeText() == "연결하지 못한 항목이 있어 아무것도 추가하지 않았습니다: locked")

            #expect(try await o.selectedReference().bookmarkData.isEmpty)
            #expect(o.model.displayedStatus(of: try #require(o.model.selectedNodeID)) == .accessRequired)
            #expect(try await o.revisionCount(imported) == 6)
        }
    }

    @Test("[W25-fill-save-failure] 접근 정보를 저장하지 못하면 저장 실패를 알리고 '권한 필요' 그대로다")
    func fillSaveFailure() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            _ = try await o.imported()
            try await o.selectNode(named: "backend")
            o.harness.picker.replacementResults = [try TargetFiles.folder(o.here, "api")]
            o.harness.fault.failNext()

            await o.model.reselectSelectedTarget()

            #expect(o.noticeText() == "저장하지 못했습니다. 다시 시도하세요.")
            #expect(try await o.selectedReference().bookmarkData.isEmpty)
            #expect(o.model.displayedStatus(of: try #require(o.model.selectedNodeID)) == .accessRequired)
        }
    }

    @Test("[W25-reselect-after-fill-existing-rules] 채운 뒤 다른 폴더를 다시 선택하면 연결 대상 변경 확인 창이 뜨고 확인 전에는 기록이 없다")
    func reselectAfterFill() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            try await o.selectNode(named: "backend")
            o.harness.picker.replacementResults = [try TargetFiles.folder(o.here, "api"), try TargetFiles.folder(o.here, "other")]
            await o.model.reselectSelectedTarget()
            #expect(o.model.replacement == nil)

            await o.model.reselectSelectedTarget()

            #expect(o.model.replacement != nil)
            #expect(try await o.revisionCount(imported) == 6)
        }
    }

    // MARK: 이력과 편집

    private func entryLabels(_ model: BoardBrowserModel) -> [String] {
        model.history.entries.map { entry in
            switch entry {
            case let .revision(row): "\(row.summary.sequence) \(model.history.causeText(row))"
            case let .checkpoint(summary): "체크포인트 \(summary.title)"
            }
        }
    }

    @Test("[W25-later-checkpoint-above-import-row] 가져온 시각보다 늦게 저장된 체크포인트 행은 '가져오기' 행 위에 온다")
    func laterCheckpointAboveImportRow() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            o.harness.importClock.set(Date(timeIntervalSinceReferenceDate: 4_200))
            let imported = try await o.imported()
            await o.model.selectInspectorTab(.history)

            #expect(entryLabels(o.model) == [
                "체크포인트 교체 후", "6 가져오기", "5 #2에서 복원", "4 연결 대상 변경", "체크포인트 1차 완료", "3 웹 링크 추가", "2 Bishop 추가",
                "1 Board 만들기",
            ])
            let later = try #require(try await o.store.checkpointSummaries(projectID: imported).first { $0.title == "교체 후" })
            #expect(later.createdAt == Date(timeIntervalSinceReferenceDate: 4_500))
            #expect(later.sequence == 4)
        }
    }

    @Test("[W25-history-preserved] 이력 탭의 맨 위 행은 '가져오기'이고 그 아래는 원본 순서 그대로다")
    func historyRows() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            _ = try await o.imported()
            await o.model.selectInspectorTab(.history)
            #expect(entryLabels(o.model) == [
                "6 가져오기", "5 #2에서 복원", "체크포인트 교체 후", "4 연결 대상 변경", "체크포인트 1차 완료", "3 웹 링크 추가", "2 Bishop 추가",
                "1 Board 만들기",
            ])
        }
    }

    @Test("[W25-history-preserved] 제목이 빈 체크포인트가 든 묶음도 가져오고 이력 탭이 그 행을 보인다")
    func blankTitleCheckpointRow() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            try o.writeBundle { $0.checkpoints[1]["title"] = "" }
            _ = try await o.imported()
            await o.model.selectInspectorTab(.history)
            let blank = try #require(o.model.history.checkpoints.first { $0.title.isEmpty })
            #expect(entryLabels(o.model).contains("체크포인트 "))
            await o.model.history.select(.checkpoint(blank.id))
            #expect(o.model.history.selectedCheckpoint?.id == blank.id)
        }
    }

    @Test("[W25-imported-board-editable] 가져온 Board에서 Wing을 더하면 순번 7이 생기고 이전 구성과 다른 Board는 그대로다")
    func importedBoardEditable() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let o = try await opened(directory)
            let imported = try await o.imported()
            let sixth = try await o.store.snapshot(revisionID: try await o.revisionID(6, of: imported))

            o.model.beginAddGroup()
            o.model.nodeForm?.name = "새 묶음"
            await o.model.confirmNodeForm()

            let summaries = try await o.store.revisionSummaries(projectID: imported)
            #expect(summaries.count == 7)
            #expect(summaries.first { $0.sequence == 7 }?.cause == .edited(.addGroup))
            #expect(try await o.store.snapshot(revisionID: try await o.revisionID(6, of: imported)) == sixth)
            #expect(o.model.loadedSnapshot?.node(named: "새 묶음") != nil)
            #expect(try await o.revisionCount(o.existing) == 2)
        }
    }
}
