import Foundation
import Testing
@testable import Fianchetto

/// 가져온 Board의 참조에는 접근 정보가 없다(0039, 0040). 그 참조의 상태 확인과 '다시 선택…' 채우기.
@Suite("접근 정보가 없는 참조: 상태와 채우기 (W25)")
struct EmptyAccessReferenceTests {
    struct Fixture {
        let harness: ServiceHarness
        let targets: URL
        let plan: BoardImportPlan
        /// 실제로 있는 폴더. R1이던 참조의 마지막 확인 경로이기도 하다.
        let api: URL
        var project: UUID { plan.project.id }
        var replacement: TargetReplacementService {
            TargetReplacementService(bookmarks: BookmarkAdapter(system: harness.bookmarks), configuration: harness.service)
        }
        var links: LinkStatusService { LinkStatusService(store: harness.store, bookmarks: BookmarkAdapter(system: harness.bookmarks)) }

        /// 그 순번 구성의 "backend".
        func backend(_ sequence: Int) throws -> ConfigurationNode {
            let snapshot = try SnapshotCodec.decode(plan.revisions[sequence - 1].snapshotData)
            return try #require(snapshot.node(named: "backend"))
        }

        func reference(_ node: ConfigurationNode) async throws -> ResourceReferenceRecord {
            let id = try #require(node.referenceID)
            return try #require(try await harness.store.reference(id))
        }

        func revisionCount() async throws -> Int { try await harness.store.revisionSummaries(projectID: project).count }
    }

    /// Background의 묶음을 가져온 저장소. 참조 R1의 마지막 확인 경로에는 실제 폴더가 있다.
    private func fixture(_ directory: URL) async throws -> Fixture {
        let harness = try ServiceHarness(directory: directory.appending(path: "store"))
        let targets = directory.appending(path: "here")
        let api = try TargetFiles.folder(targets, "api")
        let plan = try ImportStoreHarness.plan { fixture in
            fixture.references[0]["lastResolvedPath"] = api.standardizedFileURL.path
            fixture.checkpoints = []
        }
        try await harness.store.importProject(plan, attachmentFileNames: [:])
        return Fixture(harness: harness, targets: targets, plan: plan, api: api)
    }

    @Test("[W25-empty-access-status-ignores-disk] 접근 정보가 없는 참조는 대상이 경로에 실제로 있어도 '권한 필요'이고 해석을 시도하지 않는다")
    func statusIgnoresDisk() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            #expect(await f.links.check(projectID: f.project, nodeID: node.id) == .accessRequired)
            #expect(await f.links.status(of: try f.backend(4)) == .accessRequired)
            #expect(await f.links.location(of: node) == .unresolved(.accessRequired))
            #expect(f.harness.bookmarks.scopedResolutions.isEmpty)
            #expect(try await f.reference(node).bookmarkData.isEmpty)
        }
    }

    @Test("[W25-reselect-fills-access-without-revision] 접근 정보가 없는 Bishop의 다시 선택은 새 revision 없이 같은 참조에 접근 정보와 마지막 확인 경로를 채운다",
          .tags(.A15))
    func fills() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            let before = try await f.reference(node)
            // 원래와 다른 위치의 폴더를 골라도 확인 창 없이 채운다(같은 대상인지 견줄 것이 없다).
            let chosen = try TargetFiles.folder(f.targets, "other-api")

            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: chosen) == .recovered)
            #expect(try await f.revisionCount() == 6)
            let after = try await f.reference(node)
            #expect(after.id == before.id)
            #expect(!after.bookmarkData.isEmpty)
            #expect(after.lastResolvedPath == chosen.standardizedFileURL.path)
            #expect(after.initialPath == "/dev/api")
            let current = try await f.harness.store.currentSnapshot(projectID: f.project)
            #expect(current.node(node.id) == node)
            #expect(await f.links.check(projectID: f.project, nodeID: node.id) == .healthy)
        }
    }

    @Test("[W25-fill-applies-to-past] 채운 접근 정보는 같은 참조를 쓰는 과거 구성에서도 쓰이고 다른 참조는 여전히 '권한 필요'다")
    func appliesToPast() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: f.api) == .recovered)
            for sequence in [2, 3, 5] {
                #expect(await f.links.status(of: try f.backend(sequence)) == .healthy, "순번 \(sequence)")
            }
            #expect(await f.links.status(of: try f.backend(4)) == .accessRequired)
        }
    }

    @Test("[W25-fill-applies-to-past] 과거 구성에만 남은 참조도 과거 항목의 다시 선택으로 채우고 revision은 그대로다")
    func fillsPastOnlyReference() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let past = try f.backend(4)
            let chosen = try TargetFiles.folder(f.targets, "api-v2")
            #expect(try await f.replacement.reselectPast(node: past, newURL: chosen) == .recovered)
            #expect(try await f.revisionCount() == 6)
            #expect(try await f.reference(past).lastResolvedPath == chosen.standardizedFileURL.path)
            #expect(await f.links.status(of: past) == .healthy)
            #expect(await f.links.status(of: try f.backend(6)) == .accessRequired)
        }
    }

    @Test("[W25-fill-on-archived] 보관한 Board에서도 접근 정보가 없는 참조는 다시 선택으로 채운다")
    func fillsOnArchived() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            _ = try await f.harness.lifecycle.setArchived(f.project, true)
            let node = try f.backend(6)
            let chosen = try TargetFiles.folder(f.targets, "other-api")
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: chosen) == .recovered)
            #expect(try await f.reference(node).bookmarkData.isEmpty == false)
            #expect(try await f.revisionCount() == 6)
            #expect(try await f.harness.store.project(f.project)?.archivedAt != nil)
        }
    }

    @Test("[W25-fill-rejects-unusable-target] 종류가 다른 대상과 접근 정보를 만들 수 없는 대상으로는 채우지 않는다")
    func rejectsUnusable() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            let file = try TargetFiles.file(f.targets, "readme.md")
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: file)
                == .rejected(.commit(.edit(.targetKindMismatch))))
            let locked = try TargetFiles.folder(f.targets, "locked")
            f.harness.bookmarks.fail(["locked"])
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: locked) == .rejected(.unreachableTarget))
            #expect(try await f.replacement.reselectPast(node: try f.backend(4), newURL: file)
                == .rejected(.commit(.edit(.targetKindMismatch))))
            #expect(try await f.reference(node).bookmarkData.isEmpty)
            #expect(try await f.reference(node).lastResolvedPath == f.api.standardizedFileURL.path)
            #expect(try await f.revisionCount() == 6)
        }
    }

    @Test("[W25-fill-save-failure] 접근 정보 저장이 실패하면 채우지 않고 저장 실패를 알린다")
    func saveFailure() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            f.harness.fault.failNext()
            await #expect(throws: ConfigurationServiceError.saveFailed) {
                _ = try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: f.api)
            }
            #expect(try await f.reference(node).bookmarkData.isEmpty)
            #expect(await f.links.check(projectID: f.project, nodeID: node.id) == .accessRequired)
        }
    }

    @Test("[W25-reselect-after-fill-existing-rules] 접근 정보를 채운 뒤 다른 대상을 다시 선택하면 기존 규칙대로 연결 대상 변경 확인으로 넘어간다")
    func afterFill() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: f.api) == .recovered)
            let other = try TargetFiles.folder(f.targets, "other-api")
            guard case let .needsConfirmation(preview) = try await f.replacement.reselect(
                projectID: f.project, nodeID: node.id, newURL: other
            ) else {
                Issue.record("expected a confirmation")
                return
            }
            #expect(preview.identity == .differentTarget)
            // 같은 대상을 다시 고르면 접근 복구다.
            #expect(try await f.replacement.reselect(projectID: f.project, nodeID: node.id, newURL: f.api) == .recovered)
            #expect(try await f.replacement.reselectPast(node: try f.backend(2), newURL: other) == .notSameTarget)
            #expect(try await f.revisionCount() == 6)
        }
    }

    @Test("[W25-reselect-with-access-unchanged] 접근 정보가 있는 참조의 다시 선택은 이전과 같다")
    func withAccessUnchanged() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let harness = try ServiceHarness(directory: directory.appending(path: "store"))
            let targets = directory.appending(path: "targets")
            let legacy = try TargetFiles.folder(targets, "legacy-api")
            let project = try await makeBoard(harness)
            let linked = try #require(
                try await harness.linking.link(LinkRequest(projectID: project, parentID: nil, position: nil, urls: [legacy])).committed
            )
            let node = try #require(linked.snapshot.node(named: "legacy-api"))
            let replacement = TargetReplacementService(bookmarks: BookmarkAdapter(system: harness.bookmarks), configuration: harness.service)
            let other = try TargetFiles.folder(targets, "new-api")

            guard case .needsConfirmation = try await replacement.reselect(projectID: project, nodeID: node.id, newURL: other) else {
                Issue.record("expected a confirmation")
                return
            }
            #expect(try await replacement.reselectPast(node: node, newURL: other) == .notSameTarget)
            #expect(try await replacement.reselect(projectID: project, nodeID: node.id, newURL: legacy) == .recovered)
            let referenceID = try #require(node.referenceID)
            let reference = try #require(try await harness.store.reference(referenceID))
            #expect(reference.initialPath == legacy.standardizedFileURL.path)
            _ = try await harness.lifecycle.setArchived(project, true)
            #expect(try await replacement.reselect(projectID: project, nodeID: node.id, newURL: other) == .rejected(.commit(.archived)))
        }
    }

    @Test("[W25-imported-board-editable] 더할 순번을 만들 수 없는 가져온 Board의 편집은 앱을 멈추지 않고 저장 실패로 끝난다")
    func sequenceOverflow() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let harness = try ServiceHarness(directory: directory.appending(path: "store"))
            // 묶음의 가장 큰 순번이 정수 최댓값 - 1이면 '가져오기' 기록이 최댓값을 받는다(명세상 가져올 수 있다).
            let plan = try ImportStoreHarness.plan { fixture in
                fixture.revisions[4]["sequence"] = Int.max - 1
                fixture.checkpoints = []
            }
            try await harness.store.importProject(plan, attachmentFileNames: [:])
            #expect(try await harness.store.revisionSummaries(projectID: plan.project.id).map(\.sequence).max() == Int.max)

            await #expect(throws: ConfigurationServiceError.saveFailed) {
                _ = try await harness.service.apply(.addGroup(name: "새 묶음", parentID: nil, position: nil), to: plan.project.id)
            }
            #expect(try await harness.store.revisionSummaries(projectID: plan.project.id).count == 6)
            #expect(try await harness.store.project(plan.project.id)?.currentRevisionID == plan.project.currentRevisionID)
        }
    }

    @Test("[W25-change-target-without-access] 접근 정보가 없는 Bishop의 연결 대상 변경은 판정 불가 확인을 거쳐 새 참조와 기록을 만들고 옛 참조는 그대로다")
    func changeTarget() async throws {
        try await withTemporaryDirectoryAsync { directory async throws in
            let f = try await fixture(directory)
            let node = try f.backend(6)
            let old = try await f.reference(node)
            let preview = try await f.replacement.preview(projectID: f.project, nodeID: node.id, newURL: f.api).get()
            #expect(preview.identity == .undetermined)
            #expect(preview.willRecordAsReplacement)

            let (summary, snapshot) = try #require(try await f.replacement.confirm(preview).committed)
            #expect(summary.sequence == 7)
            #expect(summary.cause == .edited(.replaceTarget))
            let replaced = try #require(snapshot.node(node.id))
            #expect(replaced.referenceID != old.id)
            let kept = try #require(try await f.harness.store.reference(old.id))
            #expect(kept == old)
            #expect(kept.bookmarkData.isEmpty)
            #expect(await f.links.status(of: try f.backend(2)) == .accessRequired)
        }
    }
}
