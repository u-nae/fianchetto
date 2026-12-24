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
        case iconViewRequested = "IconViewRequested"
        case historyRequested = "HistoryRequested"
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
        case .iconViewRequested: signposter.emitEvent("IconViewRequested")
        case .historyRequested: signposter.emitEvent("HistoryRequested")
        }
    }

    @MainActor private static var settle = SignpostSettle()
    @MainActor private static var observer: CFRunLoopObserver?

    /// 그 상태가 그려진 뒤를 표시한다. 상태가 바뀐 때가 아니다.
    /// 주 루프가 쉬려 할 때 한 번 내고, 그 뒤에 긴 화면 갱신이 이어지면 그 갱신이 끝난 때 같은 이름으로 다시 낸다.
    /// 기록을 읽는 쪽은 이어서 나온 같은 이름 가운데 마지막 것을 쓴다(SignpostSettle).
    @MainActor
    static func emitAfterUpdate(_ events: [Event]) {
        guard !events.isEmpty else { return }
        settle.add(events)
        guard observer == nil else { return }
        let activities = CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.afterWaiting.rawValue
        // 순서 값을 가장 크게 두어 같은 차례의 화면 갱신보다 뒤에 불린다.
        let created = CFRunLoopObserverCreateWithHandler(nil, activities, true, CFIndex.max) { _, activity in
            MainActor.assumeIsolated { turn(activity) }
        }
        observer = created
        CFRunLoopAddObserver(CFRunLoopGetMain(), created, .commonModes)
        CFRunLoopWakeUp(CFRunLoopGetMain())
    }

    @MainActor
    private static func turn(_ activity: CFRunLoopActivity) {
        let now = DispatchTime.now().uptimeNanoseconds
        if activity == .afterWaiting {
            settle.woke(at: now)
            return
        }
        settle.aboutToWait(at: now).forEach(emit)
        if settle.isSettled, let installed = observer {
            CFRunLoopObserverInvalidate(installed)
            observer = nil
        }
    }
}

/// 표시를 언제 낼지 정한다. 시각은 밖에서 받는다(단조 증가하는 ns).
/// 표시를 한 번 낸 뒤에도 주 루프의 한 차례가 heavyTurnNs 이상 걸리면 화면 갱신이 이어진 것으로 보고 다시 낸다.
/// 마지막으로 낸 뒤 quietNs 동안 그런 차례가 없으면 끝낸다.
struct SignpostSettle {
    static let heavyTurnNs: UInt64 = 50_000_000
    static let quietNs: UInt64 = 100_000_000

    private var pending: [AppSignpost.Event] = []
    private var lastEmittedAt: UInt64?
    private var wokeAt: UInt64?

    var isSettled: Bool { pending.isEmpty }

    mutating func add(_ events: [AppSignpost.Event]) {
        let added = events.filter { !pending.contains($0) }
        guard !added.isEmpty else { return }
        pending += added
        lastEmittedAt = nil
    }

    mutating func woke(at now: UInt64) {
        wokeAt = now
    }

    /// 주 루프가 쉬기 직전에 부른다. 지금 낼 표시를 돌려준다.
    mutating func aboutToWait(at now: UInt64) -> [AppSignpost.Event] {
        guard !pending.isEmpty else { return [] }
        let worked = wokeAt.map { now >= $0 ? now - $0 : 0 } ?? 0
        guard let last = lastEmittedAt, worked < Self.heavyTurnNs else {
            lastEmittedAt = now
            return pending
        }
        if now >= last, now - last >= Self.quietNs {
            pending = []
            lastEmittedAt = nil
        }
        return []
    }
}
