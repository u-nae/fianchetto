import Foundation
import Synchronization
@testable import Fianchetto

/// 시드 하나에서 같은 수열을 내는 생성기(SplitMix64). 검증 데이터는 이 값만으로 만든다.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// 성능 검증용 데이터(W26, 0042). 무작위·현재 시각·실제 파일을 쓰지 않고 시드에서만 만든다.
/// 저장할 값은 가져오기와 같은 모양(BoardImportPlan)이라 접근 정보 없는 참조로 기록된다.
enum SampleData {
    static let defaultSeed: UInt64 = 26
    static let pathRoot = "/fianchetto-sample"
    static let baseDate = Date(timeIntervalSinceReferenceDate: 800_000_000)

    struct Scale: Equatable, Sendable, Codable {
        var projects = 10
        var nodes = 500
        var groups = 50
        var revisions = 1_000
    }

    /// 나머지 프로젝트의 Node 수와 revision 수.
    static let smallProjectSize = 20
    /// 선택 프로젝트에서 복원으로 기록하는 순번. 검증에 쓰는 순번(200·400·600·800·1,000) 근처를 피한다.
    static let restoreSequences: Set<Int> = [150, 330, 510, 690, 870]

    private static let cache = Mutex<[UInt64: [BoardImportPlan]]>([:])

    /// 첫 요소가 선택 프로젝트다. 같은 시드는 한 번만 만든다.
    static func plans(seed: UInt64) -> [BoardImportPlan] {
        cache.withLock { cache in
            if let cached = cache[seed] { return cached }
            let built = build(seed: seed)
            cache[seed] = built
            return built
        }
    }

    static func build(seed: UInt64) -> [BoardImportPlan] {
        let source = Source(seed: seed)
        var plans = [selectedProject(source)]
        for index in 1..<Scale().projects {
            plans.append(smallProject(source, index: index))
        }
        return plans
    }

    // MARK: 선택 프로젝트

    private enum Operation {
        case addGroup, addLinked, addWeb, remove, rename, move, replace, purpose
    }

    private static func selectedProject(_ source: Source) -> BoardImportPlan {
        let scale = Scale()
        let builder = Builder(source: source, index: 0, name: "검증 프로젝트 1")
        builder.recordCreated()

        // 추가 560(그룹 50, 연결 400, 웹 링크 110) - 제거 60 = Node 500. 나머지는 수가 변하지 않는 변경이다.
        var pool: [Operation] = []
        pool += Array(repeating: .addGroup, count: 49)
        pool += Array(repeating: .addLinked, count: 399)
        pool += Array(repeating: .addWeb, count: 109)
        pool += Array(repeating: .remove, count: 60)
        pool += Array(repeating: .rename, count: 145)
        pool += Array(repeating: .move, count: 100)
        pool += Array(repeating: .replace, count: 60)
        pool += Array(repeating: .purpose, count: 64)
        source.shuffle(&pool)

        for sequence in 2...scale.revisions {
            switch sequence {
            case 2: builder.perform(.addGroup)
            case 3: builder.perform(.addLinked)
            case 4: builder.perform(.addWeb)
            case _ where restoreSequences.contains(sequence):
                builder.recordRestore(ofSequence: sequence - 2)
            case _ where restoreSequences.contains(sequence + 1):
                // 복원 직전은 이름 변경이라 복원이 Node 수를 바꾸지 않고, 복원한 구성이 직전과 다르다.
                builder.perform(.rename)
            default:
                guard let index = pool.firstIndex(where: builder.canPerform) else {
                    preconditionFailure("no applicable sample operation at sequence \(sequence)")
                }
                builder.perform(pool.remove(at: index))
            }
        }
        precondition(pool.isEmpty)
        precondition(builder.snapshot.nodes.count == scale.nodes)
        precondition(builder.snapshot.nodes.count { $0.kind == .group } == scale.groups)

        let checkpoints = stride(from: 50, through: scale.revisions, by: 50).map { sequence in
            let revision = builder.revisions[sequence - 1]
            return BoardImportPlan.Checkpoint(
                id: source.id(), revisionID: revision.id, title: "점검 \(sequence)",
                progressNote: "순번 \(sequence)까지 정리했다.", nextSteps: "다음 묶음을 이어서 정리한다.",
                createdAt: revision.recordedAt.addingTimeInterval(60), attachments: []
            )
        }
        return builder.plan(checkpoints: checkpoints, archivedAt: nil)
    }

    // MARK: 나머지 프로젝트

    private static func smallProject(_ source: Source, index: Int) -> BoardImportPlan {
        let builder = Builder(source: source, index: index, name: "검증 프로젝트 \(index + 1)")
        builder.recordCreated()
        builder.perform(.addGroup)
        builder.addLinkedPair()
        for step in 0..<(smallProjectSize - 3) {
            builder.perform(step.isMultiple(of: 3) ? .addWeb : .addLinked)
        }
        precondition(builder.revisions.count == smallProjectSize && builder.snapshot.nodes.count == smallProjectSize)
        // 마지막 하나는 보관 상태다.
        let archivedAt = index == Scale().projects - 1 ? baseDate.addingTimeInterval(3_600 * 30) : nil
        return builder.plan(checkpoints: [], archivedAt: archivedAt)
    }

    // MARK: 만들기

    private final class Source {
        private var generator: SeededGenerator

        init(seed: UInt64) { generator = SeededGenerator(seed: seed) }

        func id() -> UUID {
            var bytes: [UInt8] = []
            for _ in 0..<2 {
                withUnsafeBytes(of: generator.next()) { bytes.append(contentsOf: $0) }
            }
            bytes[6] = (bytes[6] & 0x0F) | 0x40
            bytes[8] = (bytes[8] & 0x3F) | 0x80
            return UUID(uuid: (
                bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
            ))
        }

        func index(below count: Int) -> Int {
            Int(generator.next() % UInt64(count))
        }

        func pick<T>(_ items: [T]) -> T { items[index(below: items.count)] }

        func shuffle<T>(_ items: inout [T]) {
            guard items.count > 1 else { return }
            for last in stride(from: items.count - 1, to: 0, by: -1) {
                items.swapAt(last, index(below: last + 1))
            }
        }
    }

    private final class Builder {
        let source: Source
        let index: Int
        let projectID: UUID
        private(set) var snapshot: ConfigurationSnapshot
        private(set) var snapshots: [ConfigurationSnapshot] = []
        private(set) var revisions: [BoardImportPlan.Revision] = []
        private var references: [BoardImportPlan.Reference] = []
        private var seenReferences: Set<UUID> = []
        private var counter = 0

        init(source: Source, index: Int, name: String) {
            self.source = source
            self.index = index
            projectID = source.id()
            snapshot = ConfigurationSnapshot(projectName: name, nodes: [])
        }

        private var groups: [ConfigurationNode] { snapshot.nodes.filter { $0.kind == .group } }
        private var items: [ConfigurationNode] { snapshot.nodes.filter { $0.kind != .group } }
        private var linked: [ConfigurationNode] { snapshot.nodes.filter { $0.kind == .file || $0.kind == .folder } }

        func canPerform(_ operation: Operation) -> Bool {
            switch operation {
            case .addGroup, .addLinked, .addWeb: true
            case .remove: items.count >= 3 && linked.count >= 2
            case .rename: !snapshot.nodes.isEmpty
            case .move: !items.isEmpty && !groups.isEmpty
            case .replace, .purpose: !linked.isEmpty
            }
        }

        func recordCreated() {
            record(.created, snapshot)
        }

        func recordRestore(ofSequence sequence: Int) {
            let target = snapshots[sequence - 1]
            precondition(target != snapshot)
            snapshot = target
            record(.restored(from: revisions[sequence - 1].id), target)
        }

        func perform(_ operation: Operation) {
            counter += 1
            switch operation {
            case .addGroup:
                let shallow = groups.filter { depth(of: $0) <= 3 }.map(\.id)
                apply(.addGroup(name: "묶음 \(counter)", parentID: source.pick([nil] + shallow), position: nil), .addGroup)
            case .addLinked:
                apply(.addLinkedItems([target()], parentID: anyParent(), position: nil), .addLinkedItems)
            case .addWeb:
                apply(
                    .addWebLink(name: "링크 \(counter)", url: "https://example.com/sample/\(index)/\(counter)", parentID: anyParent(), position: nil),
                    .addWebLink
                )
            case .remove:
                // 연결 항목이 하나는 남도록 고른다.
                let removable = linked.count > 2 ? items : items.filter { $0.kind == .webLink }
                apply(.remove(source.pick(removable.isEmpty ? items : removable).id), .remove)
            case .rename:
                apply(.renameNode(source.pick(snapshot.nodes).id, "이름 \(counter)"), .renameNode)
            case .move:
                let node = source.pick(items)
                let destination: UUID? = node.parentID == nil ? source.pick(groups).id : nil
                apply(.move(node.id, toParent: destination, position: nil), .move)
            case .replace:
                let node = source.pick(linked)
                let isFile = node.kind == .file
                apply(
                    .replaceTarget(
                        node.id, kind: isFile ? .file : .folder,
                        path: "\(pathRoot)/p\(index)/replaced-\(counter)\(isFile ? ".txt" : "")", identity: .differentTarget
                    ),
                    .replaceTarget
                )
            case .purpose:
                let node = source.pick(linked)
                let choices = BishopPurpose.allCases.map(\.rawValue).filter { $0 != node.purpose }
                apply(.changePurpose(node.id, source.pick(choices)), .changePurpose)
            }
        }

        /// 한 번에 연결 항목 두 개를 더한다(나머지 프로젝트의 Node 수를 맞춘다).
        func addLinkedPair() {
            counter += 1
            let first = target()
            counter += 1
            apply(.addLinkedItems([first, target()], parentID: groups.first?.id, position: nil), .addLinkedItems)
        }

        func plan(checkpoints: [BoardImportPlan.Checkpoint], archivedAt: Date?) -> BoardImportPlan {
            BoardImportPlan(
                project: ProjectRecord(
                    id: projectID, createdAt: baseDate, currentRevisionID: revisions[revisions.count - 1].id,
                    archivedAt: archivedAt, origin: nil
                ),
                revisions: revisions, references: references, checkpoints: checkpoints,
                boardName: snapshot.projectName, currentLinkedItemCount: linked.count
            )
        }

        private func target() -> LinkedTarget {
            let isFile = counter.isMultiple(of: 4) == false
            return LinkedTarget(
                displayName: isFile ? "파일 \(counter)" : "폴더 \(counter)", kind: isFile ? .file : .folder,
                path: "\(pathRoot)/p\(index)/\(isFile ? "file-\(counter).txt" : "folder-\(counter)")"
            )
        }

        private func anyParent() -> UUID? {
            source.pick([nil] + groups.map(\.id))
        }

        private func depth(of node: ConfigurationNode) -> Int {
            var depth = 1
            var parentID = node.parentID
            while let id = parentID, let parent = snapshot.nodes.first(where: { $0.id == id }) {
                depth += 1
                parentID = parent.parentID
            }
            return depth
        }

        private func apply(_ edit: ConfigurationEdit, _ kind: RevisionCause.EditKind) {
            guard case let .changed(next) = ConfigurationEditor.apply(edit, to: snapshot, makeID: source.id) else {
                preconditionFailure("sample edit \(kind.rawValue) did not change the configuration")
            }
            snapshot = next
            record(.edited(kind), next)
        }

        private func record(_ cause: RevisionCause, _ snapshot: ConfigurationSnapshot) {
            let sequence = revisions.count + 1
            let stored = cause.storedForm
            guard let data = try? SnapshotCodec.encode(snapshot) else {
                preconditionFailure("sample snapshot could not be encoded")
            }
            revisions.append(BoardImportPlan.Revision(
                id: source.id(), sequence: sequence,
                recordedAt: baseDate.addingTimeInterval(3_600 * Double(sequence - 1)),
                causeText: stored.text, restoredFromRevisionID: stored.source, projectName: snapshot.projectName,
                snapshotSchemaVersion: SnapshotCodec.currentSchemaVersion, snapshotData: data
            ))
            snapshots.append(snapshot)
            for node in snapshot.nodes {
                guard let referenceID = node.referenceID, let path = node.recordedPath,
                      seenReferences.insert(referenceID).inserted else { continue }
                references.append(BoardImportPlan.Reference(
                    id: referenceID, kind: node.kind == .folder ? .folder : .file, initialPath: path, lastResolvedPath: nil
                ))
            }
        }
    }
}
