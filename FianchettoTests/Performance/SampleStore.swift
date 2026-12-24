import Foundation
import SwiftData
@testable import Fianchetto

/// 폴더 하나에 기록한 검증 데이터 저장소. 앱의 저장소 열기와 저장 경로(StoreOpener, ProjectStore)로 쓴다.
struct SampleStore: Sendable {
    let directory: URL
    let storeURL: URL
    let selectedProjectID: UUID
    /// 선택 프로젝트의 순번마다 revision ID.
    let revisionIDs: [Int: UUID]
    let otherProjectIDs: [UUID]

    private init(seed: UInt64, directory: URL) {
        let plans = SampleData.plans(seed: seed)
        self.directory = directory
        storeURL = directory.appending(path: "Fianchetto.store")
        selectedProjectID = plans[0].project.id
        revisionIDs = Dictionary(uniqueKeysWithValues: plans[0].revisions.map { ($0.sequence, $0.id) })
        otherProjectIDs = plans.dropFirst().map(\.project.id)
    }

    /// directory 안에만 쓴다. 연결 대상 경로에는 접근하지 않는다.
    static func write(seed: UInt64, to directory: URL) async throws -> SampleStore {
        let sample = SampleStore(seed: seed, directory: directory)
        let store = ProjectStore(container: try StoreOpener.open(at: sample.storeURL))
        for plan in SampleData.plans(seed: seed) {
            try await store.importProject(plan, attachmentFileNames: [:])
        }
        return sample
    }

    /// 프로세스마다 한 번 만든 원본의 복제본. 복제본 폴더는 호출자가 지운다.
    static func clone(seed: UInt64 = SampleData.defaultSeed) async throws -> SampleStore {
        try await SampleMaster.shared.clone(seed: seed)
    }

    fileprivate func copied(seed: UInt64, to directory: URL) throws -> SampleStore {
        try FileManager.default.copyItem(at: self.directory, to: directory)
        return SampleStore(seed: seed, directory: directory)
    }
}

/// 시드마다 원본 저장소 하나를 만들어 두고 복제해 준다. 원본은 만든 뒤 다시 열지 않는다.
private actor SampleMaster {
    static let shared = SampleMaster()

    private var masters: [UInt64: Task<SampleStore, any Error>] = [:]

    func clone(seed: UInt64) async throws -> SampleStore {
        let master: Task<SampleStore, any Error>
        if let existing = masters[seed] {
            master = existing
        } else {
            master = Task {
                let directory = FileManager.default.temporaryDirectory
                    .appending(path: "fianchetto-sample-master-\(seed)", directoryHint: .isDirectory)
                try? FileManager.default.removeItem(at: directory)
                return try await SampleStore.write(seed: seed, to: directory)
            }
            masters[seed] = master
        }
        let destination = FileManager.default.temporaryDirectory
            .appending(path: "fianchetto-sample-\(UUID().uuidString)", directoryHint: .isDirectory)
        return try await master.value.copied(seed: seed, to: destination)
    }
}
