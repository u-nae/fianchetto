import Foundation
import Testing
@testable import Fianchetto

extension BaselineResult {
    /// 완료 상태의 견본. 값은 검사기 동작을 보려고 넣은 임의의 수다.
    static var sampleComplete: BaselineResult {
        func timing(_ subject: String?) -> Metric.Value {
            .init(subject: subject, value: 12.5, unit: "ms", maxValue: 20, count: 10, note: nil)
        }
        return BaselineResult(
            conditions: .init(
                scale: SampleData.Scale(), seed: 26, buildConfiguration: "Release", notBaseline: false,
                bundleIdentifier: "io.github.u-nae.Fianchetto.perf", testabilityEnabled: true,
                hardenedRuntimeEnabled: false, osVersion: "27.0.0", deviceModel: "Mac16,1", measuredAt: Date(timeIntervalSinceReferenceDate: 820_000_000)
            ),
            appBuild: .init(buildConfiguration: "Release", bundleIdentifier: "io.github.u-nae.Fianchetto.perf"),
            environment: .init(kind: "개발 기기 실기", osVersion: "27.0.0", deviceModel: "Mac16,1", notMinimumOS: true),
            tools: ["xctrace"], unresponsiveDetectionFloorMs: 250, measuredOn: "2026-12-21",
            metrics: [
                .init(name: "시작 시간", values: [.init(subject: nil, value: 300, unit: "ms", maxValue: 400, count: 5, note: nil)]),
                .init(name: "유휴 CPU", values: [.init(subject: nil, value: 0.1, unit: "%", maxValue: nil, count: 60, note: nil)]),
                .init(name: "유휴 메모리", values: [.init(subject: nil, value: 80, unit: "MB", maxValue: nil, count: nil, note: nil)]),
                .init(name: "revision 저장 지연", values: [timing("항목 이름 변경")]),
                .init(name: "과거 구성 표시 시간", values: [timing("순번 1"), timing("순번 500"), timing("순번 999")]),
                .init(name: "비교 시간", values: [timing("순번 1과 현재"), timing("순번 999와 현재")]),
                .init(name: "DB 크기", values: [.init(subject: nil, value: 4_096, unit: "bytes", maxValue: nil, count: nil, note: nil)]),
                .init(name: "첨부 크기", values: [.init(subject: nil, value: 0, unit: "bytes", maxValue: nil, count: nil, note: "첨부 없음")]),
            ],
            screenCheck: BaselineResult.screenSteps.map { step in
                .init(
                    name: step.name, performed: true, notPerformedReason: nil, longestUnresponsiveMs: 30,
                    belowDetectionFloor: false, intervalMs: step.recordsInterval ? 120 : nil
                )
            }
        )
    }
}

@Suite("기준 측정 결과 검사 (W26)")
struct BaselineResultTests {
    enum Gap: String, CaseIterable, Sendable, CustomTestStringConvertible {
        case metricNotMeasured, metricAbsent, stepNotPerformed, stepAbsent
        var testDescription: String { rawValue }
    }

    @Test("[W26-baseline-incomplete-rejected] 미측정이나 미수행이 남은 측정 결과는 미완료이고 기준으로 받지 않는다", arguments: Gap.allCases)
    func incompleteRejected(gap: Gap) throws {
        var result = BaselineResult.sampleComplete
        let name: String
        switch gap {
        case .metricNotMeasured:
            name = "유휴 CPU"
            let index = try #require(result.metrics.firstIndex { $0.name == name })
            result.metrics[index] = .init(name: name, values: [], notMeasuredReason: "도구 오류")
        case .metricAbsent:
            name = "비교 시간"
            result.metrics.removeAll { $0.name == name }
        case .stepNotPerformed:
            name = "아이콘 보기로 바꿔 끝까지 스크롤"
            let index = try #require(result.screenCheck.firstIndex { $0.name == name })
            result.screenCheck[index] = .init(
                name: name, performed: false, notPerformedReason: "시간 부족", longestUnresponsiveMs: nil,
                belowDetectionFloor: nil, intervalMs: nil
            )
        case .stepAbsent:
            name = "과거 구성으로 복원해 현재 구성이 보일 때까지"
            result.screenCheck.removeAll { $0.name == name }
        }

        #expect(result.status == .incomplete)
        #expect(result.status.rawValue == "미완료")
        #expect(result.missing == [name])
        #expect(throws: BaselineError.incomplete(missing: [name])) { try result.validateAsBaseline() }
    }

    @Test("[W26-baseline-incomplete-rejected] 모든 수치와 조작이 값으로 있으면 완료다")
    func completeAccepted() throws {
        let result = BaselineResult.sampleComplete
        #expect(result.status == .complete)
        #expect(result.status.rawValue == "완료")
        #expect(result.missing.isEmpty)
        try result.validateAsBaseline()
        #expect(BaselineResult.metricNames == [
            "시작 시간", "유휴 CPU", "유휴 메모리", "revision 저장 지연", "과거 구성 표시 시간", "비교 시간", "DB 크기", "첨부 크기",
        ])
        #expect(BaselineResult.screenSteps.map(\.name) == [
            "앱을 실행해 Board 목록이 보일 때까지", "선택 프로젝트를 열어 현재 구성이 보일 때까지",
            "500개 구성의 트리를 모두 펼치고 끝까지 스크롤", "아이콘 보기로 바꿔 끝까지 스크롤", "이력 목록을 열고 끝까지 스크롤",
            "과거 구성 하나를 골라 보일 때까지", "과거 구성과 현재의 비교가 보일 때까지", "과거 구성으로 복원해 현재 구성이 보일 때까지",
        ])
        #expect(BaselineResult.screenSteps.map(\.recordsInterval) == [true, true, false, false, false, true, true, true])
        let decoded = try JSONDecoder.measurement.decode(BaselineResult.self, from: JSONEncoder.measurement.encode(result))
        #expect(decoded == result)
    }

    @Test("[W26-baseline-incomplete-rejected] 조작의 무응답 시간이나 구간 시간이 비면 미완료다")
    func stepValuesRequired() {
        var noInterval = BaselineResult.sampleComplete
        noInterval.screenCheck[0].intervalMs = nil
        #expect(noInterval.missing == ["앱을 실행해 Board 목록이 보일 때까지"])

        var noUnresponsive = BaselineResult.sampleComplete
        noUnresponsive.screenCheck[2].longestUnresponsiveMs = nil
        #expect(noUnresponsive.missing == ["500개 구성의 트리를 모두 펼치고 끝까지 스크롤"])

        var noUnit = BaselineResult.sampleComplete
        noUnit.metrics[0].values[0].unit = ""
        #expect(noUnit.missing == ["시작 시간"])

        // 도구가 무응답을 보고하지 않은 조작은 감지 기준값을 상한으로 적는다. 값이 있으므로 완료다.
        var belowFloor = BaselineResult.sampleComplete
        belowFloor.screenCheck[3].longestUnresponsiveMs = belowFloor.unresponsiveDetectionFloorMs
        belowFloor.screenCheck[3].belowDetectionFloor = true
        #expect(belowFloor.status == .complete)
    }
}
