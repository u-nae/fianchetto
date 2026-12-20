import SwiftUI

/// Board 가져오기 시트(W25, DESIGN.md 16.8): 폴더를 고른 뒤에 열려 진행, 실패, 완료를 같은 시트에서 알린다.
/// 폴더 선택 창은 이 시트 위에 띄우지 않는다. '다른 폴더 선택…'을 누르면 시트가 내려가고, 선택 창이 닫히면 다시 올라온다.
/// 실패와 완료는 기호와 문구로 알린다(색만으로 구분하지 않는다).
struct ImportSheet: View {
    var model: BoardBrowserModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case let .done(name, linkedItemCount) = model.importDraft?.phase {
                done(name: name, linkedItemCount: linkedItemCount)
            } else {
                progressOrFailure
            }
        }
        .padding()
        .frame(width: 480)
        .interactiveDismissDisabled(model.importDraft?.phase == .importing)
    }

    @ViewBuilder private var progressOrFailure: some View {
        Text("Board 가져오기")
            .font(.headline)
            .accessibilityIdentifier("import-sheet-title")
        if case let .failed(message) = model.importDraft?.phase {
            Label(message.text, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                // 기호와 글자를 한 요소로 읽게 한다.
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("import-error")
        }
        HStack {
            if model.importDraft?.phase == .importing {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("가져오는 중")
                    .accessibilityIdentifier("import-progress")
            }
            Spacer()
            Button("닫기", role: .cancel) { model.closeImport() }
                .keyboardShortcut(.cancelAction)
                .disabled(!model.canCloseImport)
                .accessibilityIdentifier("import-close")
            Button("다른 폴더 선택…") { Task { await model.chooseAnotherImportFolder() } }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canChooseAnotherImportFolder)
                .accessibilityIdentifier("import-choose-another")
        }
    }

    @ViewBuilder private func done(name: String, linkedItemCount: Int) -> some View {
        Label("가져왔습니다", systemImage: "checkmark.circle")
            .font(.headline)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import-done-title")
        Text(verbatim: name)
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(3)
            .accessibilityIdentifier("import-done-name")
        if linkedItemCount > 0 {
            Text("연결한 파일과 폴더 \(linkedItemCount)개는 '다시 선택…'으로 다시 연결해야 열 수 있습니다.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("import-reconnect-note")
        }
        HStack {
            Spacer()
            Button("완료") { model.finishImport() }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("import-done")
        }
        // Esc도 '완료'와 같다. onExitCommand는 키보드 포커스가 이 안에 있을 때만 불리므로(VM에서 Esc가 듣지 않은 적이 있다),
        // 포커스와 상관없이 듣는 취소 단축키를 보이지 않는 버튼에 둔다.
        .background {
            Button("완료") { model.finishImport() }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}
