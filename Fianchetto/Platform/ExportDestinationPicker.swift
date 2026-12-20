import AppKit

/// 내보낼 위치(폴더)를 고르는 창(W24). 고른 폴더에서 사용자 선택 쓰기 권한을 얻고, 그 접근은 저장하지 않는다(0001).
@MainActor
enum ExportDestinationPicker {
    /// 선택 창이 처음 보일 폴더. Debug 빌드의 UI 테스트에서만 정한다(TargetPicker.initialDirectory와 같은 쓰임).
    static var initialDirectory: URL?

    /// 폴더 하나. 취소하면 nil. 창이 있으면 그 창에 붙여 띄운다. 앱 시트가 내려가는 중이면 그 뒤에 뜬다(시트 위에 겹치지 않는다).
    static func pick() async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "내보내기")
        if let initialDirectory { panel.directoryURL = initialDirectory }
        let response: NSApplication.ModalResponse
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            response = await panel.beginSheetModal(for: window)
        } else {
            response = panel.runModal()
        }
        return response == .OK ? panel.url : nil
    }
}
