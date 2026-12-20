@task-W24
Feature: W24 Board 내보내기
  파일 메뉴 'Board 내보내기…'로 Board 하나의 현재 구성 포인터, 전체 revision, 체크포인트, 첨부 이미지를 사용자가 고른 위치의 새 폴더 묶음으로 쓴다(PRD §6-I, A15).
  묶음은 manifest.json과 attachments/ 폴더다. ZIP을 쓰지 않는다. 기록된 경로가 들어간다는 것을 시트에서 알리고, 연결 대상의 내용과 접근 정보(북마크 데이터)는 넣지 않는다.
  보관된 Board도 내보낼 수 있다(PRD §6-C, 0009). 읽을 수 없는 기록이나 찾을 수 없는 첨부가 하나라도 있으면 묶음을 만들지 않는다(Q-W24-1).
  쓰는 중에 실패하면 고른 위치에 아무것도 남기지 않는다. 내보내기는 revision을 만들지 않고 저장소·연결 대상·접근 정보를 바꾸지 않는다(PRD §7, 불변식 8).
  쓰기 위치 접근은 위치 선택 창에서 얻고 접근 정보로 저장하지 않는다(0001). 오류 상태를 색만으로 구분하지 않는다.

  Background:
    Given Board "서비스 A"(Project ID P1)의 revision이 다음과 같다
      | 순번 | 원인            | 구성                                                                                   |
      | 1   | created        | Board 이름 "서비스 A", 비어 있음                                                             |
      | 2   | addLinkedItems | 최상위에 Bishop 폴더 "backend"(참조 R1, 당시 경로 /dev/api, 용도 code)와 Wing "개발"                |
      | 3   | addWebLink     | "개발" 아래에 웹 링크 "명세"(https://example.com/spec)                                          |
      | 4   | replaceTarget  | "backend"의 대상이 참조 R2(당시 경로 /dev/api-v2)가 되었다                                         |
      | 5   | restored       | 순번 2의 구성으로 복원했다(복원 출처는 순번 2 revision의 ID)                                         |
    And 현재 revision은 순번 5이고 revision 수는 5다
    And 참조 R1은 종류 folder, 최초 경로 /dev/api, 마지막 확인 경로 /dev/api-moved 이고 참조 R2는 종류 folder, 최초 경로 /dev/api-v2, 마지막 확인 경로가 없다
    And "서비스 A"의 체크포인트가 다음과 같다
      | 이름 | 연결 revision | 제목      | 진행 메모              | 다음 할 일          | 첨부 |
      | C1  | 순번 3        | 1차 완료   | 로그인 흐름\n정리함      | 토큰 갱신 확인        | 없음 |
      | C2  | 순번 4        | 교체 후    |                      |                    | 없음 |
    And "서비스 A"는 보관되어 있지 않고 출처(origin)가 없다
    And 빈 임시 폴더 "받는 곳"이 있고 위치 선택 창은 "받는 곳"을 돌려준다
    And 주입 시계는 고정되어 있다
    And "서비스 A"의 현재 구성을 보고 있다

  # ── 진입과 시트 ───────────────────────────────────────

  Scenario: 파일 메뉴 'Board 내보내기…'를 고르면 경로가 들어간다는 안내가 있는 시트가 열리고 아무것도 쓰지 않는다
    When 파일 메뉴 'Board 내보내기…'를 실행한다
    Then "Board 내보내기" 시트가 열리고 부제는 "서비스 A"다
    And 시트에는 안내 "구성 이력과 체크포인트를 폴더 하나로 내보냅니다. 기록된 파일 경로가 함께 들어갑니다. 연결한 파일과 폴더의 내용은 들어가지 않습니다."가 있다
    And 시트에는 '취소'와 '위치 선택…' 버튼이 있고 둘 다 켜져 있다
    And "받는 곳"은 비어 있고 revision 수는 5 그대로다

  Scenario: 파일 메뉴 'Board 내보내기…'는 '보관 해제' 뒤 구분선 다음에 홀로 있고 단축키가 없다
    Then 파일 메뉴에서 '보관 해제' 다음은 구분선, 그다음은 'Board 내보내기…' 하나뿐이다
    And 'Board 내보내기…'에는 단축키가 없다

  Scenario Outline: 'Board 내보내기…'는 Board를 고른 상태이고 다른 시트가 없을 때 켜진다
    Given <상태>
    Then 파일 메뉴 'Board 내보내기…'는 <켜짐>이다

    Examples:
      | 상태                                               | 켜짐 |
      | 현재 구성을 보고 있다                                   | 켜짐 |
      | 이력 탭에서 순번 3 revision을 골라 과거 구성을 보고 있다        | 켜짐 |
      | 순번 3과 현재 구성을 비교하고 있다                          | 켜짐 |
      | "서비스 A"가 보관되어 있다                                | 켜짐 |
      | 현재 구성을 읽지 못해 빈 트리 대신 오류를 보이고 있다               | 켜짐 |
      | 고른 Board가 없다                                      | 꺼짐 |
      | 'Board 만들기' 시트가 열려 있다                            | 꺼짐 |
      | "체크포인트 저장" 시트가 열려 있다                           | 꺼짐 |
      | "Board 내보내기" 시트가 열려 있다                          | 꺼짐 |
      | "Board 내보내기"의 위치 선택 창이 떠 있다                   | 꺼짐 |

  Scenario: 시트에서 '취소'하면 아무것도 쓰지 않고 닫힌다
    Given "Board 내보내기" 시트가 열려 있다
    When '취소'를 누른다
    Then 시트가 닫히고 "받는 곳"은 비어 있다
    And 위치 선택 창은 열린 적이 없다

  Scenario: 위치 선택 창에서 취소하면 시트로 돌아오고 아무것도 쓰지 않는다
    Given "Board 내보내기" 시트가 열려 있다
    And 위치 선택 창은 취소를 돌려준다
    When '위치 선택…'을 누른다
    Then 위치 선택 창이 떠 있는 동안 "Board 내보내기" 시트는 내려가 있다
    And 위치 선택 창이 닫히면 "Board 내보내기" 시트가 누르기 전과 같은 내용으로 다시 열리고 '취소'와 '위치 선택…'이 켜져 있다
    And 실패 안내는 보이지 않고 "받는 곳"은 비어 있다

  Scenario: 시트가 열려 있거나 위치 선택 창이 떠 있는 동안 구성 편집과 다른 시트 명령은 동작하지 않는다
    Given "Board 내보내기" 시트가 열려 있다
    Then 편집 메뉴의 구성 편집 명령, 파일 메뉴의 'Bishop 추가…'·'Wing 추가…'·'웹 링크 추가…'·'연결 대상 변경…'·'다시 선택…'·'체크포인트 저장…'·'이 구성으로 복원…'·'이 구성으로 새 Board 만들기…'·'Board 이름 변경…'·'Board 보관'·'보관 해제'가 꺼져 있다
    And ⌘N을 눌러도 'Board 만들기' 시트가 열리지 않는다
    When '위치 선택…'을 눌러 위치 선택 창이 떠 있다
    Then 같은 명령이 여전히 꺼져 있고 ⌘N을 눌러도 'Board 만들기' 시트가 열리지 않는다
    And revision 수는 5 그대로다

  Scenario: 시트의 키보드와 접근성: Return은 '위치 선택…', Esc는 '취소'다
    Given "Board 내보내기" 시트가 열려 있다
    Then '위치 선택…'이 기본 버튼이라 Return으로 실행되고 Esc는 '취소'와 같다
    And VoiceOver는 제목, 부제, 안내, '취소', '위치 선택…' 순서로 읽는다
    And 시트가 열린 동안 파일 메뉴 'Board 내보내기…'를 다시 실행할 수 없다

  # ── 묶음 내용 ─────────────────────────────────────────

  @A15
  Scenario: 위치를 고르면 그 안에 새 폴더 묶음이 생기고 manifest.json과 attachments 폴더가 들어 있다
    Given "Board 내보내기" 시트가 열려 있다
    When '위치 선택…'을 누른다
    Then "받는 곳" 안에 폴더 "서비스 A 내보내기" 하나만 생긴다
    And 그 폴더에는 파일 "manifest.json"과 폴더 "attachments"만 있다
    And manifest의 "format"은 "fianchetto.board-export"이고 "formatVersion"은 1이다
    And manifest의 "exportedAt"은 주입 시계의 시각이다

  @A15
  Scenario: manifest의 project는 ID·생성 시각·현재 revision 포인터를 저장된 값 그대로 담는다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest의 project.id는 P1이고 project.createdAt은 저장된 생성 시각이다
    And project.currentRevisionID는 순번 5 revision의 ID다
    And project에는 "archivedAt"과 "origin" 키가 없다

  Scenario: 출처가 있는 Board는 origin의 종류·원본 Project ID·원본 revision ID를 그대로 담는다
    Given Board "서비스 A 사본"은 "서비스 A"의 순번 3 구성에서 만든 Board다
    When "서비스 A 사본"을 "받는 곳"으로 내보낸다
    Then manifest의 project.origin.kind는 "duplicate"이고 origin.projectID는 P1이며 origin.revisionID는 "서비스 A" 순번 3 revision의 ID다

  @A15
  Scenario: manifest의 revisions는 모든 revision을 순번 순서로 담고 원인·복원 출처·당시 Board 이름을 그대로 옮긴다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest의 revisions는 5개이고 sequence가 1, 2, 3, 4, 5 순서다
    And 각 revision의 id, recordedAt, cause, projectName, snapshotSchemaVersion은 저장된 값과 같다
    And 각 revision의 projectName과 snapshotSchemaVersion은 그 snapshot 안의 Board 이름·버전과 같다
    And 순번 5 revision의 restoredFromRevisionID는 순번 2 revision의 ID이고 나머지 revision에는 그 키가 없다
    And 각 revision의 snapshot은 저장된 구성 기록을 해석한 것과 같은 Node 목록(ID·종류·이름·부모·순서·참조 ID·당시 경로·URL)을 담는다

  Scenario: 구성 기록의 용도와 앱이 모르는 키는 snapshot에 그대로 남는다
    Given 순번 2 revision의 저장된 구성 기록에서 "backend"의 용도가 앱이 모르는 값 "archive-box"이고 Node에 앱이 모르는 키 "futureField"가 값 {"a": [1, "둘"]}로 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest에서 순번 2 revision의 snapshot은 "backend"의 purpose "archive-box"와 "futureField" 키의 값 {"a": [1, "둘"]}을 그대로 담는다
    And 순번 4 revision의 snapshot에서 "backend"의 purpose는 "code"다

  @A15
  Scenario: manifest의 references는 어느 revision이든 쓰인 참조를 모두 담고 접근 정보는 담지 않는다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest의 references는 R1과 R2 두 개다
    And R1은 kind "folder", initialPath "/dev/api", lastResolvedPath "/dev/api-moved"다
    And R2는 kind "folder", initialPath "/dev/api-v2"이고 "lastResolvedPath" 키가 없다
    And references의 어느 항목에도 kind, initialPath, lastResolvedPath, id 밖의 키가 없고 manifest.json 파일에 R1·R2 접근 정보의 base64 문자열이 들어 있지 않다

  Scenario: 다른 Board와 함께 쓰는 참조도 담고, 이 Board가 쓰지 않는 참조는 담지 않는다
    Given Board "서비스 A 사본"은 "서비스 A"의 순번 3 구성에서 만든 Board라 참조 R1을 함께 쓴다
    And Board "다른 일"은 참조 R9만 쓴다
    When "서비스 A 사본"을 "받는 곳"으로 내보낸다
    Then manifest의 references는 R1 하나다

  @A15
  Scenario: manifest의 checkpoints는 연결 revision·제목·진행 메모·다음 할 일·저장 시각을 그대로 담는다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest의 checkpoints는 2개다
    And C1은 revisionID가 순번 3 revision의 ID이고 title "1차 완료", progressNote "로그인 흐름\n정리함"(줄바꿈 포함), nextSteps "토큰 갱신 확인"이다
    And C2는 revisionID가 순번 4 revision의 ID이고 progressNote와 nextSteps가 빈 문자열이다
    And 각 체크포인트의 id와 createdAt은 저장된 값과 같다

  Scenario: revision 하나뿐이고 참조와 체크포인트가 없는 Board는 빈 목록을 담은 묶음이 된다
    Given Board "빈 Board"는 순번 1 revision(created, 비어 있음)만 있고 체크포인트가 없다
    When "빈 Board"를 "받는 곳"으로 내보낸다
    Then "받는 곳" 안에 폴더 "빈 Board 내보내기"가 생기고 "manifest.json"과 빈 "attachments" 폴더가 있다
    And manifest의 revisions는 1개이고 project.currentRevisionID는 그 revision의 ID다
    And manifest의 "references"와 "checkpoints" 키는 있고 값은 빈 목록이다

  Scenario: 다른 Board의 체크포인트와 어느 revision에도 연결되지 않은 체크포인트는 묶음에 들어가지 않고 내보내기를 막지 않는다
    Given Board "다른 일"의 revision에 체크포인트 "남의 것"이 붙어 있다
    And 저장소에 어느 revision의 ID도 아닌 값에 연결된 체크포인트 "떠도는 것"이 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 exported이고 manifest의 checkpoints는 C1과 C2 두 개뿐이다
    And manifest 어디에도 "남의 것"과 "떠도는 것"이 없다

  Scenario: 첨부가 하나도 없으면 attachments 폴더는 비어 있고 체크포인트마다 빈 attachments 목록을 담는다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 묶음의 "attachments" 폴더는 비어 있다
    And manifest의 C1과 C2는 "attachments" 키에 빈 목록을 담는다

  @A15
  Scenario: 첨부 이미지는 내용 그대로 attachments 폴더에 복사되고 manifest가 묶음 안 경로로 가리킨다
    Given C1에 첨부 저장 폴더의 PNG 이미지 X1(순서 0)과 JPEG 이미지 X2(순서 1)가 붙어 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 묶음의 "attachments" 폴더에는 "<X1의 ID>.png"와 "<X2의 ID>.jpg" 두 파일만 있다
    And 두 파일의 바이트는 첨부 저장 폴더의 원본과 같다
    And manifest에서 C1의 attachments는 순서 0, 1 순으로 id, path("attachments/<ID>.png", "attachments/<ID>.jpg"), mediaType, byteCount, order를 담는다
    And 첨부 저장 폴더의 원본 파일은 그대로다

  Scenario: 시각은 저장된 값을 잃지 않고 담는다
    Given 순번 4 revision의 기록 시각과 C2의 저장 시각이 1밀리초보다 작은 차이로 다르다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest에서 읽은 순번 4의 recordedAt과 C2의 createdAt은 각각 저장된 시각과 정확히 같은 값이다
    And 두 값의 앞뒤 순서는 저장된 시각의 순서와 같다

  Scenario: 같은 Board를 같은 시각에 두 번 내보내면 manifest.json의 바이트가 같다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    And 같은 주입 시계로 "서비스 A"를 "받는 곳"으로 다시 내보낸다
    Then 두 묶음의 manifest.json은 바이트가 같다

  # ── 묶음 폴더 이름 ────────────────────────────────────

  Scenario Outline: 묶음 폴더 이름은 Board 이름에서 만들고 이미 있는 항목을 덮어쓰지 않는다
    Given 현재 Board 이름이 "<Board 이름>"이다
    And "받는 곳"에 이미 <이미 있는 항목>이 있다
    When 그 Board를 "받는 곳"으로 내보낸다
    Then 새 묶음 폴더의 이름은 "<폴더 이름>"이다
    And "받는 곳"에 이미 있던 항목은 이름과 내용이 그대로다

    Examples:
      | Board 이름    | 이미 있는 항목                                         | 폴더 이름              |
      | 서비스 A      | 아무것도 없음                                          | 서비스 A 내보내기        |
      | 서비스 A      | 폴더 "서비스 A 내보내기"                                 | 서비스 A 내보내기 2      |
      | 서비스 A      | 폴더 "서비스 A 내보내기"와 파일 "서비스 A 내보내기 2"          | 서비스 A 내보내기 3      |
      | 설계/검토: 1차 | 아무것도 없음                                          | 설계-검토- 1차 내보내기   |
      | .숨김         | 아무것도 없음                                          | 숨김 내보내기           |
      | ...          | 아무것도 없음                                          | Board 내보내기         |
      | 1차\n검토\t안 | 아무것도 없음                                          | 1차 검토 안 내보내기     |

  Scenario: 긴 Board 이름은 묶음 폴더 이름이 파일 이름 한도를 넘지 않게 잘라 쓴다
    Given 현재 Board 이름이 한글 100자(UTF-8 300바이트)다
    When 그 Board를 "받는 곳"으로 내보낸다
    Then 묶음이 생기고 폴더 이름은 Board 이름의 앞 66자(198바이트) 뒤에 " 내보내기"를 붙인 것이다
    And 폴더 이름은 UTF-8 255바이트 이하이고 글자 중간에서 잘리지 않았다
    And manifest의 revisions에 담긴 projectName은 자르지 않은 100자 그대로다

  # ── 대상 범위와 불변 ──────────────────────────────────

  Scenario: 보관된 Board도 내보낼 수 있고 manifest가 보관 시각을 담는다
    Given "서비스 A"가 보관되어 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 묶음이 생기고 manifest의 project.archivedAt은 저장된 보관 시각이다
    And "서비스 A"는 여전히 보관되어 있다

  Scenario: 과거 구성을 보는 중에 내보내도 Board 전체를 내보낸다
    Given 이력 탭에서 순번 3 revision을 골라 과거 구성을 보고 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then manifest의 revisions는 5개이고 project.currentRevisionID는 순번 5 revision의 ID다
    And 화면은 여전히 순번 3의 과거 구성을 보이고 있다

  Scenario: 내보내기는 revision을 만들지 않고 저장소를 바꾸지 않는다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then revision 수는 5 그대로이고 현재 revision은 순번 5다
    And 저장소의 Project, revision, 체크포인트, 첨부, 참조 레코드 수와 내용이 내보내기 전과 같다
    And 참조 R1과 R2의 접근 정보와 마지막 확인 경로가 내보내기 전과 같다

  Scenario: 내보내기는 연결 대상을 읽거나 바꾸지 않고 쓰기 위치 접근을 저장하지 않는다
    Given 임시 폴더에 참조 R1과 R2가 가리키는 실제 폴더와 그 안의 파일이 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 접근 정보를 해석하거나 연결 대상의 접근을 시작한 호출이 없다
    And 연결 대상 폴더와 파일의 이름·내용·수정 시각이 그대로다
    And 접근 정보를 새로 만든 호출이 없고 참조 레코드 수가 그대로다

  # ── 거부와 실패 ───────────────────────────────────────

  Scenario Outline: 읽을 수 없는 기록이 하나라도 있으면 묶음을 만들지 않는다
    Given <읽을 수 없는 기록>
    And "Board 내보내기" 시트가 열려 있다
    When '위치 선택…'을 누른다
    Then 결과는 rejected_unreadable_record다
    And "받는 곳"은 비어 있다
    And 시트는 열린 채 경고 기호와 함께 "읽을 수 없는 기록이 있어 내보내지 못했습니다."를 보인다

    Examples:
      | 읽을 수 없는 기록                                              |
      | 순번 3 revision의 저장된 구성 기록이 해석할 수 없게 손상되어 있다       |
      | 순번 3 revision의 구성 기록 버전이 앱이 지원하지 않는 버전이다          |
      | 순번 4 revision이 쓰는 참조 R2의 레코드가 저장소에 없다              |
      | 순번 3 revision의 저장된 원인 문자열을 앱이 해석할 수 없다             |
      | 참조 R2의 저장된 종류 값을 앱이 해석할 수 없다                       |
      | "서비스 A"의 저장된 출처 칸이 일부만 채워져 있다                     |
      | "서비스 A"의 현재 revision 포인터가 이 Board의 revision이 아닌 ID다   |
      | 순번 5 revision의 복원 출처가 이 Board의 revision이 아닌 ID다          |
      | 순번 3 revision의 저장된 이름 칸이 그 구성 기록 안의 Board 이름과 다르다  |
      | 순번 3 revision의 저장된 버전 칸이 그 구성 기록 안의 버전과 다르다       |

  Scenario Outline: 첨부 이미지를 그대로 옮길 수 없으면 묶음을 만들지 않는다
    Given C1에 첨부 X1이 붙어 있고 <첨부 상태>
    And "Board 내보내기" 시트가 열려 있다
    When '위치 선택…'을 누른다
    Then 결과는 rejected_attachment_unavailable이다
    And "받는 곳"은 비어 있다
    And 시트는 열린 채 경고 기호와 함께 "첨부 이미지를 그대로 옮길 수 없어 내보내지 못했습니다."를 보인다

    Examples:
      | 첨부 상태                                              |
      | X1의 파일이 첨부 저장 폴더에 없다                          |
      | X1의 파일 크기가 기록된 byteCount와 다르다                 |
      | X1의 기록된 경로가 첨부 저장 폴더 밖("../밖.png")을 가리킨다   |
      | X1의 mediaType이 image/png도 image/jpeg도 아니다        |

  Scenario: 첨부 파일의 상태를 확인할 수 없으면 묶음을 만들지 않고 다시 시도할 수 있게 알린다
    Given C1에 첨부 X1이 붙어 있고 X1의 파일 상태를 확인하는 호출이 실패하도록 주입했다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 failed_read다
    And "받는 곳"은 비어 있다
    And 시트는 열린 채 경고 기호와 함께 "내보내지 못했습니다. 다시 시도하세요."를 보인다

  Scenario: 복사하는 중에 첨부 원본을 읽지 못하면 고른 위치 탓으로 알리지 않고 아무것도 남기지 않는다
    Given C1에 PNG 이미지 X1이 붙어 있고 확인은 통과하지만 복사할 때 X1 원본 읽기가 실패하도록 주입했다
    And "받는 곳"에 이미 파일 "메모.txt"가 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 failed_read다
    And "받는 곳"에는 "메모.txt"만 있고 내용이 그대로다
    And 시트는 열린 채 경고 기호와 함께 "내보내지 못했습니다. 다시 시도하세요."를 보인다

  Scenario Outline: 쓰는 중에 실패하면 고른 위치에 아무것도 남기지 않는다
    Given C1에 PNG 이미지 X1이 붙어 있다
    And <실패 지점>에서 쓰기가 실패하도록 주입했다
    And "받는 곳"에 이미 파일 "메모.txt"가 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 failed_write다
    And "받는 곳"에는 "메모.txt"만 있고 내용이 그대로다
    And 시트는 열린 채 경고 기호와 함께 "고른 위치에 쓰지 못했습니다. 다른 위치를 골라 다시 시도하세요."를 보인다

    Examples:
      | 실패 지점                       |
      | 묶음 폴더를 만드는 단계             |
      | 첨부 X1을 묶음에 쓰는 단계          |
      | manifest.json을 쓰는 단계         |
      | 완성한 묶음을 최종 이름으로 옮기는 단계 |

  Scenario: 쓰기 실패 뒤 임시 폴더를 치우는 것까지 실패해도 최종 이름의 묶음은 생기지 않는다
    Given manifest.json을 쓰는 단계에서 쓰기가 실패하고 임시 폴더를 지우는 것도 실패하도록 주입했다
    And "받는 곳"에 이미 파일 "메모.txt"가 있다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 failed_write다
    And "받는 곳"에 "서비스 A 내보내기"라는 이름의 항목은 없고 "메모.txt"는 내용이 그대로다
    And "받는 곳"에 새로 남은 항목이 있다면 이름이 점으로 시작하는 임시 폴더 하나뿐이다
    And 시트는 열린 채 경고 기호와 함께 "고른 위치에 쓰지 못했습니다. 다른 위치를 골라 다시 시도하세요."를 보인다

  Scenario: 저장소를 읽지 못하면 묶음을 만들지 않고 다시 시도할 수 있게 알린다
    Given 저장소에서 revision 목록 읽기가 실패하도록 주입했다
    When "서비스 A"를 "받는 곳"으로 내보낸다
    Then 결과는 failed_read다
    And "받는 곳"은 비어 있다
    And 시트는 열린 채 경고 기호와 함께 "내보내지 못했습니다. 다시 시도하세요."를 보인다

  Scenario: 시트가 열린 사이 Board가 저장소에서 없어졌으면 묶음을 만들지 않는다
    Given "Board 내보내기" 시트를 연 뒤 저장소에 Project P1이 없다
    When '위치 선택…'을 누른다
    Then 결과는 rejected_project_not_found다
    And "받는 곳"은 비어 있고 시트는 "내보내지 못했습니다. 다시 시도하세요."를 보인다

  Scenario: 실패한 뒤 같은 시트에서 다시 시도해 성공할 수 있다
    Given manifest.json을 쓰는 단계에서 쓰기가 한 번 실패하도록 주입했다
    And "Board 내보내기" 시트가 열려 있다
    When '위치 선택…'을 누른다
    Then 실패 안내가 보이고 '취소'와 '위치 선택…'이 켜져 있다
    When '위치 선택…'을 다시 누른다
    Then "받는 곳" 안에 폴더 "서비스 A 내보내기" 하나만 생기고 실패 안내는 사라진다

  # ── 진행과 완료 ───────────────────────────────────────

  Scenario: 내보내는 중에는 버튼이 꺼지고 묶음은 하나만 생긴다
    Given "Board 내보내기" 시트가 열려 있고 쓰기가 끝나지 않도록 멈춰 두었다
    When '위치 선택…'을 누른다
    Then '취소'와 '위치 선택…'이 꺼져 있고 Return과 Esc도 동작하지 않는다
    And 완료 안내는 아직 보이지 않는다
    When 쓰기를 이어 가게 한다
    Then "받는 곳" 안에 묶음 폴더는 하나뿐이다

  Scenario: 성공한 뒤에만 완료를 알리고 Finder에서 묶음을 보일 수 있다
    Given "Board 내보내기" 시트가 열려 있다
    When '위치 선택…'을 눌러 내보내기가 성공한다
    Then 시트는 "내보냈습니다"와 묶음 폴더 이름 "서비스 A 내보내기"를 보이고 버튼은 'Finder에서 보기'와 '완료'다
    When 'Finder에서 보기'를 누른다
    Then Finder 표시 요청이 묶음 폴더 경로로 한 번 전달된다
    When '완료'를 누른다
    Then 시트가 닫히고 화면은 내보내기 전에 보던 구성 그대로다

  # ── 서비스 경계 ─────────────────────────────────────────

  Scenario Outline: 서비스는 내보내기 요청을 결정표 export_request_outcome으로 판정하고 첫 번째로 맞는 규칙의 outcome을 돌려준다
    Given project가 <project>, board_state가 <board_state>, records가 <records>, attachments가 <attachments>, destination_write가 <destination_write>다
    When 서비스에 내보내기를 요청한다
    Then outcome은 <outcome>이고 "받는 곳"에는 outcome이 exported일 때만 묶음 폴더 하나가 생기며 revision 수와 현재 revision은 늘 그대로다

    Examples:
      | project     | board_state | records     | attachments  | destination_write      | outcome                         |
      | not_found   | active      | readable    | available    | written                | rejected_project_not_found      |
      | read_failed | archived    | unreadable  | unavailable  | write_failed           | failed_read                     |
      | damaged     | active      | readable    | available    | written                | rejected_unreadable_record      |
      | found       | active      | read_failed | unavailable  | written                | failed_read                     |
      | found       | active      | unreadable  | unavailable  | written                | rejected_unreadable_record      |
      | found       | active      | readable    | check_failed | written                | failed_read                     |
      | found       | archived    | readable    | unavailable  | written                | rejected_attachment_unavailable |
      | found       | active      | readable    | available    | attachment_read_failed | failed_read                     |
      | found       | active      | readable    | available    | write_failed           | failed_write                    |
      | found       | active      | readable    | available    | written                | exported                        |
      | found       | archived    | readable    | available    | written                | exported                        |
