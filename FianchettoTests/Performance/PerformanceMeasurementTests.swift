import Foundation
import Security
import Testing
@testable import Fianchetto

/// 실제 자동 측정(W26, 0042). 환경 값 FIANCHETTO_MEASURE=1로 요청했을 때만 돈다(0031과 같은 방식).
/// 평소 검증에는 들어가지 않는다. scripts/measure.sh가 Release 구성과 측정 전용 번들 식별자로 실행한다.
@Suite("자동 측정 (W26)", .enabled(if: MeasurementRun.isRequested(ProcessInfo.processInfo.environment), "측정을 요청했을 때만 실행한다"), .serialized)
struct PerformanceMeasurementTests {
    /// 측정 기록을 두는 폴더(프로세스의 임시 폴더 안).
    static var output: URL {
        FileManager.default.temporaryDirectory.appending(path: "fianchetto-measure", directoryHint: .isDirectory)
    }

    private static var deviceModel: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buffer = [UInt8](repeating: 0, count: size)
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    }

    /// 이 프로세스가 hardened runtime으로 실행 중인지(서명 상태의 runtime 표시).
    private static var hardenedRuntimeEnabled: Bool {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return false }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return false }
        var information: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSDynamicInformation)
        guard SecCodeCopySigningInformation(staticCode, flags, &information) == errSecSuccess,
              let values = information as? [String: Any],
              let status = values[kSecCodeInfoFlags as String] as? UInt32 else { return false }
        return status & SecCodeSignatureFlags.runtime.rawValue != 0
    }

    @Test("[W26-measure-opt-in] 요청한 실행은 자동 측정 항목을 모두 기록한다")
    func measure() async throws {
        let live = LiveMeasurement(seed: SampleData.defaultSeed)
        let clock = ContinuousClock()
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let record = try await MeasurementRun.run(
            environment: ProcessInfo.processInfo.environment,
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "",
            isDebugBuild: AppComposition.isDebugBuild,
            // 테스트가 앱 내부 타입을 쓰므로 이 실행은 언제나 testability를 켠 빌드다.
            testabilityEnabled: true,
            hardenedRuntimeEnabled: Self.hardenedRuntimeEnabled,
            iterations: 10, seed: SampleData.defaultSeed, output: Self.output, now: Date(),
            osVersion: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            deviceModel: Self.deviceModel,
            elapsed: { body in try await clock.measure { try await body() } },
            operations: live.operations
        )
        await live.cleanUp()
        let written = try #require(record)
        #expect(written.missingAutomaticItems.isEmpty)
        #expect(FileManager.default.fileExists(atPath: Self.output.appending(path: MeasurementRun.recordFileName).path))

        // 앱 수준 측정이 같은 검증 데이터로 앱을 열 수 있도록 선택 프로젝트의 ID를 남긴다(구성 내용은 아니다).
        let selected = try #require(SampleData.plans(seed: SampleData.defaultSeed).first).project.id
        try Data(selected.uuidString.utf8).write(to: Self.output.appending(path: "selected-project-id.txt"), options: .atomic)
    }
}
