import Foundation

/// 화면에 무엇이 보이는지를 값 몇 개로 줄인 것(W26). 바뀐 지점마다 표시 이벤트를 낸다. 구성 내용은 담지 않는다.
struct ScreenMarks: Equatable, Sendable {
    var boardCount = 0
    /// 현재 구성을 읽거나 바꿔 화면에 올린 횟수.
    var currentGeneration = 0
    var showsIcons = false
    var historyRowCount = 0
    /// 과거 구성을 보는 중이면 그 revision.
    var pastRevisionID: UUID?
    var isComparing = false

    static func events(from old: ScreenMarks, to new: ScreenMarks) -> [AppSignpost.Event] {
        var events: [AppSignpost.Event] = []
        if old.boardCount == 0, new.boardCount > 0 { events.append(.boardListShown) }
        if new.pastRevisionID == nil, new.currentGeneration > 0,
           new.currentGeneration != old.currentGeneration || old.pastRevisionID != nil {
            events.append(.currentConfigurationShown)
        }
        if !old.showsIcons, new.showsIcons { events.append(.iconViewShown) }
        if old.historyRowCount == 0, new.historyRowCount > 0 { events.append(.historyShown) }
        if let past = new.pastRevisionID, past != old.pastRevisionID { events.append(.pastConfigurationShown) }
        if !old.isComparing, new.isComparing { events.append(.comparisonShown) }
        return events
    }
}
