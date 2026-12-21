import AppKit
import Foundation
import Testing
@testable import Fianchetto

@Suite("가져오기의 묶음 파일 접근과 폴더 선택 창 (W25)")
struct ImportFileSystemTests {
    let files = FoundationImportFileSystem()

    @Test("[W25-rejects-not-a-bundle] 이름 하나가 없는지·일반 파일인지·폴더인지·심볼릭 링크인지 링크를 따라가지 않고 구분한다")
    func itemKinds() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "manifest.json")
            try Data(repeating: 1, count: 37).write(to: file)
            let folder = directory.appending(path: "attachments", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let link = directory.appending(path: "link.json")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
            let dangling = directory.appending(path: "dangling.json")
            try FileManager.default.createSymbolicLink(at: dangling, withDestinationURL: directory.appending(path: "nowhere"))
            let folderLink = directory.appending(path: "folder-link")
            try FileManager.default.createSymbolicLink(at: folderLink, withDestinationURL: folder)

            #expect(try files.itemKind(at: file) == .regularFile(size: 37))
            #expect(try files.itemKind(at: folder) == .directory)
            #expect(try files.itemKind(at: link) == .symbolicLink)
            #expect(try files.itemKind(at: dangling) == .symbolicLink)
            #expect(try files.itemKind(at: folderLink) == .symbolicLink)
            #expect(try files.itemKind(at: directory.appending(path: "none.json")) == .missing)
        }
    }

    @Test("[W25-attachments-copied] 쓰기는 이미 있는 파일을 덮어쓰지 않고, 폴더 만들기는 이미 있어도 실패하지 않는다")
    func writing() throws {
        try withTemporaryDirectory { directory in
            let folder = directory.appending(path: "a/b", directoryHint: .isDirectory)
            try files.ensureDirectory(at: folder)
            try files.ensureDirectory(at: folder)
            let file = folder.appending(path: "x.png")
            try files.writeFile(Data([1, 2, 3]), to: file)
            #expect(throws: (any Error).self) { try files.writeFile(Data([9]), to: file) }
            #expect(try files.readFile(at: file) == Data([1, 2, 3]))
            try files.removeItem(at: file)
            #expect(try files.itemKind(at: file) == .missing)
        }
    }

    @Test("[W25-menu-opens-chooser] 폴더 선택 창은 폴더 하나만 고르고 확인 버튼은 '가져오기'다")
    @MainActor
    func chooser() {
        let panel = NSOpenPanel()
        ImportSourcePicker.configure(panel)
        #expect(panel.canChooseDirectories)
        #expect(!panel.canChooseFiles)
        #expect(!panel.allowsMultipleSelection)
        #expect(!panel.canCreateDirectories)
        #expect(panel.prompt == "가져오기")
    }
}
