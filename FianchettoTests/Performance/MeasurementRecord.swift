import Foundation
import Synchronization
@testable import Fianchetto

/// 자동 측정 한 번의 기록(W26, 0042). 값과 측정 조건만 담고 합격 기준이나 목표 수치는 두지 않는다.
struct MeasurementRecord: Codable, Equatable, Sendable {
    /// 대상 하나를 반복해 잰 값(밀리초).
    struct Timing: Codable, Equatable, Sendable {
        var subject: String
        var medianMs: Double
        var maxMs: Double
        var count: Int
    }

    struct Conditions: Codable, Equatable, Sendable {
        var scale: SampleData.Scale
        var seed: UInt64
        /// "Release" 또는 "Debug".
        var buildConfiguration: String
        /// Release가 아닌 빌드에서 잰 값은 기준으로 쓰지 않는다("기준 아님").
        var notBaseline: Bool
        var bundleIdentifier: String
        /// 테스트가 앱 내부에 접근하도록 켠 빌드 설정(ENABLE_TESTABILITY).
        var testabilityEnabled: Bool
        /// 프로세스가 hardened runtime으로 실행됐는지. ad-hoc 서명으로 테스트 번들을 싣는 자동 측정에서는 꺼져 있다.
        var hardenedRuntimeEnabled: Bool
        var osVersion: String
        var deviceModel: String
        var measuredAt: Date
    }

    static let saveLatency = "revision 저장 지연"
    static let pastConfiguration = "과거 구성 표시 시간"
    static let comparison = "비교 시간"
    static let boardOpen = "Board 열기 시간"
    static let historyFirstPage = "이력 첫 묶음 시간"
    static let databaseSize = "DB 크기"
    static let attachmentSize = "첨부 크기"
    static let noAttachments = "첨부 없음"

    static let automaticItems = [
        saveLatency, pastConfiguration, comparison, boardOpen, historyFirstPage, databaseSize, attachmentSize,
    ]
    static let timedItems = [saveLatency, pastConfiguration, comparison, boardOpen, historyFirstPage]

    var conditions: Conditions
    /// 항목 이름마다 대상별 값.
    var timings: [String: [Timing]] = [:]
    /// 저장 지연을 재기 전(첫 편집 전)의 revision 수.
    var revisionCountBeforeSaveLatency: Int?
    var databaseBytes: Int?
    var attachmentBytes: Int?
    var attachmentNote: String?

    /// 자동 측정 항목 가운데 값이 없는 것.
    var missingAutomaticItems: [String] {
        Self.automaticItems.filter { item in
            switch item {
            case Self.databaseSize: databaseBytes == nil
            case Self.attachmentSize: attachmentBytes == nil
            case Self.saveLatency: (timings[item] ?? []).isEmpty || revisionCountBeforeSaveLatency == nil
            default: (timings[item] ?? []).isEmpty
            }
        }
    }
}

extension JSONEncoder {
    /// 측정 기록과 기준 측정 결과의 글자 형식(키 정렬, ISO 8601 시각).
    static var measurement: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var measurement: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// 검증 데이터가 만든 이름, 경로, 메모. 측정 기록과 기준 측정 결과에 나오면 안 되는 글자다.
enum SampleContent {
    private static let cache = Mutex<[UInt64: [String]]>([:])

    static func strings(seed: UInt64) -> [String] {
        cache.withLock { cache in
            if let cached = cache[seed] { return cached }
            var found: Set<String> = [SampleData.pathRoot, "example.com/sample"]
            for plan in SampleData.plans(seed: seed) {
                found.insert(plan.boardName)
                for checkpoint in plan.checkpoints {
                    found.formUnion([checkpoint.title, checkpoint.progressNote, checkpoint.nextSteps])
                }
                for revision in plan.revisions {
                    guard let snapshot = try? SnapshotCodec.decode(revision.snapshotData) else { continue }
                    found.formUnion(snapshot.nodes.map(\.displayName))
                }
            }
            let strings = found.sorted()
            cache[seed] = strings
            return strings
        }
    }

    /// text 안에 나온 검증 데이터의 글자.
    static func leaks(in text: String, seed: UInt64) -> [String] {
        strings(seed: seed).filter { text.contains($0) }
    }
}
