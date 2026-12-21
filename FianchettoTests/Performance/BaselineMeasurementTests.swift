import Foundation
import Testing
@testable import Fianchetto

@Suite("저장소에 남긴 기준 측정 결과 (W26)")
struct BaselineMeasurementTests {
    private func baseline() throws -> BaselineResult {
        try JSONDecoder.measurement.decode(BaselineResult.self, from: Data(BaselineMeasurement.json.utf8))
    }

    private func keys(_ value: Any) -> [String] {
        if let object = value as? [String: Any] { return object.keys + object.values.flatMap(keys) }
        if let array = value as? [Any] { return array.flatMap(keys) }
        return []
    }

    @Test("[W26-baseline-metrics-complete] 기준 측정 결과는 정해진 수치를 모두 값으로 가진 완료 상태다", .tags(.A17))
    func metricsComplete() throws {
        let result = try baseline()
        #expect(result.status == .complete)
        #expect(result.missing.isEmpty)
        try result.validateAsBaseline()
        for name in BaselineResult.metricNames {
            let metric = try #require(result.metrics.first { $0.name == name }, "\(name)")
            #expect(!metric.values.isEmpty, "\(name)")
            #expect(metric.values.allSatisfy { !$0.unit.isEmpty && $0.value >= 0 }, "\(name)")
            #expect(metric.notMeasuredReason == nil, "\(name)")
        }
        #expect(result.metrics.first { $0.name == "과거 구성 표시 시간" }?.values.compactMap(\.subject) == ["순번 1", "순번 500", "순번 999"])
        #expect(result.metrics.first { $0.name == "비교 시간" }?.values.compactMap(\.subject) == ["순번 1과 현재", "순번 999와 현재"])
        #expect(result.metrics.first { $0.name == "revision 저장 지연" }?.values.allSatisfy { ($0.count ?? 0) >= 5 } == true)
        let attachment = try #require(result.metrics.first { $0.name == "첨부 크기" }?.values.first)
        #expect(attachment.value > 0 || attachment.note == "첨부 없음")

        // 추정값이나 목표 수치를 담는 칸이 없다.
        let json = try JSONSerialization.jsonObject(with: Data(BaselineMeasurement.json.utf8))
        let forbidden = ["threshold", "target", "goal", "limit", "budget", "estimate", "목표", "추정"]
        #expect(keys(json).filter { key in forbidden.contains { key.lowercased().contains($0) } }.isEmpty)
    }

    @Test("[W26-baseline-release-and-scale] 기준 측정 결과는 Release 빌드와 기준 규모의 검증 데이터로 잰 것이다", .tags(.A17))
    func releaseAndScale() throws {
        let result = try baseline()
        #expect(result.conditions.buildConfiguration == "Release")
        #expect(!result.conditions.notBaseline)
        #expect(result.conditions.bundleIdentifier != "io.github.u-nae.Fianchetto")
        #expect(result.conditions.bundleIdentifier == "io.github.u-nae.Fianchetto.perf")
        #expect(result.appBuild.buildConfiguration == "Release")
        #expect(result.appBuild.bundleIdentifier == "io.github.u-nae.Fianchetto.perf")
        #expect(result.conditions.scale == SampleData.Scale(projects: 10, nodes: 500, groups: 50, revisions: 1_000))
        #expect(result.conditions.seed == SampleData.defaultSeed)
        // 자동 측정의 빌드 설정이 함께 남는다.
        #expect(result.conditions.testabilityEnabled)
        #expect(!result.conditions.hardenedRuntimeEnabled)
        #expect(!result.conditions.osVersion.isEmpty && !result.conditions.deviceModel.isEmpty)
        #expect(result.measuredOn.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil)
        #expect(!result.tools.isEmpty && result.tools.allSatisfy { !$0.isEmpty })
    }

    @Test("[W26-baseline-environment-label] 기준 측정 결과는 개발 기기에서 잰 수치이고 최소 OS 수치로 표시하지 않는다")
    func environmentLabel() throws {
        let result = try baseline()
        #expect(result.environment.kind == "개발 기기 실기")
        #expect(result.environment.notMinimumOS)
        #expect(!result.environment.osVersion.hasPrefix("26."))
        #expect(!result.environment.deviceModel.isEmpty)
    }

    @Test("[W26-baseline-screen-check] 기준 측정 결과에는 화면 확인 조작이 모두 수행되어 있다", .tags(.A17))
    func screenCheck() throws {
        let result = try baseline()
        #expect(result.screenCheck.map(\.name) == BaselineResult.screenSteps.map(\.name))
        for (step, expected) in zip(result.screenCheck, BaselineResult.screenSteps) {
            #expect(step.performed, "\(step.name)")
            let unresponsive = try #require(step.longestUnresponsiveMs, "\(step.name)")
            #expect(unresponsive >= 0)
            if step.belowDetectionFloor == true {
                #expect(unresponsive == result.unresponsiveDetectionFloorMs)
            }
            if expected.recordsInterval {
                #expect((step.intervalMs ?? -1) >= 0, "\(step.name)")
            }
        }
        #expect(result.unresponsiveDetectionFloorMs > 0)
    }

    @Test("[W26-baseline-no-sample-content] 기준 측정 결과에는 검증 데이터의 내용이 나오지 않는다")
    func noSampleContent() {
        #expect(SampleContent.leaks(in: BaselineMeasurement.json, seed: SampleData.defaultSeed).isEmpty)
        #expect(!BaselineMeasurement.json.contains("/Users/"))
    }
}
