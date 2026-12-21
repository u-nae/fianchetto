import Foundation
import Testing
@testable import Fianchetto

@Suite("앱 기반 (W01)")
struct AppFoundationTests {
    @Test("[F-W01-1] 앱 번들의 개발 언어는 한국어다")
    func bundleDevelopmentLanguageIsKorean() {
        #expect(Bundle.main.developmentLocalization == "ko")
    }

    @Test("[F-W01-1] 로그 서브시스템은 앱 bundle identifier이다")
    func logSubsystemIsBundleIdentifier() {
        #expect(AppLog.subsystem == Bundle.main.bundleIdentifier)
    }

    @Test("[F-W01-1] 로그 카테고리 이름은 비어 있지 않고 서로 다르다")
    func logCategoriesAreDistinct() {
        let names = AppLog.Category.allCases.map(\.rawValue)
        #expect(!names.isEmpty)
        #expect(names.allSatisfy { !$0.isEmpty })
        #expect(Set(names).count == names.count)
    }

    // MARK: 시작 방식 (W26)

    /// 저장소를 여는 시작 방식이면 그 위치(구하지 못했으면 nil)를 담아 돌려준다.
    private func openedStore(_ mode: AppComposition.LaunchMode) -> [URL?] {
        if case let .app(storeURL, _) = mode { return [storeURL] }
        return []
    }

    @MainActor
    @Test("[W26-test-host-opens-no-store] 테스트 실행을 품고 시작한 앱은 빌드 구성과 관계없이 기본 저장소를 열지 않는다", arguments: [true, false])
    func testHostOpensNoStore(isDebugBuild: Bool) {
        let mode = AppComposition.launchMode(environment: ["XCTestConfigurationFilePath": "/x"], isDebugBuild: isDebugBuild)
        #expect(openedStore(mode).isEmpty)
    }

    @MainActor
    @Test("Release 빌드는 테스트 환경이 아니면 기본 저장 위치를 연다")
    func releaseOpensDefaultStore() throws {
        let expected = try StoreOpener.defaultStoreURL()
        #expect(openedStore(AppComposition.launchMode(environment: [:], isDebugBuild: false)) == [expected])
    }

    @MainActor
    @Test("Release 빌드는 UI 테스트용 환경 값을 무시한다")
    func releaseIgnoresUITestEnvironment() throws {
        let expected = try StoreOpener.defaultStoreURL()
        let mode = AppComposition.launchMode(environment: ["FIANCHETTO_UI_TEST_ID": "abc"], isDebugBuild: false)
        #expect(openedStore(mode) == [expected])
    }

    @MainActor
    @Test("Debug 빌드의 UI 테스트 환경은 전용 저장소를 쓴다")
    func debugUITestEnvironmentUsesOwnStore() throws {
        let mode = AppComposition.launchMode(environment: ["FIANCHETTO_UI_TEST_ID": "abc"], isDebugBuild: true)
        let url = try #require(openedStore(mode).first ?? nil)
        #expect(url.pathComponents.suffix(2) == ["abc", "Fianchetto.store"])
        #expect(url != (try? StoreOpener.defaultStoreURL()))
    }
}
