import Foundation
import Testing
@testable import Fianchetto

@Suite("읽기와 디코딩 범위 (W26)", .tags(.A17))
@MainActor
struct DecodeScopeTests {
    enum Action: String, CaseIterable, Sendable, CustomTestStringConvertible {
        case reselectBoard, showPast, compareWithCurrent, compareTwoRecords, restore, duplicate, renameNode, selectCheckpoint, lookUpDate
        var testDescription: String { rawValue }
    }

    @Test("[W26-history-open-bounded] 이력 목록을 열면 한 묶음만 더하고 어떤 revision도 디코딩하지 않는다")
    func historyOpenBounded() async throws {
        let browser = try await SampleBrowser.started()
        defer { browser.cleanUp() }
        #expect(browser.model.selectedBoardID == browser.sample.selectedProjectID)
        browser.resetDecoded()

        await browser.model.toggleHistory()

        #expect(browser.model.history.rows.count == HistoryPanelModel.pageSize)
        #expect(browser.model.history.rows.count <= 50)
        #expect(browser.model.history.rows.first?.summary.sequence == 1_000)
        // 묶음 뒤에 읽지 않은 revision이 남아 있다.
        #expect(browser.model.history.hasMore)
        #expect(browser.decoded.isEmpty)
    }

    @Test("[W26-history-more-bounded] 이력 목록의 다음 묶음을 읽어도 어떤 revision도 디코딩하지 않는다")
    func historyMoreBounded() async throws {
        let browser = try await SampleBrowser.started()
        defer { browser.cleanUp() }
        await browser.model.toggleHistory()
        let before = browser.model.history.rows.count
        browser.resetDecoded()

        await browser.model.history.loadMore()

        #expect(browser.model.history.rows.count - before == HistoryPanelModel.pageSize)
        #expect(browser.model.history.rows.last?.summary.sequence == 901)
        #expect(browser.model.history.hasMore)
        #expect(browser.decoded.isEmpty)
    }

    @Test("[W26-decode-only-touched] revision이 1,000개여도 한 동작이 디코딩하는 revision은 그 동작이 다루는 구성뿐이다", arguments: Action.allCases)
    func decodeOnlyTouched(action: Action) async throws {
        let browser = try await SampleBrowser.started()
        defer { browser.cleanUp() }
        let model = browser.model
        guard case .loaded = model.current else {
            Issue.record("현재 구성이 보이지 않는다")
            return
        }
        let store = try browser.store
        browser.resetDecoded()

        var allowedSelected: Set<Int> = []
        var allowedOther: Set<UUID> = []
        switch action {
        case .reselectBoard:
            let other = browser.sample.otherProjectIDs[0]
            await model.select(other)
            #expect(model.selectedBoardID == other)
            await model.select(browser.sample.selectedProjectID)
            #expect(model.selectedBoardID == browser.sample.selectedProjectID)
            allowedSelected = [1_000]
            allowedOther = [try #require(try await store.currentRevisionSummary(projectID: other)).id]

        case .showPast:
            try await browser.showPast(400)
            allowedSelected = [400]

        case .compareWithCurrent:
            try await browser.showPast(400)
            await model.compareWithCurrent()
            #expect(model.isComparing)
            #expect(model.comparison.diff != nil)
            allowedSelected = [400, 1_000]

        case .compareTwoRecords:
            try await browser.showPast(200)
            await model.compareRecord(.revision(try browser.revisionID(800)))
            #expect(model.isComparing)
            #expect(model.comparison.before == .revision(try browser.revisionID(200)))
            #expect(model.comparison.after == .revision(try browser.revisionID(800)))
            allowedSelected = [200, 800]

        case .restore:
            try await browser.showPast(400)
            model.beginRestore()
            await model.confirmRestore()
            let current = try #require(try await store.currentRevisionSummary(projectID: browser.sample.selectedProjectID))
            #expect(current.sequence == 1_001)
            #expect(current.cause == .restored(from: try browser.revisionID(400)))
            allowedSelected = [400, 1_000, 1_001]

        case .duplicate:
            try await browser.showPast(400)
            model.beginDuplicate()
            await model.confirmDuplicate()
            let created = try #require(model.selectedBoardID)
            #expect(created != browser.sample.selectedProjectID)
            #expect(model.activeBoards.count + model.archivedBoards.count == 11)
            allowedSelected = [400]
            allowedOther = [try #require(try await store.currentRevisionSummary(projectID: created)).id]

        case .renameNode:
            guard case let .loaded(snapshot) = model.current else { return }
            await model.selectNode(try #require(snapshot.nodes.first).id)
            model.beginRenameNode()
            model.nodeForm?.name = "바꾼 이름"
            await model.confirmNodeForm()
            let current = try #require(try await store.currentRevisionSummary(projectID: browser.sample.selectedProjectID))
            #expect(current.sequence == 1_001)
            #expect(current.cause == .edited(.renameNode))
            allowedSelected = [1_000, 1_001]

        case .selectCheckpoint:
            await model.toggleHistory()
            let revision600 = try browser.revisionID(600)
            let checkpoint = try #require(model.history.checkpoints.first { $0.revisionID == revision600 })
            await model.history.select(.checkpoint(checkpoint.id))
            #expect(model.history.selectedCheckpoint?.id == checkpoint.id)
            #expect(model.history.selectedRevisionID == revision600)
            allowedSelected = [600]

        case .lookUpDate:
            await model.toggleHistory()
            await model.history.lookUp(browser.recordedAt(300).addingTimeInterval(20))
            #expect(model.history.selectedRevisionID == (try browser.revisionID(300)))
            allowedSelected = [300]
        }

        let selected = try await browser.selectedSequences()
        let other = try await browser.otherDecoded()
        #expect(selected.isSubset(of: allowedSelected), "선택 프로젝트에서 디코딩된 순번 \(selected.sorted())")
        #expect(other.isSubset(of: allowedOther), "다른 프로젝트에서 디코딩된 revision \(other.count)개")
        // 동작이 실제로 그 구성을 읽었다.
        #expect(!selected.isEmpty)
    }

    @Test("[W26-launch-decodes-last-opened-only] 앱을 시작해 Board 목록이 보일 때 디코딩되는 것은 마지막으로 연 프로젝트의 현재 revision뿐이다", arguments: [true, false])
    func launchDecodesLastOpenedOnly(lastBoardSelected: Bool) async throws {
        let browser = try await SampleBrowser.started(lastBoardSelected: lastBoardSelected)
        defer { browser.cleanUp() }

        #expect(browser.model.activeBoards.count + browser.model.archivedBoards.count == 10)
        let selected = try await browser.selectedSequences()
        #expect(try await browser.otherDecoded().isEmpty)
        if lastBoardSelected {
            #expect(selected == [1_000])
        } else {
            #expect(browser.decoded.isEmpty)
            #expect(browser.model.selectedBoardID == nil)
        }
    }

    @Test("관찰 지점 없이 연 저장소의 읽기 결과가 같다")
    func observationDoesNotChangeReads() async throws {
        let sample = try await SampleStore.clone()
        defer { try? FileManager.default.removeItem(at: sample.directory) }
        let log = DecodeLog()
        let id = try #require(sample.revisionIDs[400])
        let observed = try await ProjectStore(
            container: try StoreOpener.open(at: sample.storeURL), onSnapshotDecode: { log.recordDecode($0) }
        ).snapshot(revisionID: id)
        let plain = try await ProjectStore(container: try StoreOpener.open(at: sample.storeURL)).snapshot(revisionID: id)
        #expect(observed == plain)
        #expect(observed.nodes == plain.nodes)
        #expect(log.decoded == [id])
    }
}
