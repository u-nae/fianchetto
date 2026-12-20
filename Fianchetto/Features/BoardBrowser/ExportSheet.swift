import SwiftUI

/// Board 내보내기 시트(W24, DESIGN.md 16.7): 무엇이 들어가는지 알리고 위치를 고르게 한 뒤, 결과를 같은 시트에서 알린다.
/// 위치 선택 창은 이 시트 위에 띄우지 않는다. '위치 선택…'을 누르면 시트가 내려가고, 선택 창이 닫히면 다시 올라온다.
/// 실패는 기호와 문구로 알리고 같은 시트에서 다시 시도할 수 있다.
struct ExportSheet: View {
    var model: BoardBrowserModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case let .done(folderName, _) = model.exportDraft?.phase {
                done(folderName)
            } else {
                confirm
            }
        }
        .padding()
        .frame(width: 480)
        .interactiveDismissDisabled(model.exportDraft?.phase == .exporting)
    }

    @ViewBuilder private var confirm: some View {
        Text("Board 내보내기")
            .font(.headline)
            .accessibilityIdentifier("export-sheet-title")
        Text(model.exportDraft?.boardName ?? "")
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .accessibilityIdentifier("export-sheet-subtitle")
        Text("구성 이력과 체크포인트를 폴더 하나로 내보냅니다. 기록된 파일 경로가 함께 들어갑니다. 연결한 파일과 폴더의 내용은 들어가지 않습니다.")
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
        if let message = model.exportDraft?.message {
            Label(text(message), systemImage: "exclamationmark.triangle")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("export-error")
        }
        HStack {
            if model.exportDraft?.phase == .exporting {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("내보내는 중")
            }
            Spacer()
            Button("취소", role: .cancel) { model.cancelExport() }
                .keyboardShortcut(.cancelAction)
                .disabled(!model.canCancelExport)
                .accessibilityIdentifier("export-cancel")
            Button("위치 선택…") { Task { await model.chooseExportLocation() } }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canChooseExportLocation)
                .accessibilityIdentifier("export-choose-location")
        }
    }

    @ViewBuilder private func done(_ folderName: String) -> some View {
        Label("내보냈습니다", systemImage: "checkmark.circle")
            .font(.headline)
            // 기호와 글자를 한 요소로 읽게 한다(기호만 따로 잡히면 이름이 비어 보인다).
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("export-done-title")
        Text(folderName)
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(3)
            .textSelection(.enabled)
        HStack {
            Spacer()
            Button("Finder에서 보기") { model.revealExportedBundle() }
                .accessibilityIdentifier("export-reveal")
            Button("완료") { model.finishExport() }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("export-done")
        }
        // Esc도 '완료'와 같다.
        .onExitCommand { model.finishExport() }
    }

    private func text(_ message: BoardBrowserModel.ExportDraft.Message) -> LocalizedStringKey {
        switch message {
        case .unreadableRecord: "읽을 수 없는 기록이 있어 내보내지 못했습니다."
        case .attachmentUnavailable: "첨부 이미지를 그대로 옮길 수 없어 내보내지 못했습니다."
        case .writeFailed: "고른 위치에 쓰지 못했습니다. 다른 위치를 골라 다시 시도하세요."
        case .failed: "내보내지 못했습니다. 다시 시도하세요."
        }
    }
}
