import AppKit

/// 내보낼 위치(폴더)를 고르는 창(W24). 고른 폴더에서 사용자 선택 쓰기 권한을 얻고, 그 접근은 저장하지 않는다(0001).
@MainActor
enum ExportDestinationPicker {
    /// 선택 창이 처음 보일 폴더. Debug 빌드의 UI 테스트에서만 정한다(TargetPicker.initialDirectory와 같은 쓰임).
    static var initialDirectory: URL?

    /// 폴더 하나. 취소하면 nil. 창이 있으면 그 창에 붙여 띄운다.
    /// 부르는 때에는 앱 시트가 아직 내려가는 중이라 키 창이 그 시트일 수 있다. 곧 닫힐 시트에 붙이면 선택 창이 함께 사라질 수 있고,
    /// 시트가 붙어 있는 부모 창에 바로 붙이면 선택 창이 대기하면서 앱 시트가 내려가지 않는다(macOS 26 가상 머신에서 확인).
    /// 그래서 부모 창에서 앱 시트가 완전히 내려가기를 기다린 뒤에 띄운다.
    static func pick() async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "내보내기")
        if let initialDirectory { panel.directoryURL = initialDirectory }
        let response: NSApplication.ModalResponse
        if let window = NSApp.keyWindow.map({ $0.sheetParent ?? $0 }) ?? NSApp.mainWindow {
            await waitUntilNoSheet(on: window)
            response = await panel.beginSheetModal(for: window)
        } else {
            response = panel.runModal()
        }
        return response == .OK ? panel.url : nil
    }

    /// 창에 붙은 시트가 없어질 때까지 기다린다. 이미 없으면 바로 돌아온다.
    private static func waitUntilNoSheet(on window: NSWindow) async {
        guard window.attachedSheet != nil else { return }
        // 알림을 먼저 구독한 뒤 다시 확인한다(둘 다 MainActor라 사이에 끝나는 일을 놓치지 않는다).
        let ended = NotificationCenter.default.notifications(named: NSWindow.didEndSheetNotification, object: window)
        for await _ in ended {
            return
        }
    }
}
