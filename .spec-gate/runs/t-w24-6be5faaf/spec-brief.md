# 명세 브리프: W24 Board 내보내기

## 1. 작업 항목

| task_id | title | route | acceptance_refs |
| --- | --- | --- | --- |
| W24 | Board 내보내기 | BOTH | A15 |

기준 문서:
- docs/PRD.md (fcd2f81c4802)
- docs/TECH_STACK.md (5bd8465b315c)

run_id: t-w24-6be5faaf

## 2. 승인된 명세

### .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature

```gherkin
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
```

### .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml

| rule_id | project | board_state | records | attachments | destination_write | outcome |
| --- | --- | --- | --- | --- | --- | --- |
| R1 | not_found | (blank) | (blank) | (blank) | (blank) | rejected_project_not_found |
| R2 | read_failed | (blank) | (blank) | (blank) | (blank) | failed_read |
| R3 | damaged | (blank) | (blank) | (blank) | (blank) | rejected_unreadable_record |
| R4 | (blank) | (blank) | read_failed | (blank) | (blank) | failed_read |
| R5 | (blank) | (blank) | unreadable | (blank) | (blank) | rejected_unreadable_record |
| R6 | (blank) | (blank) | (blank) | check_failed | (blank) | failed_read |
| R7 | (blank) | (blank) | (blank) | unavailable | (blank) | rejected_attachment_unavailable |
| R8 | (blank) | (blank) | (blank) | (blank) | attachment_read_failed | failed_read |
| R9 | (blank) | (blank) | (blank) | (blank) | write_failed | failed_write |
| R10 | (blank) | (blank) | (blank) | (blank) | written | exported |

셀 맵

| project | board_state | records | attachments | destination_write | rule_id |
| --- | --- | --- | --- | --- | --- |
| found | active | readable | available | written | R10 |
| found | active | readable | available | attachment_read_failed | R8 |
| found | active | readable | available | write_failed | R9 |
| found | active | readable | unavailable | written | R7 |
| found | active | readable | unavailable | attachment_read_failed | R7 |
| found | active | readable | unavailable | write_failed | R7 |
| found | active | readable | check_failed | written | R6 |
| found | active | readable | check_failed | attachment_read_failed | R6 |
| found | active | readable | check_failed | write_failed | R6 |
| found | active | unreadable | available | written | R5 |
| found | active | unreadable | available | attachment_read_failed | R5 |
| found | active | unreadable | available | write_failed | R5 |
| found | active | unreadable | unavailable | written | R5 |
| found | active | unreadable | unavailable | attachment_read_failed | R5 |
| found | active | unreadable | unavailable | write_failed | R5 |
| found | active | unreadable | check_failed | written | R5 |
| found | active | unreadable | check_failed | attachment_read_failed | R5 |
| found | active | unreadable | check_failed | write_failed | R5 |
| found | active | read_failed | available | written | R4 |
| found | active | read_failed | available | attachment_read_failed | R4 |
| found | active | read_failed | available | write_failed | R4 |
| found | active | read_failed | unavailable | written | R4 |
| found | active | read_failed | unavailable | attachment_read_failed | R4 |
| found | active | read_failed | unavailable | write_failed | R4 |
| found | active | read_failed | check_failed | written | R4 |
| found | active | read_failed | check_failed | attachment_read_failed | R4 |
| found | active | read_failed | check_failed | write_failed | R4 |
| found | archived | readable | available | written | R10 |
| found | archived | readable | available | attachment_read_failed | R8 |
| found | archived | readable | available | write_failed | R9 |
| found | archived | readable | unavailable | written | R7 |
| found | archived | readable | unavailable | attachment_read_failed | R7 |
| found | archived | readable | unavailable | write_failed | R7 |
| found | archived | readable | check_failed | written | R6 |
| found | archived | readable | check_failed | attachment_read_failed | R6 |
| found | archived | readable | check_failed | write_failed | R6 |
| found | archived | unreadable | available | written | R5 |
| found | archived | unreadable | available | attachment_read_failed | R5 |
| found | archived | unreadable | available | write_failed | R5 |
| found | archived | unreadable | unavailable | written | R5 |
| found | archived | unreadable | unavailable | attachment_read_failed | R5 |
| found | archived | unreadable | unavailable | write_failed | R5 |
| found | archived | unreadable | check_failed | written | R5 |
| found | archived | unreadable | check_failed | attachment_read_failed | R5 |
| found | archived | unreadable | check_failed | write_failed | R5 |
| found | archived | read_failed | available | written | R4 |
| found | archived | read_failed | available | attachment_read_failed | R4 |
| found | archived | read_failed | available | write_failed | R4 |
| found | archived | read_failed | unavailable | written | R4 |
| found | archived | read_failed | unavailable | attachment_read_failed | R4 |
| found | archived | read_failed | unavailable | write_failed | R4 |
| found | archived | read_failed | check_failed | written | R4 |
| found | archived | read_failed | check_failed | attachment_read_failed | R4 |
| found | archived | read_failed | check_failed | write_failed | R4 |
| damaged | active | readable | available | written | R3 |
| damaged | active | readable | available | attachment_read_failed | R3 |
| damaged | active | readable | available | write_failed | R3 |
| damaged | active | readable | unavailable | written | R3 |
| damaged | active | readable | unavailable | attachment_read_failed | R3 |
| damaged | active | readable | unavailable | write_failed | R3 |
| damaged | active | readable | check_failed | written | R3 |
| damaged | active | readable | check_failed | attachment_read_failed | R3 |
| damaged | active | readable | check_failed | write_failed | R3 |
| damaged | active | unreadable | available | written | R3 |
| damaged | active | unreadable | available | attachment_read_failed | R3 |
| damaged | active | unreadable | available | write_failed | R3 |
| damaged | active | unreadable | unavailable | written | R3 |
| damaged | active | unreadable | unavailable | attachment_read_failed | R3 |
| damaged | active | unreadable | unavailable | write_failed | R3 |
| damaged | active | unreadable | check_failed | written | R3 |
| damaged | active | unreadable | check_failed | attachment_read_failed | R3 |
| damaged | active | unreadable | check_failed | write_failed | R3 |
| damaged | active | read_failed | available | written | R3 |
| damaged | active | read_failed | available | attachment_read_failed | R3 |
| damaged | active | read_failed | available | write_failed | R3 |
| damaged | active | read_failed | unavailable | written | R3 |
| damaged | active | read_failed | unavailable | attachment_read_failed | R3 |
| damaged | active | read_failed | unavailable | write_failed | R3 |
| damaged | active | read_failed | check_failed | written | R3 |
| damaged | active | read_failed | check_failed | attachment_read_failed | R3 |
| damaged | active | read_failed | check_failed | write_failed | R3 |
| damaged | archived | readable | available | written | R3 |
| damaged | archived | readable | available | attachment_read_failed | R3 |
| damaged | archived | readable | available | write_failed | R3 |
| damaged | archived | readable | unavailable | written | R3 |
| damaged | archived | readable | unavailable | attachment_read_failed | R3 |
| damaged | archived | readable | unavailable | write_failed | R3 |
| damaged | archived | readable | check_failed | written | R3 |
| damaged | archived | readable | check_failed | attachment_read_failed | R3 |
| damaged | archived | readable | check_failed | write_failed | R3 |
| damaged | archived | unreadable | available | written | R3 |
| damaged | archived | unreadable | available | attachment_read_failed | R3 |
| damaged | archived | unreadable | available | write_failed | R3 |
| damaged | archived | unreadable | unavailable | written | R3 |
| damaged | archived | unreadable | unavailable | attachment_read_failed | R3 |
| damaged | archived | unreadable | unavailable | write_failed | R3 |
| damaged | archived | unreadable | check_failed | written | R3 |
| damaged | archived | unreadable | check_failed | attachment_read_failed | R3 |
| damaged | archived | unreadable | check_failed | write_failed | R3 |
| damaged | archived | read_failed | available | written | R3 |
| damaged | archived | read_failed | available | attachment_read_failed | R3 |
| damaged | archived | read_failed | available | write_failed | R3 |
| damaged | archived | read_failed | unavailable | written | R3 |
| damaged | archived | read_failed | unavailable | attachment_read_failed | R3 |
| damaged | archived | read_failed | unavailable | write_failed | R3 |
| damaged | archived | read_failed | check_failed | written | R3 |
| damaged | archived | read_failed | check_failed | attachment_read_failed | R3 |
| damaged | archived | read_failed | check_failed | write_failed | R3 |
| not_found | active | readable | available | written | R1 |
| not_found | active | readable | available | attachment_read_failed | R1 |
| not_found | active | readable | available | write_failed | R1 |
| not_found | active | readable | unavailable | written | R1 |
| not_found | active | readable | unavailable | attachment_read_failed | R1 |
| not_found | active | readable | unavailable | write_failed | R1 |
| not_found | active | readable | check_failed | written | R1 |
| not_found | active | readable | check_failed | attachment_read_failed | R1 |
| not_found | active | readable | check_failed | write_failed | R1 |
| not_found | active | unreadable | available | written | R1 |
| not_found | active | unreadable | available | attachment_read_failed | R1 |
| not_found | active | unreadable | available | write_failed | R1 |
| not_found | active | unreadable | unavailable | written | R1 |
| not_found | active | unreadable | unavailable | attachment_read_failed | R1 |
| not_found | active | unreadable | unavailable | write_failed | R1 |
| not_found | active | unreadable | check_failed | written | R1 |
| not_found | active | unreadable | check_failed | attachment_read_failed | R1 |
| not_found | active | unreadable | check_failed | write_failed | R1 |
| not_found | active | read_failed | available | written | R1 |
| not_found | active | read_failed | available | attachment_read_failed | R1 |
| not_found | active | read_failed | available | write_failed | R1 |
| not_found | active | read_failed | unavailable | written | R1 |
| not_found | active | read_failed | unavailable | attachment_read_failed | R1 |
| not_found | active | read_failed | unavailable | write_failed | R1 |
| not_found | active | read_failed | check_failed | written | R1 |
| not_found | active | read_failed | check_failed | attachment_read_failed | R1 |
| not_found | active | read_failed | check_failed | write_failed | R1 |
| not_found | archived | readable | available | written | R1 |
| not_found | archived | readable | available | attachment_read_failed | R1 |
| not_found | archived | readable | available | write_failed | R1 |
| not_found | archived | readable | unavailable | written | R1 |
| not_found | archived | readable | unavailable | attachment_read_failed | R1 |
| not_found | archived | readable | unavailable | write_failed | R1 |
| not_found | archived | readable | check_failed | written | R1 |
| not_found | archived | readable | check_failed | attachment_read_failed | R1 |
| not_found | archived | readable | check_failed | write_failed | R1 |
| not_found | archived | unreadable | available | written | R1 |
| not_found | archived | unreadable | available | attachment_read_failed | R1 |
| not_found | archived | unreadable | available | write_failed | R1 |
| not_found | archived | unreadable | unavailable | written | R1 |
| not_found | archived | unreadable | unavailable | attachment_read_failed | R1 |
| not_found | archived | unreadable | unavailable | write_failed | R1 |
| not_found | archived | unreadable | check_failed | written | R1 |
| not_found | archived | unreadable | check_failed | attachment_read_failed | R1 |
| not_found | archived | unreadable | check_failed | write_failed | R1 |
| not_found | archived | read_failed | available | written | R1 |
| not_found | archived | read_failed | available | attachment_read_failed | R1 |
| not_found | archived | read_failed | available | write_failed | R1 |
| not_found | archived | read_failed | unavailable | written | R1 |
| not_found | archived | read_failed | unavailable | attachment_read_failed | R1 |
| not_found | archived | read_failed | unavailable | write_failed | R1 |
| not_found | archived | read_failed | check_failed | written | R1 |
| not_found | archived | read_failed | check_failed | attachment_read_failed | R1 |
| not_found | archived | read_failed | check_failed | write_failed | R1 |
| read_failed | active | readable | available | written | R2 |
| read_failed | active | readable | available | attachment_read_failed | R2 |
| read_failed | active | readable | available | write_failed | R2 |
| read_failed | active | readable | unavailable | written | R2 |
| read_failed | active | readable | unavailable | attachment_read_failed | R2 |
| read_failed | active | readable | unavailable | write_failed | R2 |
| read_failed | active | readable | check_failed | written | R2 |
| read_failed | active | readable | check_failed | attachment_read_failed | R2 |
| read_failed | active | readable | check_failed | write_failed | R2 |
| read_failed | active | unreadable | available | written | R2 |
| read_failed | active | unreadable | available | attachment_read_failed | R2 |
| read_failed | active | unreadable | available | write_failed | R2 |
| read_failed | active | unreadable | unavailable | written | R2 |
| read_failed | active | unreadable | unavailable | attachment_read_failed | R2 |
| read_failed | active | unreadable | unavailable | write_failed | R2 |
| read_failed | active | unreadable | check_failed | written | R2 |
| read_failed | active | unreadable | check_failed | attachment_read_failed | R2 |
| read_failed | active | unreadable | check_failed | write_failed | R2 |
| read_failed | active | read_failed | available | written | R2 |
| read_failed | active | read_failed | available | attachment_read_failed | R2 |
| read_failed | active | read_failed | available | write_failed | R2 |
| read_failed | active | read_failed | unavailable | written | R2 |
| read_failed | active | read_failed | unavailable | attachment_read_failed | R2 |
| read_failed | active | read_failed | unavailable | write_failed | R2 |
| read_failed | active | read_failed | check_failed | written | R2 |
| read_failed | active | read_failed | check_failed | attachment_read_failed | R2 |
| read_failed | active | read_failed | check_failed | write_failed | R2 |
| read_failed | archived | readable | available | written | R2 |
| read_failed | archived | readable | available | attachment_read_failed | R2 |
| read_failed | archived | readable | available | write_failed | R2 |
| read_failed | archived | readable | unavailable | written | R2 |
| read_failed | archived | readable | unavailable | attachment_read_failed | R2 |
| read_failed | archived | readable | unavailable | write_failed | R2 |
| read_failed | archived | readable | check_failed | written | R2 |
| read_failed | archived | readable | check_failed | attachment_read_failed | R2 |
| read_failed | archived | readable | check_failed | write_failed | R2 |
| read_failed | archived | unreadable | available | written | R2 |
| read_failed | archived | unreadable | available | attachment_read_failed | R2 |
| read_failed | archived | unreadable | available | write_failed | R2 |
| read_failed | archived | unreadable | unavailable | written | R2 |
| read_failed | archived | unreadable | unavailable | attachment_read_failed | R2 |
| read_failed | archived | unreadable | unavailable | write_failed | R2 |
| read_failed | archived | unreadable | check_failed | written | R2 |
| read_failed | archived | unreadable | check_failed | attachment_read_failed | R2 |
| read_failed | archived | unreadable | check_failed | write_failed | R2 |
| read_failed | archived | read_failed | available | written | R2 |
| read_failed | archived | read_failed | available | attachment_read_failed | R2 |
| read_failed | archived | read_failed | available | write_failed | R2 |
| read_failed | archived | read_failed | unavailable | written | R2 |
| read_failed | archived | read_failed | unavailable | attachment_read_failed | R2 |
| read_failed | archived | read_failed | unavailable | write_failed | R2 |
| read_failed | archived | read_failed | check_failed | written | R2 |
| read_failed | archived | read_failed | check_failed | attachment_read_failed | R2 |
| read_failed | archived | read_failed | check_failed | write_failed | R2 |

### .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.vectors.yaml

벡터 파일 (§4에 반영)

## 3. Test obligations

| obligation_id | kind | description | acceptance_refs | source |
| --- | --- | --- | --- | --- |
| W24-file-menu-opens-sheet | scenario | 파일 메뉴 'Board 내보내기…'가 시트를 열고 부제(Board 이름)·경로 포함 안내·'취소'/'위치 선택…'을 보이며 아무것도 쓰지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#파일 메뉴 'Board 내보내기…'를 고르면 경로가 들어간다는 안내가 있는 시트가 열리고 아무것도 쓰지 않는다 |
| W24-file-menu-placement | scenario | 'Board 내보내기…'는 '보관 해제' 뒤 구분선 다음 단독 그룹이고 단축키가 없다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#파일 메뉴 'Board 내보내기…'는 '보관 해제' 뒤 구분선 다음에 홀로 있고 단축키가 없다 |
| W24-entry-enablement | scenario | 메뉴 항목의 켜짐 조건 열 가지(현재/과거/비교 중/보관/현재 구성 읽기 실패는 켜짐, Board 없음/다른 시트/이 시트/위치 선택 창은 꺼짐) |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#'Board 내보내기…'는 Board를 고른 상태이고 다른 시트가 없을 때 켜진다 |
| W24-sheet-cancel-writes-nothing | scenario | '취소'는 위치 선택 창을 열지 않고 아무것도 쓰지 않은 채 시트를 닫는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#시트에서 '취소'하면 아무것도 쓰지 않고 닫힌다 |
| W24-chooser-cancel-returns-to-sheet | scenario | 위치 선택 창이 떠 있는 동안 시트는 내려가 있고, 취소하면 같은 내용의 시트로 돌아오며 실패 안내 없이 아무것도 쓰지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#위치 선택 창에서 취소하면 시트로 돌아오고 아무것도 쓰지 않는다 |
| W24-export-phase-blocks-commands | scenario | 시트가 열려 있거나 위치 선택 창이 떠 있는 동안 구성 편집·Board 상태 변경·다른 시트를 여는 명령과 ⌘N이 동작하지 않고 revision이 늘지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#시트가 열려 있거나 위치 선택 창이 떠 있는 동안 구성 편집과 다른 시트 명령은 동작하지 않는다 |
| W24-sheet-keyboard-accessibility | scenario | Return은 '위치 선택…', Esc는 '취소', VoiceOver 순서, 열린 동안 재진입 없음 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#시트의 키보드와 접근성: Return은 '위치 선택…', Esc는 '취소'다 |
| W24-export-writes-bundle | scenario | 고른 위치 안에 '<Board 이름> 내보내기' 폴더 하나가 생기고 manifest.json과 attachments 폴더만 있으며 format·formatVersion·exportedAt이 맞다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#위치를 고르면 그 안에 새 폴더 묶음이 생기고 manifest.json과 attachments 폴더가 들어 있다 |
| W24-manifest-project-fields | scenario | project는 ID·생성 시각·현재 revision ID를 저장된 값 그대로 담고 없는 보관 시각·출처는 키를 두지 않는다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#manifest의 project는 ID·생성 시각·현재 revision 포인터를 저장된 값 그대로 담는다 |
| W24-manifest-origin | scenario | 출처가 있는 Board는 origin의 종류·원본 Project ID·원본 revision ID를 그대로 담는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#출처가 있는 Board는 origin의 종류·원본 Project ID·원본 revision ID를 그대로 담는다 |
| W24-manifest-revisions-complete | scenario | revisions는 모든 revision을 순번 순서로 담고 id·기록 시각·원인·복원 출처·당시 이름·구성 기록 버전·Node 목록을 그대로 옮기며 이름·버전은 snapshot 안의 값과 같다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#manifest의 revisions는 모든 revision을 순번 순서로 담고 원인·복원 출처·당시 Board 이름을 그대로 옮긴다 |
| W24-manifest-snapshot-preserves-unknown | scenario | snapshot은 용도와 앱이 모르는 용도 값·모르는 키를 값까지 그대로 남긴다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#구성 기록의 용도와 앱이 모르는 키는 snapshot에 그대로 남는다 |
| W24-manifest-references-without-access-data | scenario | references는 어느 revision이든 쓰인 참조를 모두 담고(종류·최초 경로·마지막 확인 경로) 접근 정보는 담지 않는다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#manifest의 references는 어느 revision이든 쓰인 참조를 모두 담고 접근 정보는 담지 않는다 |
| W24-manifest-references-scope | scenario | 다른 Board와 함께 쓰는 참조는 담고 이 Board가 쓰지 않는 참조는 담지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#다른 Board와 함께 쓰는 참조도 담고, 이 Board가 쓰지 않는 참조는 담지 않는다 |
| W24-manifest-checkpoints | scenario | checkpoints는 id·연결 revision·제목·진행 메모(줄바꿈 포함)·다음 할 일·저장 시각을 그대로 담는다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#manifest의 checkpoints는 연결 revision·제목·진행 메모·다음 할 일·저장 시각을 그대로 담는다 |
| W24-minimal-board-empty-lists | scenario | revision 하나·참조 0개·체크포인트 0개인 Board는 references와 checkpoints를 빈 목록으로 담은 묶음이 된다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#revision 하나뿐이고 참조와 체크포인트가 없는 Board는 빈 목록을 담은 묶음이 된다 |
| W24-checkpoint-scope-by-revision | scenario | 다른 Board의 체크포인트와 어느 revision에도 연결되지 않은 체크포인트는 묶음에 들어가지 않고 내보내기를 막지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#다른 Board의 체크포인트와 어느 revision에도 연결되지 않은 체크포인트는 묶음에 들어가지 않고 내보내기를 막지 않는다 |
| W24-zero-attachments-bundle-shape | scenario | 첨부가 없으면 attachments 폴더는 비어 있고 체크포인트마다 빈 attachments 목록을 담는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#첨부가 하나도 없으면 attachments 폴더는 비어 있고 체크포인트마다 빈 attachments 목록을 담는다 |
| W24-attachments-copied-bytes | scenario | 첨부 이미지는 '<첨부 ID>.png\|jpg' 이름으로 바이트 그대로 복사되고 manifest가 묶음 안 경로·형식·크기·순서를 담으며 원본은 그대로다 | A15 | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#첨부 이미지는 내용 그대로 attachments 폴더에 복사되고 manifest가 묶음 안 경로로 가리킨다 |
| W24-manifest-times-lossless | scenario | 시각은 저장된 값과 정확히 같은 값으로 읽히고 1밀리초 미만 차이의 앞뒤 순서가 유지된다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#시각은 저장된 값을 잃지 않고 담는다 |
| W24-manifest-deterministic | scenario | 같은 Board를 같은 시각에 두 번 내보내면 manifest.json의 바이트가 같다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#같은 Board를 같은 시각에 두 번 내보내면 manifest.json의 바이트가 같다 |
| W24-bundle-folder-name | scenario | 묶음 폴더 이름은 Board 이름에서 만들고('/'·':'는 '-', 제어 문자는 공백, 앞쪽 점 제거, 비면 'Board') 이미 있는 이름이면 2, 3…을 붙여 기존 항목을 덮어쓰지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#묶음 폴더 이름은 Board 이름에서 만들고 이미 있는 항목을 덮어쓰지 않는다 |
| W24-bundle-folder-name-length | scenario | 긴 Board 이름은 글자 경계에서 200바이트 이하로 잘라 폴더 이름이 255바이트를 넘지 않고 manifest의 이름은 자르지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#긴 Board 이름은 묶음 폴더 이름이 파일 이름 한도를 넘지 않게 잘라 쓴다 |
| W24-archived-board-exports | scenario | 보관된 Board도 내보내고 manifest가 보관 시각을 담으며 보관 상태는 그대로다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#보관된 Board도 내보낼 수 있고 manifest가 보관 시각을 담는다 |
| W24-past-mode-exports-whole-board | scenario | 과거 구성을 보는 중에도 Board 전체(모든 revision, 현재 revision 포인터)를 내보내고 보던 화면은 그대로다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#과거 구성을 보는 중에 내보내도 Board 전체를 내보낸다 |
| W24-export-changes-nothing-in-store | scenario | 내보내기는 revision을 만들지 않고 저장소의 레코드 수·내용과 참조의 접근 정보·마지막 확인 경로를 바꾸지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#내보내기는 revision을 만들지 않고 저장소를 바꾸지 않는다 |
| W24-export-no-target-access | scenario | 내보내기는 접근 정보를 해석하거나 연결 대상에 접근하지 않고 원본이 그대로이며 쓰기 위치 접근을 접근 정보로 저장하지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#내보내기는 연결 대상을 읽거나 바꾸지 않고 쓰기 위치 접근을 저장하지 않는다 |
| W24-unreadable-record-rejects | scenario | 손상된 구성 기록·지원하지 않는 버전·없는 참조 레코드·해석할 수 없는 원인이나 참조 종류·손상된 출처 칸·이 Board의 것이 아닌 현재 revision 포인터나 복원 출처·구성 기록과 다른 이름 칸이나 버전 칸이 하나라도 있으면 rejected_unreadable_record로 묶음을 만들지 않고 시트에서 알린다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#읽을 수 없는 기록이 하나라도 있으면 묶음을 만들지 않는다 |
| W24-attachment-unavailable-rejects | scenario | 첨부 파일 없음·크기 불일치·저장 폴더 밖 경로·허용하지 않는 형식이면 rejected_attachment_unavailable로 묶음을 만들지 않고 시트에서 알린다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#첨부 이미지를 그대로 옮길 수 없으면 묶음을 만들지 않는다 |
| W24-attachment-check-failure | scenario | 첨부 파일의 상태를 확인할 수 없으면 failed_read로 묶음을 만들지 않고 다시 시도하라고 알린다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#첨부 파일의 상태를 확인할 수 없으면 묶음을 만들지 않고 다시 시도할 수 있게 알린다 |
| W24-attachment-source-read-failure | scenario | 복사 중 첨부 원본을 읽지 못하면 failed_read이고 고른 위치에 새 항목이 남지 않으며 고른 위치 탓으로 알리지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#복사하는 중에 첨부 원본을 읽지 못하면 고른 위치 탓으로 알리지 않고 아무것도 남기지 않는다 |
| W24-write-failure-leaves-nothing | scenario | 폴더 만들기·첨부 쓰기·manifest 쓰기·최종 이름으로 옮기기 중 실패하면 failed_write이고 고른 위치에 새 항목이 남지 않으며 기존 항목은 그대로다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#쓰는 중에 실패하면 고른 위치에 아무것도 남기지 않는다 |
| W24-cleanup-failure-no-final-bundle | scenario | 쓰기 실패 뒤 임시 폴더 정리까지 실패해도 failed_write이고 최종 이름의 묶음은 생기지 않으며 남는 것은 점으로 시작하는 임시 폴더 하나뿐이다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#쓰기 실패 뒤 임시 폴더를 치우는 것까지 실패해도 최종 이름의 묶음은 생기지 않는다 |
| W24-read-failure | scenario | 저장소 읽기가 실패하면 failed_read로 묶음을 만들지 않고 다시 시도하라고 알린다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#저장소를 읽지 못하면 묶음을 만들지 않고 다시 시도할 수 있게 알린다 |
| W24-project-missing | scenario | 시트를 연 뒤 Board가 저장소에서 없어졌으면 rejected_project_not_found로 묶음을 만들지 않는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#시트가 열린 사이 Board가 저장소에서 없어졌으면 묶음을 만들지 않는다 |
| W24-failure-then-retry-succeeds | scenario | 실패 뒤 같은 시트에서 다시 시도해 성공하면 묶음 하나가 생기고 실패 안내가 사라진다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#실패한 뒤 같은 시트에서 다시 시도해 성공할 수 있다 |
| W24-single-export-while-busy | scenario | 내보내는 중에는 버튼·Return·Esc가 동작하지 않고 완료 안내가 없으며 묶음은 하나만 생긴다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#내보내는 중에는 버튼이 꺼지고 묶음은 하나만 생긴다 |
| W24-success-state-and-reveal | scenario | 성공한 뒤에만 '내보냈습니다'와 묶음 폴더 이름을 보이고 'Finder에서 보기'가 묶음 경로로 표시 요청을 보내며 '완료'가 시트를 닫는다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#성공한 뒤에만 완료를 알리고 Finder에서 묶음을 보일 수 있다 |
| W24-service-outcome-follows-table | scenario | 서비스는 요청을 결정표 export_request_outcome의 첫 번째로 맞는 규칙으로 판정하고 exported일 때만 묶음이 생기며 revision은 늘 그대로다 |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/task-W24.feature#서비스는 내보내기 요청을 결정표 export_request_outcome으로 판정하고 첫 번째로 맞는 규칙의 outcome을 돌려준다 |
| W24-export_request_outcome-R1 | decision-rule | Board가 저장소에 없으면 rejected_project_not_found |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R1 |
| W24-export_request_outcome-R2 | decision-rule | Board 읽기가 실패하면 failed_read |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R2 |
| W24-export_request_outcome-R3 | decision-rule | Board 레코드가 손상되어 읽을 수 없으면 rejected_unreadable_record |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R3 |
| W24-export_request_outcome-R4 | decision-rule | revision·체크포인트·참조 읽기가 실패하면 failed_read |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R4 |
| W24-export_request_outcome-R5 | decision-rule | 읽을 수 없는 기록이나 끊어진 관계가 있으면 rejected_unreadable_record |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R5 |
| W24-export_request_outcome-R6 | decision-rule | 첨부 상태를 확인할 수 없으면 failed_read |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R6 |
| W24-export_request_outcome-R7 | decision-rule | 옮길 수 없는 첨부가 있으면 rejected_attachment_unavailable |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R7 |
| W24-export_request_outcome-R8 | decision-rule | 복사 중 첨부 원본을 읽지 못하면 failed_read |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R8 |
| W24-export_request_outcome-R9 | decision-rule | 고른 위치에 쓰지 못하면 failed_write(임시 폴더 정리 성공 여부와 무관) |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R9 |
| W24-export_request_outcome-R10 | decision-rule | 읽기·확인·쓰기가 모두 되면 exported(보관된 Board 포함) |  | .spec-gate/runs/t-w24-6be5faaf/specs/revision-2/W24.decision.yaml#R10 |

## 4. 결정 벡터

### export_request_outcome

| rule_id | obligation_id | inputs | expected |
| --- | --- | --- | --- |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=readable, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=active, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=readable, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=available, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=available, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=written | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_project_not_found |
| R1 | W24-export_request_outcome-R1 | project=not_found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=rejected_project_not_found |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=readable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=active, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=readable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=available, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=available, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=unavailable, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=check_failed, destination_write=written | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R2 | W24-export_request_outcome-R2 | project=read_failed, board_state=archived, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=readable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=active, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=readable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R3 | W24-export_request_outcome-R3 | project=damaged, board_state=archived, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=available, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=available, destination_write=write_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=unavailable, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=check_failed, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=active, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=available, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=available, destination_write=write_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=unavailable, destination_write=write_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=written | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R4 | W24-export_request_outcome-R4 | project=found, board_state=archived, records=read_failed, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=active, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=available, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=available, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=available, destination_write=write_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=unavailable, destination_write=write_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=written | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=attachment_read_failed | outcome=rejected_unreadable_record |
| R5 | W24-export_request_outcome-R5 | project=found, board_state=archived, records=unreadable, attachments=check_failed, destination_write=write_failed | outcome=rejected_unreadable_record |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=active, records=readable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=active, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=active, records=readable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=archived, records=readable, attachments=check_failed, destination_write=written | outcome=failed_read |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=archived, records=readable, attachments=check_failed, destination_write=attachment_read_failed | outcome=failed_read |
| R6 | W24-export_request_outcome-R6 | project=found, board_state=archived, records=readable, attachments=check_failed, destination_write=write_failed | outcome=failed_read |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=active, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_attachment_unavailable |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=active, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_attachment_unavailable |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=active, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_attachment_unavailable |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=archived, records=readable, attachments=unavailable, destination_write=written | outcome=rejected_attachment_unavailable |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=archived, records=readable, attachments=unavailable, destination_write=attachment_read_failed | outcome=rejected_attachment_unavailable |
| R7 | W24-export_request_outcome-R7 | project=found, board_state=archived, records=readable, attachments=unavailable, destination_write=write_failed | outcome=rejected_attachment_unavailable |
| R8 | W24-export_request_outcome-R8 | project=found, board_state=active, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R8 | W24-export_request_outcome-R8 | project=found, board_state=archived, records=readable, attachments=available, destination_write=attachment_read_failed | outcome=failed_read |
| R9 | W24-export_request_outcome-R9 | project=found, board_state=active, records=readable, attachments=available, destination_write=write_failed | outcome=failed_write |
| R9 | W24-export_request_outcome-R9 | project=found, board_state=archived, records=readable, attachments=available, destination_write=write_failed | outcome=failed_write |
| R10 | W24-export_request_outcome-R10 | project=found, board_state=active, records=readable, attachments=available, destination_write=written | outcome=exported |
| R10 | W24-export_request_outcome-R10 | project=found, board_state=archived, records=readable, attachments=available, destination_write=written | outcome=exported |

## 5. 결정

| question_id | question | answer | recommended_default | followed_recommendation |
| --- | --- | --- | --- | --- |
| Q-W24-1 | 읽을 수 없는 기록이 하나라도 있는 Board의 내보내기를 어떻게 처리하는가? | A: 전체 거부 | A | true |
| Q-W24-2 | 묶음의 참조 항목에 접근 정보(북마크 데이터)를 넣는가? | A: 넣지 않음 | A | true |

결정 기록:
- docs/decisions/0039-export-bundle-format-and-refusals.md

## 6. Non-blocking notes

- F-W24-20 (W24): 묶음 형식 버전 1의 일부가 assumption에만 있고 어떤 Then도 고정하지 않는다. 시각을 다른 기준(1970 기준 초)이나 잃지 않는 다른 표현으로 써도 W24-manifest-times-lossless가 통과하고, UUID를 소문자로 써도, references·checkpoints를 저장소가 돌려준 순서대로 써도 현재 obligation이 모두 통과한다 (W24-manifest-deterministic은 같은 저장소를 두 번 읽으므로 정렬 규칙을 증명하지 않는다). 키 이름과 값의 의미는 시나리오가 고정하므로 수용 경계는 유효하지만, W25가 같은 계약을 읽으므로 구현이 이 세 가지를 assumption대로 따르는지는 테스트가 따로 잡아야 한다.
- F-W24-21 (W24): W24-export-phase-blocks-commands가 나열한 명령 가운데 '이 구성으로 복원…'·'이 구성으로 새 Board 만들기…'는 현재 구성에서, '보관 해제'는 보관되지 않은 Board에서 내보내기와 관계없이 꺼져 있다. 시나리오가 현재 구성·보관되지 않은 Board에서만 시작하므로, 내보내기 진행 구간이 이 세 명령을 끄지 않는 구현도 통과한다. 과거 구성과 보관된 Board는 내보내기가 켜지는 상태라 실제로 도달한다. 구성 편집 명령과 '체크포인트 저장…'·'Board 이름 변경…'·'Board 보관'·⌘N은 Background 상태에서 켜져 있던 것이라 제대로 증명된다.
- F-W24-22 (W24): 진행 구간에 켜 두는 '열기'와 '상태 새로고침'은 참조의 접근 정보와 마지막 확인 경로를 갱신할 수 있으므로 '저장 내용이 바뀌지 않는다'는 문장은 revision·체크포인트·Project에만 맞는다. 묶음에는 갱신 전이나 후의 마지막 확인 경로 가운데 하나가 들어가고 둘 다 유효한 값이라 어떤 보장도 깨지지 않는다. W24-export-changes-nothing-in-store는 내보내기 자신이 바꾸지 않는다는 것을 단언하므로 영향이 없다.
- F-W24-23 (W24): 이전 finding의 처리 상태. F-W24-12는 닫혔다: 체크포인트 소속 규칙(연결 revision이 이 Board의 revision인 것)이 assumption과 records 정의에 있고, 양립하지 않던 거부 행이 빠졌으며, 다른 Board의 체크포인트와 연결이 끊어진 체크포인트가 묶음에 들지 않고 내보내기를 막지 않는다는 시나리오가 생겼다. 이 규칙은 저장소가 Board의 체크포인트를 고르는 방식과 같다. F-W24-13(위치 선택 창 구간의 켜짐 조건과 차단), F-W24-14(이름 칸·버전 칸이 구성 기록과 다르면 unreadable, 같은 저장 단위에서 같은 값으로 쓰므로 정상 기록을 거부하지 않는다), F-W24-15(이 Board 밖을 가리키는 복원 출처는 unreadable, origin은 0005에 따라 확인하지 않는다), F-W24-16(정리 실패 시 결과와 보장)도 닫혔고, 수정이 만든 모순은 찾지 못했다(F-W24-21만 남는다). 결정표는 선언된 값 안에서 빈 칸이 없고 규칙 10개 모두 이기는 칸이 있으며, 읽어서 얻는 입력마다 실패 값(read_failed, check_failed, attachment_read_failed, write_failed)과 규칙이 있다. 서비스 경계 예시 11행은 표의 계산 결과와 일치한다.
- F-W24-24 (W24): 두 답의 반영은 맞다. 접근 정보는 묶음에 없고(키 집합과 base64 문자열 부재로 확인) 경로 두 가지는 들어가며, 읽을 수 없는 기록과 옮길 수 없는 첨부는 묶음을 만들지 않는다. 거부 범위는 질문이 든 예보다 넓지만(지원하지 않는 버전, 해석할 수 없는 원인·참조 종류, 끊어진 포인터, 이름·버전 불일치, 첨부 크기·형식 불일치) 모두 저장소가 읽기를 거부하거나 가져오기가 거부할 묶음이 되는 경우라 답의 취지 안이다. 0039에 이 범위를 적어 둔다. W25 게이트가 이어받을 것: (1) 해석은 되지만 트리 규칙을 어기는 구성 기록은 내보내지고 가져오기에서 거부된다. (2) 기준 문서의 schema version이 formatVersion과 snapshotSchemaVersion 둘로 나뉜다. (3) 앱이 모르는 칸을 가져온 뒤 저장소에 남길지는 W25가 정한다. 그 밖에 남는 관찰: 서비스 경계 예시·규칙별 obligation·개별 실패 시나리오가 같은 판정을 세 번 적는다. 실행 위치와 로그 규칙은 obligation 없이 구현 리뷰로만 확인된다. rejected_project_not_found의 문구가 '다시 시도하세요'인데 다시 시도해도 결과가 같다(W20~W22와 같은 처리라 그대로 둔다).

## 7. 검증 계약

모든 테스트의 이름 또는 태그에 그 테스트가 증명하는 obligation_id를 포함한다. /spec-cycle:verify 가 이 문자열을 찾는다.
