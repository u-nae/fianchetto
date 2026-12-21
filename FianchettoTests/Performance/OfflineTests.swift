import Foundation
import Security
import Testing
@testable import Fianchetto

@Suite("네트워크 없이 조회·비교·복원 (W26)")
@MainActor
struct OfflineTests {
    private func entitlement(_ key: String) throws -> Any? {
        let task = try #require(SecTaskCreateFromSelf(nil))
        return SecTaskCopyValueForEntitlement(task, key as CFString, nil)
    }

    private func expectNoNetworkEntitlement() throws {
        #expect(try entitlement("com.apple.security.network.client") == nil)
        #expect(try entitlement("com.apple.security.network.server") == nil)
        // 이 테스트가 앱과 같은 sandbox 안에서 돈다.
        #expect(try entitlement("com.apple.security.app-sandbox") as? Bool == true)
    }

    @Test("[W26-offline-no-network-entitlement] 앱은 네트워크 권한을 갖지 않는다", .tags(.A17))
    func noNetworkEntitlement() throws {
        try expectNoNetworkEntitlement()
    }

    @Test("[W26-offline-view-compare-restore] 네트워크 권한이 없는 앱에서 과거 구성 조회·비교·복원이 끝난다", .tags(.A17))
    func viewCompareRestore() async throws {
        try expectNoNetworkEntitlement()
        let browser = try await SampleBrowser.started()
        defer { browser.cleanUp() }
        let model = browser.model
        let store = try browser.store
        let projectID = browser.sample.selectedProjectID
        let before = try await store.revisionSummaries(projectID: projectID)
        #expect(before.count == 1_000)

        // 조회: 과거 구성은 읽기 전용이다.
        try await browser.showPast(400)
        let past = try #require(model.shownSnapshot)
        #expect(past == (try await store.snapshot(revisionID: try browser.revisionID(400))))
        await model.selectNode(try #require(past.nodes.first).id)
        model.beginRenameNode()
        #expect(model.nodeForm == nil)

        // 비교
        await model.compareWithCurrent()
        #expect(model.isComparing)
        #expect(model.comparison.rows.isEmpty == false)
        #expect(model.comparison.diff?.isEmpty == false)
        model.closeComparison()

        // 복원: 새 revision으로 기록되고 이전 기록은 그대로다.
        model.beginRestore()
        await model.confirmRestore()
        let after = try await store.revisionSummaries(projectID: projectID)
        #expect(after.count == 1_001)
        let newest = try #require(after.max { $0.sequence < $1.sequence })
        #expect(newest.sequence == 1_001)
        #expect(newest.cause == .restored(from: try browser.revisionID(400)))
        #expect(Set(after).subtracting([newest]) == Set(before))
        #expect(try await store.currentSnapshot(projectID: projectID) == past)
    }
}
