import Foundation
import Testing
@testable import Fianchetto

@Suite("화면 표시 지점 (W26)")
@MainActor
struct ScreenMarksTests {
    @Test("화면 상태가 바뀐 지점마다 표시 이벤트 하나를 낸다")
    func eventsForChanges() {
        let id = fixedID(1), other = fixedID(2)
        let empty = ScreenMarks()
        #expect(ScreenMarks.events(from: empty, to: empty).isEmpty)
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(boardCount: 10)) == [.boardListShown])
        #expect(ScreenMarks.events(from: ScreenMarks(boardCount: 10), to: ScreenMarks(boardCount: 11)).isEmpty)
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(currentGeneration: 1)) == [.currentConfigurationShown])
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(showsIcons: true)) == [.iconViewShown])
        #expect(ScreenMarks.events(from: ScreenMarks(showsIcons: true), to: empty).isEmpty)
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(historyRowCount: 50)) == [.historyShown])
        #expect(ScreenMarks.events(from: ScreenMarks(historyRowCount: 50), to: ScreenMarks(historyRowCount: 100)).isEmpty)
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(pastRevisionID: id)) == [.pastConfigurationShown])
        #expect(ScreenMarks.events(from: ScreenMarks(pastRevisionID: id), to: ScreenMarks(pastRevisionID: other)) == [.pastConfigurationShown])
        #expect(ScreenMarks.events(from: empty, to: ScreenMarks(isComparing: true)) == [.comparisonShown])
        #expect(ScreenMarks.events(from: ScreenMarks(isComparing: true), to: empty).isEmpty)
    }

    @Test("과거 구성을 보는 동안 바뀐 현재 구성은 현재로 돌아올 때 표시한다")
    func currentShownWhenReturning() {
        let id = fixedID(1)
        let past = ScreenMarks(currentGeneration: 1, pastRevisionID: id)
        #expect(ScreenMarks.events(from: past, to: ScreenMarks(currentGeneration: 2, pastRevisionID: id)).isEmpty)
        #expect(ScreenMarks.events(from: ScreenMarks(currentGeneration: 2, pastRevisionID: id), to: ScreenMarks(currentGeneration: 2))
            == [.currentConfigurationShown])
    }

    @Test("표시 이벤트 이름은 고정 문자열이고 서로 다르다")
    func eventNames() {
        #expect(AppSignpost.Event.allCases.map(\.rawValue) == [
            "BoardListShown", "CurrentConfigurationShown", "IconViewShown", "HistoryShown", "PastConfigurationShown", "ComparisonShown",
            "BoardOpenRequested", "PastConfigurationRequested", "ComparisonRequested", "RestoreRequested",
            "IconViewRequested", "HistoryRequested",
        ])
        #expect(Set(AppSignpost.Event.allCases.map(\.rawValue)).count == AppSignpost.Event.allCases.count)
    }

    @Test("화면 모델의 표시 지점이 조회·복원을 따라 바뀐다")
    func modelMarks() async throws {
        let browser = try await SampleBrowser.started()
        defer { browser.cleanUp() }
        let model = browser.model
        let opened = model.screenMarks
        #expect(opened.boardCount == 10)
        #expect(opened.currentGeneration >= 1)
        #expect(opened.pastRevisionID == nil && !opened.isComparing && opened.historyRowCount == 0 && !opened.showsIcons)

        model.showIcons()
        #expect(model.screenMarks.showsIcons)
        try await browser.showPast(400)
        #expect(model.screenMarks.pastRevisionID == (try browser.revisionID(400)))
        #expect(model.screenMarks.historyRowCount > 0)
        await model.compareWithCurrent()
        #expect(model.screenMarks.isComparing)
        model.closeComparison()
        model.beginRestore()
        await model.confirmRestore()
        #expect(model.screenMarks.pastRevisionID == nil)
        #expect(model.screenMarks.currentGeneration > opened.currentGeneration)
    }
}
