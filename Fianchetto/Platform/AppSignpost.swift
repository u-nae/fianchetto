import Foundation
import OSLog

/// 화면이 보인 지점을 Instruments에 알리는 표시(W26, 0042). 이름은 고정 문자열이고 구성 내용은 싣지 않는다.
enum AppSignpost {
    enum Event: String, CaseIterable, Sendable {
        case boardListShown = "BoardListShown"
        case currentConfigurationShown = "CurrentConfigurationShown"
        case iconViewShown = "IconViewShown"
        case historyShown = "HistoryShown"
        case pastConfigurationShown = "PastConfigurationShown"
        case comparisonShown = "ComparisonShown"
        // 사용자가 동작을 시작한 지점. '보일 때까지'의 구간 시작으로 쓴다.
        case boardOpenRequested = "BoardOpenRequested"
        case pastConfigurationRequested = "PastConfigurationRequested"
        case comparisonRequested = "ComparisonRequested"
        case restoreRequested = "RestoreRequested"
    }

    static let category = "measure"
    private static let signposter = OSSignposter(subsystem: AppLog.subsystem, category: category)

    static func emit(_ event: Event) {
        switch event {
        case .boardListShown: signposter.emitEvent("BoardListShown")
        case .currentConfigurationShown: signposter.emitEvent("CurrentConfigurationShown")
        case .iconViewShown: signposter.emitEvent("IconViewShown")
        case .historyShown: signposter.emitEvent("HistoryShown")
        case .pastConfigurationShown: signposter.emitEvent("PastConfigurationShown")
        case .comparisonShown: signposter.emitEvent("ComparisonShown")
        case .boardOpenRequested: signposter.emitEvent("BoardOpenRequested")
        case .pastConfigurationRequested: signposter.emitEvent("PastConfigurationRequested")
        case .comparisonRequested: signposter.emitEvent("ComparisonRequested")
        case .restoreRequested: signposter.emitEvent("RestoreRequested")
        }
    }

    /// 화면 갱신(레이아웃과 그리기)이 끝나 주 루프가 쉬기 직전에 낸다.
    /// 상태가 바뀐 때가 아니라 그 상태가 그려진 뒤를 표시하려는 것이다. 순서 값을 가장 크게 두어 화면 갱신 뒤에 불린다.
    @MainActor
    static func emitAfterUpdate(_ events: [Event]) {
        guard !events.isEmpty else { return }
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, CFIndex.max) { _, _ in
            events.forEach(emit)
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }
}
