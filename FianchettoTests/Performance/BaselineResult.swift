import Foundation
@testable import Fianchetto

enum BaselineError: Error, Equatable {
    case incomplete(missing: [String])
}

/// 저장소에 남기는 기준 측정 결과(W26, 0042). 자동 측정 기록, 앱 수준 수치, 화면 확인을 합친 것이다.
/// 값과 측정 조건만 담는다. 합격 기준이나 목표 수치는 두지 않는다.
struct BaselineResult: Codable, Equatable, Sendable {
    /// 수치 항목 하나. 값이 하나도 없으면 미측정이다.
    struct Metric: Codable, Equatable, Sendable {
        struct Value: Codable, Equatable, Sendable {
            var subject: String?
            /// 시간 항목은 중앙값이다.
            var value: Double
            var unit: String
            var maxValue: Double?
            var count: Int?
            var note: String?
        }

        var name: String
        var values: [Value]
        var notMeasuredReason: String?
    }

    /// 화면 확인 조작 하나.
    struct ScreenStep: Codable, Equatable, Sendable {
        var name: String
        var performed: Bool
        var notPerformedReason: String?
        /// 그 조작 동안 가장 긴 주 스레드 무응답 시간.
        var longestUnresponsiveMs: Double?
        /// true면 도구가 무응답을 보고하지 않았고, 값은 도구의 감지 기준값(상한)이다.
        var belowDetectionFloor: Bool?
        var intervalMs: Double?
    }

    struct Environment: Codable, Equatable, Sendable {
        /// "개발 기기 실기".
        var kind: String
        var osVersion: String
        var deviceModel: String
        /// 이 수치는 최소 OS(macOS 26)에서 잰 것이 아니다.
        var notMinimumOS: Bool
    }

    /// 앱 수준 수치와 화면 확인에 쓴 앱.
    struct AppBuild: Codable, Equatable, Sendable {
        var buildConfiguration: String
        var bundleIdentifier: String
    }

    enum Status: String, Sendable {
        case complete = "완료"
        case incomplete = "미완료"
    }

    static let metricNames = [
        "시작 시간", "유휴 CPU", "유휴 메모리", MeasurementRecord.saveLatency, MeasurementRecord.pastConfiguration,
        MeasurementRecord.comparison, MeasurementRecord.databaseSize, MeasurementRecord.attachmentSize,
    ]

    static let screenSteps: [(name: String, recordsInterval: Bool)] = [
        ("앱을 실행해 Board 목록이 보일 때까지", true),
        ("선택 프로젝트를 열어 현재 구성이 보일 때까지", true),
        ("500개 구성의 트리를 모두 펼치고 끝까지 스크롤", false),
        ("아이콘 보기로 바꿔 끝까지 스크롤", false),
        ("이력 목록을 열고 끝까지 스크롤", false),
        ("과거 구성 하나를 골라 보일 때까지", true),
        ("과거 구성과 현재의 비교가 보일 때까지", true),
        ("과거 구성으로 복원해 현재 구성이 보일 때까지", true),
    ]

    /// 자동 측정의 조건.
    var conditions: MeasurementRecord.Conditions
    var appBuild: AppBuild
    var environment: Environment
    var tools: [String]
    /// 도구가 주 스레드 무응답으로 보고하기 시작하는 길이.
    var unresponsiveDetectionFloorMs: Double
    /// yyyy-MM-dd.
    var measuredOn: String
    var metrics: [Metric]
    var screenCheck: [ScreenStep]
    /// 화면 확인 중 어느 조작 구간에도 걸치지 않은 주 스레드 무응답(조작 사이의 동작)의 길이.
    var unresponsiveOutsideStepsMs: [Double]?

    /// 빠졌거나 값이 없는 수치 항목과 화면 확인 조작의 이름.
    var missing: [String] {
        let metricGaps = Self.metricNames.filter { name in
            guard let metric = metrics.first(where: { $0.name == name }) else { return true }
            return metric.values.isEmpty || metric.values.contains { $0.unit.isEmpty }
        }
        let stepGaps = Self.screenSteps.filter { step in
            guard let found = screenCheck.first(where: { $0.name == step.name }) else { return true }
            return !found.performed || found.longestUnresponsiveMs == nil || (step.recordsInterval && found.intervalMs == nil)
        }
        return metricGaps + stepGaps.map(\.name)
    }

    var status: Status { missing.isEmpty ? .complete : .incomplete }

    /// 미완료인 결과는 기준 측정 결과로 받지 않는다.
    func validateAsBaseline() throws(BaselineError) {
        let missing = self.missing
        guard missing.isEmpty else { throw .incomplete(missing: missing) }
    }
}
