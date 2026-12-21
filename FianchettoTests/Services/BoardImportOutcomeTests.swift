import Foundation
import Testing
@testable import Fianchetto

/// 결정표 import_request_outcome의 입력 한 줄. 값은 결정표의 어휘 그대로다.
struct ImportInputs: Sendable, CustomTestStringConvertible {
    var manifest = "readable"
    var records = "valid"
    var attachments = "available"
    var commit = "saved"
    var outcome: String
    var testDescription: String { "\(manifest)/\(records)/\(attachments)/\(commit) → \(outcome)" }

    init(_ manifest: String, _ records: String, _ attachments: String, _ commit: String, _ outcome: String) {
        self.manifest = manifest
        self.records = records
        self.attachments = attachments
        self.commit = commit
        self.outcome = outcome
    }

    /// 입력대로 준비한 하네스. 묶음에는 체크포인트 C1의 첨부 X1이 있다.
    func harness(in directory: URL) throws -> ImportHarness {
        let harness = try ImportHarness(directory: directory) { fixture in
            switch manifest {
            case "not_a_bundle": fixture.top["format"] = "com.example.other"
            case "unsupported_version": fixture.top["formatVersion"] = 2
            case "malformed": fixture.revision(2) { $0["sequence"] = 2.5 }
            default: break
            }
            if records == "invalid" { fixture.project["currentRevisionID"] = BoardImportFixture.id(999).uuidString }
        }
        switch manifest {
        case "missing": try FileManager.default.removeItem(at: harness.manifestURL)
        case "read_failed": harness.files.failAlways(.manifestRead)
        default: break
        }
        switch attachments {
        case "unavailable": try FileManager.default.removeItem(at: harness.bundleAttachments.appending(path: "X1.png"))
        case "check_failed": harness.files.failAlways(.attachmentKind)
        default: break
        }
        switch commit {
        case "attachment_read_failed": harness.files.failAlways(.attachmentRead)
        case "attachment_write_failed": harness.files.failAlways(.attachmentWrite)
        case "save_failed": harness.stored.fault.failNext(100)
        default: break
        }
        return harness
    }
}

@Suite("가져오기 요청의 결과: 결정표 import_request_outcome (W25)")
struct BoardImportOutcomeTests {
    /// 준비한 입력으로 가져오고 결과 이름을 돌려준다. 가져오지 못했으면 저장소와 첨부 저장 폴더가 그대로인지도 본다.
    private func run(_ inputs: ImportInputs, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try inputs.harness(in: directory)
            let before = try harness.rows()
            let outcome = await harness.importBundle()
            #expect(outcome.vocabulary == inputs.outcome, sourceLocation: sourceLocation)
            if inputs.outcome != "imported" {
                #expect(try harness.rows() == before, sourceLocation: sourceLocation)
                #expect(harness.attachmentEntries().isEmpty, sourceLocation: sourceLocation)
            }
        }
    }

    @Test("[W25-import_request_outcome-R1] manifest.json이 없으면 다른 입력과 관계없이 rejected_not_a_bundle이다", .tags(.A16), arguments: [
        ImportInputs("missing", "valid", "available", "saved", "rejected_not_a_bundle"),
        ImportInputs("missing", "invalid", "unavailable", "save_failed", "rejected_not_a_bundle"),
    ])
    func rule1(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R2] 이 앱의 묶음이 아니면 rejected_not_a_bundle이다", .tags(.A16), arguments: [
        ImportInputs("not_a_bundle", "valid", "available", "saved", "rejected_not_a_bundle"),
        ImportInputs("not_a_bundle", "invalid", "check_failed", "save_failed", "rejected_not_a_bundle"),
    ])
    func rule2(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R3] manifest를 읽지 못하면 failed_read다", .tags(.A16), arguments: [
        ImportInputs("read_failed", "valid", "available", "saved", "failed_read"),
        ImportInputs("read_failed", "invalid", "unavailable", "save_failed", "failed_read"),
    ])
    func rule3(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R4] 지원하지 않는 형식 번호면 rejected_unsupported_version이다", .tags(.A16), arguments: [
        ImportInputs("unsupported_version", "valid", "available", "saved", "rejected_unsupported_version"),
        ImportInputs("unsupported_version", "invalid", "unavailable", "save_failed", "rejected_unsupported_version"),
    ])
    func rule4(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R5] 모양을 어긴 manifest는 rejected_damaged_bundle이다", .tags(.A16), arguments: [
        ImportInputs("malformed", "valid", "available", "saved", "rejected_damaged_bundle"),
        ImportInputs("malformed", "invalid", "unavailable", "save_failed", "rejected_damaged_bundle"),
    ])
    func rule5(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R6] 기록의 관계가 맞지 않으면 첨부·저장과 관계없이 rejected_damaged_bundle이다", .tags(.A16), arguments: [
        ImportInputs("readable", "invalid", "available", "saved", "rejected_damaged_bundle"),
        ImportInputs("readable", "invalid", "unavailable", "save_failed", "rejected_damaged_bundle"),
        ImportInputs("readable", "invalid", "check_failed", "saved", "rejected_damaged_bundle"),
    ])
    func rule6(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R7] 첨부 상태를 확인하지 못하면 failed_read다", .tags(.A16), arguments: [
        ImportInputs("readable", "valid", "check_failed", "saved", "failed_read"),
        ImportInputs("readable", "valid", "check_failed", "save_failed", "failed_read"),
    ])
    func rule7(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R8] 옮길 수 없는 첨부가 있으면 rejected_attachment_unavailable이다", .tags(.A16), arguments: [
        ImportInputs("readable", "valid", "unavailable", "saved", "rejected_attachment_unavailable"),
        ImportInputs("readable", "valid", "unavailable", "save_failed", "rejected_attachment_unavailable"),
    ])
    func rule8(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-import_request_outcome-R9] 복사 중 첨부 원본을 읽지 못하면 failed_read다", .tags(.A16))
    func rule9() async throws {
        try await run(ImportInputs("readable", "valid", "available", "attachment_read_failed", "failed_read"))
    }

    @Test("[W25-import_request_outcome-R10] 복사 중 첨부를 쓰지 못하면 failed_save다", .tags(.A16))
    func rule10() async throws {
        try await run(ImportInputs("readable", "valid", "available", "attachment_write_failed", "failed_save"))
    }

    @Test("[W25-import_request_outcome-R11] 저장소 커밋이 실패하면 failed_save다", .tags(.A16))
    func rule11() async throws {
        try await run(ImportInputs("readable", "valid", "available", "save_failed", "failed_save"))
    }

    @Test("[W25-import_request_outcome-R12] 모두 맞고 저장되면 imported다", .tags(.A15))
    func rule12() async throws {
        try await run(ImportInputs("readable", "valid", "available", "saved", "imported"))
    }

    @Test("[W25-service-boundary-order] 서비스는 결정표의 순서(manifest → 기록 → 첨부 → 저장)대로 결과를 정한다", arguments: [
        ImportInputs("missing", "invalid", "unavailable", "save_failed", "rejected_not_a_bundle"),
        ImportInputs("not_a_bundle", "invalid", "check_failed", "save_failed", "rejected_not_a_bundle"),
        ImportInputs("read_failed", "invalid", "unavailable", "save_failed", "failed_read"),
        ImportInputs("unsupported_version", "invalid", "unavailable", "save_failed", "rejected_unsupported_version"),
        ImportInputs("malformed", "invalid", "unavailable", "save_failed", "rejected_damaged_bundle"),
        ImportInputs("readable", "invalid", "unavailable", "save_failed", "rejected_damaged_bundle"),
        ImportInputs("readable", "invalid", "check_failed", "saved", "rejected_damaged_bundle"),
        ImportInputs("readable", "valid", "check_failed", "save_failed", "failed_read"),
        ImportInputs("readable", "valid", "unavailable", "save_failed", "rejected_attachment_unavailable"),
        ImportInputs("readable", "valid", "available", "attachment_read_failed", "failed_read"),
        ImportInputs("readable", "valid", "available", "attachment_write_failed", "failed_save"),
        ImportInputs("readable", "valid", "available", "save_failed", "failed_save"),
        ImportInputs("readable", "valid", "available", "saved", "imported"),
    ])
    func boundaryOrder(_ inputs: ImportInputs) async throws { try await run(inputs) }

    @Test("[W25-manifest-read-failure] manifest.json을 확인하는 호출이나 읽는 호출이 실패하면 failed_read이고 아무것도 만들지 않는다",
          .tags(.A16), arguments: [ImportFileStep.manifestKind, .manifestRead])
    func manifestReadFailure(_ step: ImportFileStep) async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = try harness.rows()
            harness.files.fail(step)
            #expect(await harness.importBundle() == .failedRead)
            #expect(try harness.rows() == before)
            #expect(harness.attachmentEntries().isEmpty)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W25-attachment-check-failure] 첨부 상태 확인 호출이 실패하면 failed_read이고 아무것도 만들지 않는다", .tags(.A16))
    func attachmentCheckFailure() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            let before = try harness.rows()
            // 첫 호출은 attachments 폴더, 둘째 호출이 "X1.png"의 크기 확인이다.
            harness.files.fail(.attachmentKind, atCall: 2)
            #expect(await harness.importBundle() == .failedRead)
            #expect(try harness.rows() == before)
            #expect(harness.files.writes.isEmpty)
        }
    }

    @Test("[W25-validation-before-write] 거부된 요청은 첨부 저장 폴더와 저장소에 쓰기를 시작하지 않는다", .tags(.A16))
    func validationBeforeWrite() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory) { fixture in
                // 순번 3 구성에 순환. 첨부 파일은 정상이다.
                fixture.nodes(3) { nodes in
                    nodes.append([
                        "id": BoardImportFixture.id(14).uuidString, "kind": "group", "displayName": "둘째",
                        "parentID": BoardImportFixture.n2.uuidString, "sortIndex": 1,
                    ])
                    nodes[1]["parentID"] = BoardImportFixture.id(14).uuidString
                    nodes[1]["sortIndex"] = 0
                }
            }
            let savesBefore = harness.stored.saves.next()
            #expect(await harness.importBundle() == .rejectedDamagedBundle)
            #expect(harness.files.writes.isEmpty)
            #expect(harness.stored.saves.next() == savesBefore + 1)
            #expect(!FileManager.default.fileExists(atPath: harness.attachmentsDirectory.path))
        }
    }

    @Test("[W25-version-before-damage] 새 형식 번호와 손상이 함께 있으면 rejected_unsupported_version이다", .tags(.A16))
    func versionBeforeDamage() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory) { $0.top["formatVersion"] = 2; $0.revisions = [] }
            #expect(await harness.importBundle() == .rejectedUnsupportedVersion)
        }
    }

    @Test("[W25-does-not-touch-targets] 파일을 읽고 쓰는 일은 MainActor 밖에서 한다")
    func offMainThread() async throws {
        try await withTemporaryDirectoryAsync { directory in
            let harness = try ImportHarness(directory: directory)
            #expect(await harness.importBundle().vocabulary == "imported")
            #expect(!harness.files.calledOnMainThread.isEmpty)
            #expect(!harness.files.calledOnMainThread.contains(true))
        }
    }
}
