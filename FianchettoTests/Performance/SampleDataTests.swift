import Foundation
import SwiftData
import Testing
@testable import Fianchetto

@Suite("검증 데이터 생성기 (W26)")
struct SampleDataTests {
    private static let seed = SampleData.defaultSeed

    private func snapshot(_ revision: BoardImportPlan.Revision) throws -> ConfigurationSnapshot {
        try SnapshotCodec.decode(revision.snapshotData)
    }

    private func temporaryRoot() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "w26-sample-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    @Test("[W26-data-scale] 검증 데이터는 기준 규모를 채운다", arguments: [0, 26, UInt64.max])
    func scale(seed: UInt64) throws {
        let plans = SampleData.plans(seed: seed)
        #expect(plans.count == 10)
        let selected = try #require(plans.first)
        #expect(selected.revisions.map(\.sequence) == Array(1...1_000))
        let current = try snapshot(try #require(selected.revisions.last))
        #expect(current.nodes.count == 500)
        #expect(current.nodes.count { $0.kind == .group } == 50)
        #expect(selected.project.currentRevisionID == selected.revisions.last?.id)
        for plan in plans.dropFirst() {
            #expect(plan.revisions.count == 20)
            #expect(try snapshot(try #require(plan.revisions.last)).nodes.count == 20)
            #expect(plan.project.currentRevisionID == plan.revisions.last?.id)
        }
        #expect(plans.count { $0.project.archivedAt != nil } == 1)
        #expect(selected.project.archivedAt == nil)
        #expect(SampleData.Scale() == SampleData.Scale(projects: 10, nodes: 500, groups: 50, revisions: 1_000))
    }

    @Test("[W26-data-deterministic] 같은 시드는 같은 내용을 만든다")
    func deterministic() async throws {
        #expect(SampleData.build(seed: Self.seed) == SampleData.plans(seed: Self.seed))
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let first = try await SampleStore.write(seed: Self.seed, to: root.appending(path: "a"))
        let second = try await SampleStore.write(seed: Self.seed, to: root.appending(path: "b"))
        let firstRows = try allStoreRows(of: first.storeURL, copiedTo: root.appending(path: "a-copy/Fianchetto.store")).sorted()
        let secondRows = try allStoreRows(of: second.storeURL, copiedTo: root.appending(path: "b-copy/Fianchetto.store")).sorted()
        let referenceCount = SampleData.plans(seed: Self.seed).map(\.references.count).reduce(0, +)
        let expectedRows: Int = 10 + 1_000 + 180 + referenceCount + 20
        #expect(firstRows.count == expectedRows)
        #expect(firstRows == secondRows)
    }

    @Test("[W26-data-seed-varies] 다른 시드는 같은 규모의 다른 내용을 만든다")
    func seedVaries() throws {
        let base = try #require(SampleData.plans(seed: Self.seed).first)
        let other = try #require(SampleData.plans(seed: 27).first)
        #expect(other.revisions.count == 1_000)
        let otherCurrent = try snapshot(try #require(other.revisions.last))
        #expect(otherCurrent.nodes.count == 500)
        #expect(otherCurrent.nodes.count { $0.kind == .group } == 50)
        #expect(other.revisions.last?.snapshotData != base.revisions.last?.snapshotData)
    }

    @Test("[W26-data-valid-trees] 모든 revision의 구성이 구성 규칙을 지키고 Node ID가 유지된다")
    func validTrees() throws {
        let keepsNodes: Set<String> = ["renameNode", "move", "replaceTarget"]
        var checkedKeeping = 0
        for plan in SampleData.plans(seed: Self.seed) {
            var previous: ConfigurationSnapshot?
            for revision in plan.revisions {
                let current = try snapshot(revision)
                #expect(SnapshotValidator.violations(in: current).isEmpty, "순번 \(revision.sequence)")
                if keepsNodes.contains(revision.causeText), let previous {
                    #expect(Set(current.nodes.map(\.id)) == Set(previous.nodes.map(\.id)), "순번 \(revision.sequence)")
                    checkedKeeping += 1
                }
                previous = current
            }
        }
        #expect(checkedKeeping > 100)
    }

    @Test("[W26-data-history-kinds] 이력은 빈 구성에서 시작해 여러 종류의 변경으로 이어진다")
    func historyKinds() throws {
        let selected = try #require(SampleData.plans(seed: Self.seed).first)
        let first = try #require(selected.revisions.first)
        #expect(first.causeText == "created")
        #expect(try snapshot(first).nodes.isEmpty)
        var previous = try snapshot(first)
        for revision in selected.revisions.dropFirst() {
            let current = try snapshot(revision)
            #expect(current != previous, "순번 \(revision.sequence)")
            previous = current
        }
        let causes = Set(selected.revisions.map(\.causeText))
        #expect(!causes.isDisjoint(with: ["addGroup", "addLinkedItems", "addWebLink"]))
        #expect(causes.isSuperset(of: ["renameNode", "move", "remove", "replaceTarget", "restored"]))
        for revision in selected.revisions where revision.causeText == "restored" {
            let source = try #require(selected.revisions.first { $0.id == revision.restoredFromRevisionID })
            #expect(try snapshot(source) == (try snapshot(revision)))
        }
    }

    @Test("[W26-data-shape-for-checks] 조회·비교 검증에 쓰는 모양을 갖춘다")
    func shapeForChecks() throws {
        let plans = SampleData.plans(seed: Self.seed)
        let selected = try #require(plans.first)
        for revision in selected.revisions {
            #expect(revision.recordedAt == SampleData.baseDate.addingTimeInterval(3_600 * Double(revision.sequence - 1)))
        }
        let revision600 = selected.revisions[599]
        #expect(selected.checkpoints.contains { $0.revisionID == revision600.id })
        let picked = try [200, 400, 800, 1_000].map { try snapshot(selected.revisions[$0 - 1]) }
        #expect(Set(picked).count == 4)
        let attachmentCount = plans.flatMap(\.checkpoints).map(\.attachments.count).reduce(0, +)
        #expect(attachmentCount == 0)
    }

    @Test("[W26-data-stays-in-folder] 지정한 폴더 밖에 쓰지 않고 연결 대상에 접근하지 않는다")
    func staysInFolder() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let sample = try await SampleStore.write(seed: Self.seed, to: root.appending(path: "store"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["store"])
        #expect(!FileManager.default.fileExists(atPath: SampleData.pathRoot))

        let plans = SampleData.plans(seed: Self.seed)
        #expect(plans.flatMap(\.references).allSatisfy { $0.initialPath.hasPrefix(SampleData.pathRoot + "/") })
        let stored = try withStore(at: sample.storeURL) { adapter in
            try adapter.context.fetch(FetchDescriptor<SchemaV1.ResourceReferenceModel>()).map { ($0.initialPath, $0.bookmarkData) }
        }
        #expect(stored.count == plans.map(\.references.count).reduce(0, +))
        #expect(stored.allSatisfy { $0.1.isEmpty && $0.0.hasPrefix(SampleData.pathRoot + "/") })

        // 이름과 메모는 시드에서 만든 값 그대로다.
        let names = try withStore(at: sample.storeURL) { adapter in
            try adapter.context.fetch(FetchDescriptor<SchemaV1.RevisionModel>()).map(\.projectName)
        }
        #expect(Set(names) == Set(plans.map(\.boardName)))
        let notes = try withStore(at: sample.storeURL) { adapter in
            try adapter.context.fetch(FetchDescriptor<SchemaV1.CheckpointModel>()).map { [$0.title, $0.progressNote, $0.nextSteps] }
        }
        #expect(Set(notes) == Set(plans.flatMap(\.checkpoints).map { [$0.title, $0.progressNote, $0.nextSteps] }))
    }

    @Test("[W26-data-opens-in-app-store] 앱의 저장소 열기 경로로 열 수 있다")
    func opensInAppStore() async throws {
        let sample = try await SampleStore.clone()
        defer { try? FileManager.default.removeItem(at: sample.directory) }
        let store = ProjectStore(container: try StoreOpener.open(at: sample.storeURL))
        let listings = try await store.projectListings()
        #expect(listings.count == 10)
        #expect(listings.count { $0.archivedAt != nil } == 1)
        #expect(try await store.currentRevisionSummary(projectID: sample.selectedProjectID)?.sequence == 1_000)
        #expect(sample.revisionIDs.count == 1_000)
        #expect(sample.otherProjectIDs.count == 9)
    }
}
