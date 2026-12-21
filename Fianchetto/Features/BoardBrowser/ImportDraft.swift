import Foundation

extension BoardBrowserModel {
    /// 가져오기 진행 구간의 상태(W25, DESIGN 16.8). 메뉴를 고른 때부터 시트를 닫을 때까지이고, 폴더 선택 창이 떠 있는 동안도 포함한다.
    struct ImportDraft: Equatable {
        enum Phase: Equatable {
            /// 폴더 선택 창이 떠 있다. 시트는 보이지 않는다(파일 선택 창을 시트 위에 띄우지 않는다).
            case choosingFolder
            /// 진행 표시만 보인다. 닫을 수 없다.
            case importing
            /// 가져오지 못했다. 닫거나 다른 폴더를 고를 수 있다.
            case failed(Message)
            /// 저장이 끝났다. linkedItemCount는 새 Board의 현재 구성에서 다시 연결해야 하는 항목 수다.
            case done(name: String, linkedItemCount: Int)
        }

        enum Message: Equatable, CaseIterable {
            case notABundle
            case unsupportedVersion
            case damagedBundle
            case attachmentUnavailable
            case readFailed
            case saveFailed

            /// 실패 결과에 맞는 안내. 성공은 nil.
            init?(_ outcome: BoardImportOutcome) {
                switch outcome {
                case .imported: return nil
                case .rejectedNotABundle: self = .notABundle
                case .rejectedUnsupportedVersion: self = .unsupportedVersion
                case .rejectedDamagedBundle: self = .damagedBundle
                case .rejectedAttachmentUnavailable: self = .attachmentUnavailable
                case .failedRead: self = .readFailed
                case .failedSave: self = .saveFailed
                }
            }

            var text: String {
                switch self {
                case .notABundle: String(localized: "고른 폴더는 Fianchetto에서 내보낸 폴더가 아닙니다.")
                case .unsupportedVersion: String(localized: "이 버전의 Fianchetto에서 열 수 없는 형식입니다.")
                case .damagedBundle: String(localized: "내보낸 내용이 손상되어 가져오지 못했습니다.")
                case .attachmentUnavailable: String(localized: "첨부 이미지가 없거나 손상되어 가져오지 못했습니다.")
                case .readFailed: String(localized: "고른 폴더를 읽지 못했습니다. 다시 시도하세요.")
                case .saveFailed: String(localized: "가져온 내용을 저장하지 못했습니다. 다시 시도하세요.")
                }
            }
        }

        var phase: Phase
    }
}
