import Testing
@testable import Fianchetto

@Suite("표시 지점을 내는 때 (W26)")
struct SignpostSettleTests {
    private func ms(_ value: UInt64) -> UInt64 { value * 1_000_000 }

    @Test("주 루프가 처음 쉬려 할 때 표시를 낸다")
    func firstCandidate() {
        var settle = SignpostSettle()
        #expect(settle.isSettled)
        #expect(settle.aboutToWait(at: ms(5)).isEmpty)
        settle.add([.currentConfigurationShown])
        #expect(!settle.isSettled)
        #expect(settle.aboutToWait(at: ms(10)) == [.currentConfigurationShown])
    }

    @Test("표시를 낸 뒤에 긴 화면 갱신이 이어지면 그 갱신이 끝난 때 다시 낸다")
    func heavyTurnAfterCandidate() {
        var settle = SignpostSettle()
        settle.add([.boardListShown, .currentConfigurationShown])
        #expect(settle.aboutToWait(at: ms(10)) == [.boardListShown, .currentConfigurationShown])
        // 곧바로 깨어나 600 ms 동안 그린다.
        settle.woke(at: ms(10))
        #expect(settle.aboutToWait(at: ms(610)) == [.boardListShown, .currentConfigurationShown])
        #expect(!settle.isSettled)
    }

    @Test("짧은 처리만 이어지면 다시 내지 않고, 조용한 시간이 지나면 끝낸다")
    func lightTurnsSettle() {
        var settle = SignpostSettle()
        settle.add([.comparisonShown])
        #expect(settle.aboutToWait(at: ms(10)) == [.comparisonShown])
        settle.woke(at: ms(20))
        #expect(settle.aboutToWait(at: ms(21)).isEmpty)
        settle.woke(at: ms(60))
        #expect(settle.aboutToWait(at: ms(109)).isEmpty)
        #expect(!settle.isSettled)
        settle.woke(at: ms(109))
        #expect(settle.aboutToWait(at: ms(110)).isEmpty)
        #expect(settle.isSettled)
        // 끝난 뒤의 긴 처리는 이 표시와 상관이 없다.
        settle.woke(at: ms(200))
        #expect(settle.aboutToWait(at: ms(900)).isEmpty)
    }

    @Test("경계: 처리 시간이 기준과 같으면 긴 갱신으로 본다")
    func heavyBoundary() {
        var settle = SignpostSettle()
        settle.add([.historyShown])
        _ = settle.aboutToWait(at: 0)
        settle.woke(at: ms(1))
        #expect(settle.aboutToWait(at: ms(1) + SignpostSettle.heavyTurnNs - 1).isEmpty)
        settle.woke(at: ms(60))
        #expect(settle.aboutToWait(at: ms(60) + SignpostSettle.heavyTurnNs) == [.historyShown])
    }

    @Test("기다리는 중에 더해진 표시는 합쳐서 내고 같은 표시는 한 번만 낸다")
    func addWhilePending() {
        var settle = SignpostSettle()
        settle.add([.currentConfigurationShown])
        settle.add([.currentConfigurationShown, .iconViewShown])
        settle.add([])
        #expect(settle.aboutToWait(at: ms(10)) == [.currentConfigurationShown, .iconViewShown])
    }
}
