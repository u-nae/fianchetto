import AppKit

/// 가져올 묶음 폴더를 고르는 창(W25). 고른 폴더를 읽기만 하고 그 접근은 저장하지 않는다(0001).
@MainActor
enum ImportSourcePicker {
    /// 선택 창이 처음 보일 폴더. Debug 빌드의 UI 테스트에서만 정한다(ExportDestinationPicker.initialDirectory와 같은 쓰임).
    static var initialDirectory: URL?

    /// 폴더 하나만 고른다. 새 폴더를 만드는 창이 아니다.
    static func configure(_ panel: NSOpenPanel) {
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = String(localized: "가져오기")
    }

    /// 폴더 하나. 취소하면 nil. 창이 있으면 그 창에 붙이되 앱 시트가 완전히 내려간 뒤에 띄운다(ExportDestinationPicker와 같은 까닭).
    static func pick() async -> URL? {
        let panel = NSOpenPanel()
        configure(panel)
        if let initialDirectory { panel.directoryURL = initialDirectory }
        let response: NSApplication.ModalResponse
        if let window = NSApp.keyWindow.map({ $0.sheetParent ?? $0 }) ?? NSApp.mainWindow {
            await ExportDestinationPicker.waitUntilNoSheet(on: window)
            response = await panel.beginSheetModal(for: window)
        } else {
            response = panel.runModal()
        }
        return response == .OK ? panel.url : nil
    }
}
