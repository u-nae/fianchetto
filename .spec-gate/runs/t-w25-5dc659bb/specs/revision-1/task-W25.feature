@task-W25
Feature: W25 Board 가져오기
  파일 메뉴 'Board 가져오기…'로 W24가 내보낸 폴더 묶음(manifest.json과 attachments/, 형식 버전 1, 0039)을 골라 새 Board로 만든다(PRD §6-I, A15·A16).
  기존 Board를 덮어쓰지 않는다. Project·Node·Revision·Checkpoint·ResourceReference·첨부의 ID를 모두 새로 만들고 내부 관계와 Node의 이력상 동일성을 유지한다.
  원본 ID는 새 Board의 출처(origin)로만 남는다(0005). 원본 이력을 그대로 옮긴 뒤 원인 '가져오기' 기록 하나를 더해 현재 구성으로 삼는다(Q-W25-1).
  가져오기 전에 형식·관계·구성 규칙·첨부를 모두 확인하고, 하나라도 맞지 않으면 아무것도 만들지 않는다. 기존 데이터·묶음 폴더·연결 대상은 바뀌지 않는다.
  접근 정보는 묶음에 없으므로(0039) 가져온 Bishop은 '권한 필요'로 보이고(Q-W25-3), '다시 선택…'으로 기록 없이 접근 정보를 채운다(Q-W25-2).
  보관된 Board를 내보낸 묶음도 보관되지 않은 Board로 가져온다(Q-W25-4). 오류 상태를 색만으로 구분하지 않는다.

  Background:
    Given 묶음 폴더 "서비스 A 내보내기"가 있고 그 manifest는 형식 버전 1이며 Board(Project ID P1, 보관 시각 없음, 출처 없음)의 revision이 다음과 같다
      | 순번 | 원인            | 구성                                                                                   |
      | 1   | created        | Board 이름 "서비스 A", 비어 있음                                                             |
      | 2   | addLinkedItems | 최상위에 Bishop 폴더 "backend"(Node N1, 참조 R1, 당시 경로 /dev/api, 용도 code)와 Wing "개발"(Node N2) |
      | 3   | addWebLink     | "개발" 아래에 웹 링크 "명세"(Node N3, https://example.com/spec)                                |
      | 4   | replaceTarget  | "backend"의 대상이 참조 R2(당시 경로 /dev/api-v2)가 되었다                                         |
      | 5   | restored       | 순번 2의 구성으로 복원했다(복원 출처는 순번 2 revision의 ID)                                         |
    And 묶음의 현재 revision은 순번 5다
    And 묶음의 참조 R1은 종류 folder, 최초 경로 /dev/api, 마지막 확인 경로 /dev/api-moved 이고 참조 R2는 종류 folder, 최초 경로 /dev/api-v2, 마지막 확인 경로가 없다
    And 묶음의 체크포인트가 다음과 같다
      | 이름 | 연결 revision | 제목      | 진행 메모              | 다음 할 일          | 첨부                                              |
      | C1  | 순번 3        | 1차 완료   | 로그인 흐름\n정리함      | 토큰 갱신 확인        | X1(attachments/X1.png, image/png, 1,024바이트, 순서 0) |
      | C2  | 순번 4        | 교체 후    |                      |                    | 없음                                              |
    And 묶음 폴더의 attachments 폴더에는 1,024바이트 파일 "X1.png"가 있다
    And 앱 저장소에는 Board "기존"(revision 2개, 참조 1개, 체크포인트 1개)이 있고 첨부 저장 폴더는 비어 있다
    And 폴더 선택 창은 "서비스 A 내보내기"를 돌려준다
    And 주입 시계는 시각 T로 고정되어 있고 T는 묶음의 모든 revision 기록 시각과 체크포인트 저장 시각보다 늦다
    And 묶음의 모든 revision의 구성 기록 버전은 2다
    And /dev/api, /dev/api-moved, /dev/api-v2는 이 Mac에 없다

  # ── 진입 ─────────────────────────────────────────────

  Scenario: 파일 메뉴 'Board 가져오기…'는 'Board 내보내기…' 바로 다음에 있고 단축키가 없다
    Then 파일 메뉴에서 'Board 내보내기…' 바로 다음 항목은 'Board 가져오기…'이고 둘 사이에 구분선이 없다
    And 'Board 가져오기…' 뒤에 다른 앱 항목이 없다
    And 'Board 가져오기…'에는 단축키가 없다

  Scenario Outline: 'Board 가져오기…'는 Board 목록이 보이고 시트·확인 창·선택 창이 하나도 열려 있지 않을 때 켜진다
    Given <상태>
    Then 파일 메뉴 'Board 가져오기…'는 <켜짐>이다

    Examples:
      | 상태                                               | 켜짐 |
      | Board "기존"의 현재 구성을 보고 있다                       | 켜짐 |
      | 고른 Board가 없다                                      | 켜짐 |
      | 저장소에 Board가 하나도 없다                              | 켜짐 |
      | Board "기존"의 과거 구성을 보고 있다                       | 켜짐 |
      | Board "기존"의 두 구성을 비교하고 있다                      | 켜짐 |
      | Board "기존"이 보관되어 있고 그 Board를 보고 있다             | 켜짐 |
      | 체크포인트를 골라 조회 패널이 보이고 있다                    | 켜짐 |
      | 저장소를 여는 중이다                                    | 꺼짐 |
      | 저장소 복구 화면이 보이고 있다                             | 꺼짐 |
      | Board 목록을 읽지 못해 오류를 보이고 있다                    | 꺼짐 |
      | 'Board 만들기' 시트가 열려 있다                            | 꺼짐 |
      | "체크포인트 저장" 시트가 열려 있다                           | 꺼짐 |
      | 복원 확인 시트가 열려 있다                                | 꺼짐 |
      | '이 구성으로 새 Board 만들기' 시트가 열려 있다               | 꺼짐 |
      | 연결 대상 변경 확인 창이 떠 있다                            | 꺼짐 |
      | 이름 변경·이동·제거 확인 창이 떠 있다                        | 꺼짐 |
      | "Board 내보내기" 시트가 열려 있거나 그 위치 선택 창이 떠 있다   | 꺼짐 |
      | "Board 가져오기"의 폴더 선택 창이 떠 있다                   | 꺼짐 |
      | "Board 가져오기" 시트가 열려 있다                          | 꺼짐 |

  Scenario: 'Board 가져오기…'를 고르면 시트 없이 폴더 선택 창이 뜬다
    When 파일 메뉴 'Board 가져오기…'를 실행한다
    Then 폴더만 고를 수 있는 선택 창이 뜨고 확인 버튼은 '가져오기'다
    And 선택 창이 떠 있는 동안 "Board 가져오기" 시트는 보이지 않는다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

  Scenario: 폴더 선택 창에서 취소하면 아무것도 바뀌지 않고 시트도 뜨지 않는다
    Given 폴더 선택 창은 취소를 돌려준다
    When 파일 메뉴 'Board 가져오기…'를 실행한다
    Then "Board 가져오기" 시트는 열리지 않고 안내도 보이지 않는다
    And 저장소의 레코드 수와 Board 목록, 첨부 저장 폴더는 그대로다
    And 파일 메뉴 'Board 가져오기…'는 다시 켜져 있다

  Scenario Outline: 폴더 선택 창이 떠 있거나 시트가 열려 있는 동안 구성 편집과 다른 시트 명령은 동작하지 않는다
    Given Board "기존"의 현재 구성을 보고 있다
    When <가져오기 상태>
    Then 구성 편집, Bishop·Wing·웹 링크 추가, 연결 대상 변경, '다시 선택…', 체크포인트 저장, 이 구성으로 복원, 이 구성으로 새 Board 만들기, Board 이름 변경, Board 보관·보관 해제, Board 만들기(⌘N), 'Board 내보내기…' 명령은 꺼져 있다
    And 그 명령의 동작을 직접 호출해도 선택 창이나 시트가 뜨지 않고 "기존"의 revision 수는 2 그대로다
    And 열기, Finder에서 보기, 상태 새로고침, 보기 메뉴 명령은 그대로다

    Examples:
      | 가져오기 상태                                  |
      | "Board 가져오기"의 폴더 선택 창이 떠 있다           |
      | "Board 가져오기" 시트가 진행 표시를 보이고 있다       |
      | "Board 가져오기" 시트가 실패 안내를 보이고 있다       |
      | "Board 가져오기" 시트가 완료를 보이고 있다           |

  Scenario: 폴더 선택 창이 떠 있는 사이 저장소가 닫히면 가져오지 않는다
    Given "Board 가져오기"의 폴더 선택 창이 떠 있다
    When 저장소가 닫힌 뒤 선택 창이 "서비스 A 내보내기"를 돌려준다
    Then 가져오기 서비스는 호출되지 않고 "Board 가져오기" 시트는 열리지 않는다
    And 첨부 저장 폴더는 비어 있다

  # ── 진행과 결과 표시 ────────────────────────────────────

  Scenario: 폴더를 고르면 진행 중인 시트가 열리고 끝나기 전에는 닫을 수 없다
    Given 가져오기가 끝나지 않도록 붙잡아 두었다
    When 파일 메뉴 'Board 가져오기…'를 실행해 "서비스 A 내보내기"를 고른다
    Then 선택 창이 닫힌 뒤 "Board 가져오기" 시트가 열리고 진행 표시(접근성 이름 '가져오는 중')가 보인다
    And 시트의 버튼은 모두 꺼져 있고 Esc로 닫히지 않는다
    And '가져왔습니다'는 보이지 않는다

  @A15
  Scenario: 가져오기가 끝나면 시트가 완료를 알리고 새 Board가 선택된다
    Given Board "기존"의 과거 구성을 보고 있다
    When 파일 메뉴 'Board 가져오기…'를 실행해 "서비스 A 내보내기"를 고른다
    Then 결과는 imported다
    And 시트는 확인 기호와 함께 '가져왔습니다'를 보이고 그 아래에 Board 이름 "서비스 A"를 보인다
    And 시트는 "연결한 파일과 폴더 1개는 '다시 선택…'으로 다시 연결해야 열 수 있습니다."를 보인다
    And 시트의 버튼은 기본 버튼 '완료' 하나다
    And Board 목록에 "서비스 A"가 더해져 선택되어 있고 가운데 영역은 그 Board의 현재 구성을 보인다
    And '완료'를 누르면 시트가 닫히고 편집 명령이 다시 켜진다

  Scenario: 완료 표시는 저장이 성공한 뒤에만 보인다
    Given 저장소 커밋이 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 시트는 '가져왔습니다'를 보이지 않는다
    And Board 목록과 선택은 가져오기 전과 같다

  Scenario: 현재 구성에 Bishop이 없는 Board를 가져오면 재연결 안내를 보이지 않는다
    Given 묶음의 현재 revision 구성에 Bishop이 없다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 시트는 '가져왔습니다'와 Board 이름을 보이고 다시 연결하라는 안내는 보이지 않는다

  Scenario Outline: 가져오지 못하면 시트가 경고 기호와 이유를 보이고 다른 폴더를 고를 수 있다
    Given 가져오기 결과가 <결과>가 되도록 준비했다
    When 파일 메뉴 'Board 가져오기…'를 실행해 폴더를 고른다
    Then "Board 가져오기" 시트는 경고 기호와 함께 "<문구>"를 보인다
    And 시트의 버튼은 '닫기'와 기본 버튼 '다른 폴더 선택…'이고 둘 다 켜져 있다
    And Board 목록과 선택은 가져오기 전과 같다

    Examples:
      | 결과                             | 문구                                              |
      | rejected_not_a_bundle           | 고른 폴더는 Fianchetto에서 내보낸 폴더가 아닙니다.           |
      | rejected_unsupported_version    | 이 버전의 Fianchetto에서 열 수 없는 형식입니다.              |
      | rejected_damaged_bundle         | 내보낸 내용이 손상되어 가져오지 못했습니다.                   |
      | rejected_attachment_unavailable | 첨부 이미지가 없거나 손상되어 가져오지 못했습니다.              |
      | failed_read                     | 고른 폴더를 읽지 못했습니다. 다시 시도하세요.                 |
      | failed_save                     | 가져온 내용을 저장하지 못했습니다. 다시 시도하세요.             |

  Scenario: 실패한 뒤 '다른 폴더 선택…'으로 다시 골라 성공할 수 있다
    Given 폴더 선택 창은 처음에 빈 폴더를, 다음에 "서비스 A 내보내기"를 돌려준다
    When 파일 메뉴 'Board 가져오기…'를 실행한다
    Then 시트는 "고른 폴더는 Fianchetto에서 내보낸 폴더가 아닙니다."를 보인다
    When '다른 폴더 선택…'을 누른다
    Then 선택 창이 떠 있는 동안 시트는 내려가 있고, 선택 창이 닫히면 시트가 진행 표시로 다시 열린다
    And 결과는 imported이고 시트는 실패 안내 없이 '가져왔습니다'를 보인다
    And 새 Board는 하나만 생겼다

  Scenario: 실패한 뒤 '다른 폴더 선택…'의 선택 창을 취소하면 같은 실패 안내로 돌아온다
    Given 시트가 "고른 폴더는 Fianchetto에서 내보낸 폴더가 아닙니다."를 보이고 있다
    And 폴더 선택 창은 취소를 돌려준다
    When '다른 폴더 선택…'을 누른다
    Then 시트가 같은 실패 안내와 '닫기'·'다른 폴더 선택…'으로 다시 열린다
    And 저장소의 레코드 수는 그대로다

  Scenario: 실패 시트의 키보드와 접근성: Return은 '다른 폴더 선택…', Esc는 '닫기'다
    Given "Board 가져오기" 시트가 실패 안내를 보이고 있다
    Then Return은 '다른 폴더 선택…'을, Esc는 '닫기'를 실행한다
    And 실패 안내(식별자 import-error)는 기호와 글자가 한 요소로 읽히고 VoiceOver 순서는 제목, 안내, '닫기', '다른 폴더 선택…'이다

  Scenario: 완료 시트의 키보드와 접근성: Return과 Esc는 모두 '완료'다
    Given "Board 가져오기" 시트가 완료를 보이고 있다
    Then Return과 Esc는 모두 '완료'를 실행한다
    And 완료 제목(식별자 import-done-title)은 기호와 글자가 한 요소로 읽히고 VoiceOver 순서는 제목, Board 이름, 재연결 안내, '완료'다

  # ── 새 Board의 내용(A15) ────────────────────────────────

  @A15
  Scenario: 가져오면 새 Board 하나가 생기고 기존 Board는 그대로다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 imported다
    And 저장소의 Board는 "기존"과 "서비스 A" 둘이다
    And 새 Board의 Project ID는 P1이 아닌 새 ID이고 생성 시각은 T이며 보관되어 있지 않다
    And "기존"의 revision·참조·체크포인트 레코드는 가져오기 전과 값이 같다

  Scenario: 새 Board의 출처는 원본 Project ID와 원본의 현재 revision ID를 가리킨다
    When "서비스 A 내보내기"를 가져온다
    Then 새 Board의 출처는 종류 import, 원본 Project ID P1, 원본 revision ID는 묶음의 순번 5 revision ID다
    And 새 Board의 어떤 레코드도 P1이나 묶음의 revision ID를 자기 ID로 쓰지 않는다

  Scenario: 묶음에 출처가 있어도 새 Board의 출처는 이번 가져오기를 가리킨다
    Given 묶음의 project에 출처(종류 duplicate, 원본 Project ID P0, 원본 revision ID V0)가 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 출처는 종류 import, 원본 Project ID P1, 원본 revision ID는 묶음의 현재 revision ID다

  Scenario: 보관된 Board를 내보낸 묶음도 보관되지 않은 Board로 가져온다
    Given 묶음의 project에 보관 시각이 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board는 보관되어 있지 않고 Board 목록의 보관되지 않은 쪽에 보인다

  @A15
  Scenario: 원본 이력은 순번·기록 시각·원인·당시 Board 이름 그대로 새 revision ID로 옮겨진다
    When "서비스 A 내보내기"를 가져온다
    Then 새 Board의 순번 1~5 revision은 묶음의 같은 순번 revision과 기록 시각, 원인, 당시 Board 이름, 구성 기록 버전이 같다
    And 순번 1~5 revision의 ID는 서로 다르고 묶음의 어느 ID와도 다르다
    And 순번 5 revision의 복원 출처는 새 Board의 순번 2 revision ID다

  @A15
  Scenario: 원본 이력 뒤에 원인 '가져오기' 기록 하나가 더해져 현재 구성이 된다
    When "서비스 A 내보내기"를 가져온다
    Then 새 Board의 revision은 6개이고 순번 6의 원인은 imported, 기록 시각은 T다
    And 순번 6의 구성은 새 Board의 순번 5 구성과 Node ID까지 같고 복원 출처는 없다
    And 순번 6의 구성 기록 버전은 칸과 구성 기록 안의 값 모두 2다
    And 새 Board의 현재 revision은 순번 6이다
    And 이력 탭에서 순번 6 행의 원인 문구는 '가져오기'다

  Scenario: 묶음의 현재 revision이 가장 큰 순번이 아니어도 '가져오기' 기록은 현재 revision의 구성을 쓴다
    Given 묶음의 현재 revision이 순번 3이다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 순번 6 구성은 새 Board의 순번 3 구성과 같고 현재 revision은 순번 6이다

  Scenario: 버전 1 구성 기록은 버전 1 그대로 옮겨지고 새로 더하는 '가져오기' 기록은 버전 2로 쓴다
    Given 묶음의 순번 1~5 revision이 모두 구성 기록 버전 1이고(칸과 구성 기록 안의 값 모두 1) 어느 Node에도 용도가 없다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 순번 1~5 revision의 구성 기록 버전은 칸과 구성 기록 안의 값 모두 1이다
    And 순번 6('가져오기')의 구성 기록 버전은 칸과 구성 기록 안의 값 모두 2이고 Node 목록은 순번 5와 같다
    And 순번 5와 순번 6 구성을 비교하면 차이가 없다

  Scenario: 버전 1과 버전 2 구성 기록이 섞인 묶음은 revision마다 제 버전을 유지한다
    Given 묶음의 순번 1~3 revision은 구성 기록 버전 1이고 순번 4~5는 버전 2다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 순번 1~3은 버전 1, 순번 4~6은 버전 2다

  @A15
  Scenario: 같은 원본 Node는 모든 revision에서 같은 새 ID를 받고 부모 관계가 새 ID로 이어진다
    When "서비스 A 내보내기"를 가져온다
    Then N1이던 "backend"는 새 Board의 순번 2, 3, 4, 5, 6 구성에서 같은 새 Node ID를 가진다
    And N1, N2, N3은 서로 다른 새 ID를 받고 그 ID는 묶음의 어느 ID와도 다르다
    And 순번 3 구성에서 "명세"의 부모는 "개발"의 새 Node ID다
    And 순번 3과 순번 4 구성을 비교하면 "backend"는 대상이 바뀐 같은 항목으로 나온다

  @A15
  Scenario: 구성의 이름·종류·순서·URL·당시 경로·용도는 그대로 옮겨진다
    When "서비스 A 내보내기"를 가져온다
    Then 새 Board의 각 revision 구성은 묶음의 같은 순번 구성과 Node의 이름, 종류, 형제 순서, URL, 당시 경로, 용도가 같다
    And 순번 2 구성의 "backend"는 용도 code, 당시 경로 /dev/api다

  Scenario: 앱이 모르는 용도 값과 모르는 칸은 가져온 뒤에도 구성 기록에 남는다
    Given 묶음의 순번 2 구성에서 "backend"의 용도가 앱이 모르는 값 "blueprint"이고 Node에 모르는 칸 futureField(값은 배열을 담은 객체)가 있다
    And 그 구성 기록의 최상위에도 모르는 칸 futureNote가 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 순번 2 구성 기록에는 용도 "blueprint", futureField, futureNote가 값까지 그대로 있다
    And 그 Board를 다시 내보내면 묶음의 순번 2 snapshot에도 그 값들이 그대로 있다

  @A15
  Scenario: 참조는 새 ID의 레코드로 만들어지고 종류와 경로를 그대로 가지며 접근 정보가 없다
    When "서비스 A 내보내기"를 가져온다
    Then 저장소에 참조 레코드 2개가 더해지고 그 ID는 R1, R2와 다르다
    And R1이던 참조는 종류 folder, 최초 경로 /dev/api, 마지막 확인 경로 /dev/api-moved 이고 접근 정보가 없다
    And R2이던 참조는 종류 folder, 최초 경로 /dev/api-v2, 마지막 확인 경로가 없고 접근 정보가 없다
    And 순번 2, 3, 5, 6 구성의 "backend"는 R1이던 새 참조를, 순번 4 구성의 "backend"는 R2이던 새 참조를 가리킨다
    And "기존"의 참조 레코드는 그대로다

  Scenario: 어느 revision에서도 쓰이지 않는 참조는 가져오지 않는다
    Given 묶음의 references에 어느 revision의 Node도 가리키지 않는 참조 R9가 더 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 저장소에 더해진 참조 레코드는 2개다

  @A15
  Scenario: 체크포인트는 새 ID로 옮겨지고 대응하는 새 revision에 연결된다
    When "서비스 A 내보내기"를 가져온다
    Then 새 Board의 체크포인트는 2개이고 그 ID는 C1, C2와 다르다
    And C1이던 체크포인트는 새 Board의 순번 3 revision에 연결되고 제목 "1차 완료", 진행 메모 "로그인 흐름\n정리함", 다음 할 일 "토큰 갱신 확인", 저장 시각이 묶음과 같다
    And C2이던 체크포인트는 새 Board의 순번 4 revision에 연결되고 진행 메모와 다음 할 일이 비어 있다
    And 이력 탭의 행 순서는 원본 Board와 같고 맨 위에 '가져오기' 행이 하나 더 있다

  Scenario: 가져온 시각보다 늦게 저장된 체크포인트가 묶음에 있으면 이력 탭에서 그 행은 '가져오기' 행 위에 온다
    Given 주입 시계의 시각 T가 C2의 저장 시각보다 이르고 C1의 저장 시각보다 늦다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 imported이고 C2이던 체크포인트의 저장 시각은 묶음 그대로다
    And 이력 탭에서 C2이던 체크포인트 행은 '가져오기' 행(순번 6) 위에 있고 C1이던 체크포인트 행은 그 아래 원본과 같은 자리에 있다
    And C2이던 체크포인트는 여전히 순번 4 revision에 연결되어 있다

  @A15
  Scenario: 첨부 파일은 첨부 저장 폴더로 복사되고 묶음 폴더가 없어져도 남는다
    When "서비스 A 내보내기"를 가져온다
    Then C1이던 체크포인트의 첨부는 1개이고 그 ID는 X1과 다르며 형식 image/png, 크기 1,024바이트, 순서 0이다
    And 첨부 저장 폴더에 파일 하나가 생기고 이름은 "<새 첨부 ID>.png"이며 바이트가 묶음의 "X1.png"와 같다
    And 첨부 레코드의 상대 경로는 그 파일을 가리킨다
    And 묶음 폴더 "서비스 A 내보내기"를 지운 뒤에도 그 첨부 파일은 그대로다

  Scenario: 한 체크포인트의 첨부 여러 개는 순서 값 순서대로 옮겨진다
    Given C1의 첨부가 X2(attachments/X2.jpg, image/jpeg, 순서 1)와 X1(순서 0)의 순으로 적혀 있고 두 파일이 모두 있다
    When 그 묶음을 가져온다
    Then C1이던 체크포인트의 첨부는 X1이던 것, X2이던 것의 순서다
    And 첨부 저장 폴더에 ".png" 파일 하나와 ".jpg" 파일 하나가 생긴다

  Scenario: revision 하나뿐이고 참조·체크포인트·첨부가 없는 묶음도 가져온다
    Given 묶음에 revision이 순번 1 하나뿐이고 references와 checkpoints가 빈 목록이며 attachments 폴더가 비어 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 revision은 순번 1(created)과 순번 2(imported) 둘이고 참조와 체크포인트는 더해지지 않는다
    And 첨부 저장 폴더는 비어 있다

  Scenario: 첨부가 없는 묶음은 attachments 폴더가 없어도 가져온다
    Given 묶음의 체크포인트에 첨부가 없고 묶음 폴더에 attachments 폴더가 없다
    When 그 묶음을 가져온다
    Then 결과는 imported다

  Scenario: 형식이 정하지 않은 칸이 manifest에 있어도 무시하고 가져온다
    Given manifest의 최상위와 project, revision, 참조, 체크포인트 항목에 형식 버전 1이 정하지 않은 칸이 하나씩 더 있다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 revision은 6개다

  @A15
  Scenario: 실제 내보내기로 만든 묶음을 가져오면 이력·체크포인트·첨부·관계가 원본과 같은 모양이다
    Given Board "서비스 A"를 W24 내보내기로 빈 폴더에 내보냈다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 새 Board의 순번 1~5 이력, 체크포인트, 첨부, 참조는 원본 Board와 ID만 다르고 값과 관계가 같다
    And 원본 Board "서비스 A"의 레코드는 가져오기 전과 값이 같다

  Scenario: 같은 묶음을 두 번 가져오면 서로 독립된 Board 두 개가 생긴다
    When "서비스 A 내보내기"를 가져오고 한 번 더 가져온다
    Then 저장소에 "서비스 A"라는 이름의 Board가 둘 있고 두 Board의 Project·revision·참조·체크포인트·첨부 ID는 하나도 겹치지 않는다
    And 두 Board의 출처는 모두 원본 Project ID P1을 가리킨다
    And 첨부 저장 폴더에는 파일이 둘 있다

  # ── 원본 불변과 재연결 표시 ──────────────────────────────

  @A15
  Scenario: 가져오기는 연결 대상과 묶음 폴더를 건드리지 않고 경로가 없어도 가져온다
    Given 임시 폴더에 실제 폴더 "targets/api"가 있고 묶음의 참조 R1의 경로가 그 폴더를 가리킨다
    When 그 묶음을 가져온다
    Then 결과는 imported다
    And 가져오는 동안 "targets/api"와 /dev/api-v2에 대한 파일 접근 호출과 접근 정보 만들기·해석 호출은 없다
    And "targets/api"의 내용과 묶음 폴더의 모든 파일은 바이트와 수정 시각이 가져오기 전과 같다
    And 가져오는 동안의 쓰기는 앱 저장소와 첨부 저장 폴더 안에서만 일어난다

  @A15
  Scenario: 가져온 Bishop은 '권한 필요'로 보이고 그 밖의 항목은 상태 표시가 없다
    Given "서비스 A 내보내기"를 가져왔다
    When 새 Board의 현재 구성을 본다
    Then "backend"는 자물쇠 기호와 문구 '권한 필요'로 보인다
    And Wing "개발"에는 상태 표시가 없다
    And 순번 4의 과거 구성을 보면 그 구성의 "backend"도 '권한 필요'로 보인다
    And "기존"의 Bishop 상태는 가져오기 전과 같다

  Scenario: 접근 정보가 없는 참조의 상태는 대상이 그 경로에 실제로 있어도 '권한 필요'다
    Given 임시 폴더에 실제 폴더 "targets/api"가 있고 묶음의 참조 R1의 경로가 그 폴더를 가리킨다
    And 그 묶음을 가져왔다
    When 새 Board에서 상태 새로고침을 한다
    Then "backend"는 '권한 필요'로 보이고 '정상'이나 '대상 없음'으로 보이지 않는다

  # ── 재연결(Q-W25-2) ────────────────────────────────────

  @A15
  Scenario: 접근 정보가 없는 Bishop을 '다시 선택…'하면 확인 창과 새 기록 없이 접근 정보가 채워진다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    And 임시 폴더에 실제 폴더 "here/api"가 있고 대상 선택 창은 그 폴더를 돌려준다
    When "backend"에서 '다시 선택…'을 실행한다
    Then 연결 대상 변경 확인 창은 뜨지 않는다
    And 새 Board의 revision은 6개 그대로이고 현재 revision도 순번 6 그대로다
    And "backend"가 가리키는 참조의 ID는 그대로이고 접근 정보가 생겼으며 마지막 확인 경로는 "here/api"의 경로다
    And 그 참조의 최초 경로는 /dev/api 그대로이고 구성의 당시 경로도 /dev/api 그대로다
    And "backend"는 상태 표시 없이 정상으로 보이고 '열기'로 열 수 있다

  Scenario: 접근 정보가 없는 Bishop의 열기와 Finder에서 보기는 '권한 필요' 안내를 보이고 대상에 접근하지 않는다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    When "backend"에서 '열기'를 실행한다
    Then "열지 못했습니다. 상태: 권한 필요" 안내가 보이고 실행기는 호출되지 않는다
    When "backend"에서 'Finder에서 보기'를 실행한다
    Then "열지 못했습니다. 상태: 권한 필요" 안내가 보이고 Finder 표시는 호출되지 않는다
    And 새 Board의 revision 수와 참조 레코드는 그대로다

  Scenario: '다시 선택…'의 대상 선택 창을 취소하면 아무것도 바뀌지 않는다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    And 대상 선택 창은 취소를 돌려준다
    When "backend"에서 '다시 선택…'을 실행한다
    Then "backend"가 가리키는 참조는 접근 정보가 없는 그대로이고 '권한 필요'로 보인다
    And 안내는 보이지 않고 새 Board의 revision 수는 그대로다

  Scenario: 접근 정보가 없는 Bishop의 '연결 대상 변경…'은 기존대로 확인을 거쳐 새 참조와 기록을 만든다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    And 대상 선택 창은 실제 폴더 "here/api"를 돌려준다
    When "backend"에서 '연결 대상 변경…'을 실행한다
    Then 연결 대상 변경 확인 창이 "같은 대상인지 확인할 수 없어 연결 대상 변경으로 기록됩니다."와 함께 뜬다
    When 확인한다
    Then 새 Board의 revision은 7개이고 순번 7의 원인은 replaceTarget이며 "backend"는 새 참조를 가리킨다
    And R1이던 참조는 접근 정보가 없는 그대로이고 순번 2의 과거 구성의 "backend"는 '권한 필요'다

  Scenario: 채운 접근 정보는 같은 참조를 쓰는 과거 구성에서도 쓰인다
    Given 새 Board의 현재 구성에서 "backend"를 "here/api"로 다시 선택했다
    When 순번 2의 과거 구성을 본다
    Then 그 구성의 "backend"는 정상으로 보인다
    And 순번 4의 과거 구성의 "backend"(R2이던 참조)는 여전히 '권한 필요'다

  Scenario: 과거 구성에만 남은 참조도 과거 화면의 '다시 선택…'으로 접근 정보를 채운다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 순번 4 과거 구성을 보고 있다
    And 대상 선택 창은 실제 폴더 "here/api-v2"를 돌려준다
    When "backend"에서 '다시 선택…'을 실행한다
    Then R2이던 참조에 접근 정보가 생기고 그 구성의 "backend"는 정상으로 보인다
    And 새 Board의 revision 수와 현재 revision, 순번 4 구성의 내용은 그대로다
    And "과거 구성에서는 같은 대상의 접근만 복구할 수 있습니다." 안내는 보이지 않는다

  Scenario: 보관한 Board에서도 접근 정보가 없는 Bishop은 '다시 선택…'으로 채운다
    Given "서비스 A 내보내기"를 가져온 뒤 새 Board를 보관했다
    And 대상 선택 창은 실제 폴더 "here/api"를 돌려준다
    When "backend"에서 '다시 선택…'을 실행한다
    Then "backend"가 가리키는 참조에 접근 정보가 생기고 "보관된 Board는 바꿀 수 없습니다." 안내는 보이지 않는다
    And 새 Board의 revision 수는 그대로다

  Scenario Outline: 고른 대상에 연결할 수 없으면 접근 정보를 채우지 않는다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    And 대상 선택 창은 <고른 대상>을 돌려준다
    When "backend"에서 '다시 선택…'을 실행한다
    Then "backend"가 가리키는 참조는 접근 정보가 없는 그대로이고 '권한 필요'로 보인다
    And 새 Board의 revision 수는 그대로이고 <안내>

    Examples:
      | 고른 대상                          | 안내                                              |
      | 폴더가 아닌 파일 "here/readme.md"     | "연결 대상을 바꾸지 못했습니다." 안내가 보인다                                        |
      | 접근 정보를 만들 수 없는 폴더 "locked" | "연결하지 못한 항목이 있어 아무것도 추가하지 않았습니다: locked" 안내가 보인다            |

  Scenario: 접근 정보를 저장하지 못하면 채우지 않고 저장 실패를 알린다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    And 참조의 접근 정보 저장이 실패하도록 주입했다
    When "backend"에서 '다시 선택…'으로 실제 폴더 "here/api"를 고른다
    Then "저장하지 못했습니다. 다시 시도하세요." 안내가 보인다
    And "backend"가 가리키는 참조는 접근 정보가 없는 그대로이고 '권한 필요'로 보인다

  Scenario: 접근 정보를 채운 뒤의 '다시 선택…'은 기존 규칙을 따른다
    Given 새 Board의 현재 구성에서 "backend"를 "here/api"로 다시 선택했다
    When "backend"에서 '다시 선택…'으로 다른 실제 폴더 "here/other"를 고른다
    Then 연결 대상 변경 확인 창이 뜬다
    And 확인하기 전에는 revision이 늘지 않는다

  Scenario: 접근 정보가 있는 참조의 '다시 선택…'은 달라지지 않는다
    Given Board "기존"의 Bishop "자료"는 접근 정보가 있는 참조를 가리킨다
    When "자료"에서 '다시 선택…'으로 다른 대상을 고른다
    Then 연결 대상 변경 확인 창이 뜨고 "자료"의 참조는 확인 전까지 그대로다

  # ── 거부와 실패(A16) ────────────────────────────────────

  @A16
  Scenario Outline: 내보낸 묶음이 아닌 폴더는 가져오지 않는다
    Given 고른 폴더는 <폴더 상태>
    When 그 폴더를 가져온다
    Then 결과는 rejected_not_a_bundle이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 폴더 상태                                                     |
      | 비어 있다                                                     |
      | manifest.json이 없고 다른 파일만 있다                             |
      | "manifest.json"이라는 이름의 폴더가 있다                           |
      | manifest.json이 묶음 밖의 파일을 가리키는 심볼릭 링크다                |
      | manifest.json의 최상위가 배열이다                                 |
      | manifest.json에 format 칸이 없다                                |
      | manifest.json의 format이 "com.example.other"다                 |
      | "서비스 A 내보내기"를 담은 상위 폴더다                               |

  @A16
  Scenario Outline: 이 앱이 읽지 못하는 새 형식은 가져오지 않는다
    Given 묶음의 <칸>이 <값>이다
    When 그 묶음을 가져온다
    Then 결과는 rejected_unsupported_version이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 칸                                  | 값 |
      | formatVersion                      | 2  |
      | formatVersion                      | 99 |
      | 순번 3 revision의 snapshotSchemaVersion | 3  |

  @A16
  Scenario Outline: 형식을 어긴 manifest는 가져오지 않는다
    Given manifest.json이 <어긴 내용>
    When 그 묶음을 가져온다
    Then 결과는 rejected_damaged_bundle이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 어긴 내용                                                  |
      | 중간에서 잘려 JSON으로 해석되지 않는다                            |
      | 빈 파일이다                                                |
      | format은 맞지만 formatVersion 칸이 없다                        |
      | format은 맞지만 formatVersion이 0이다                         |
      | format은 맞지만 formatVersion이 문자열 "1"이다                  |
      | format은 맞지만 formatVersion이 1.5다                         |
      | project 칸이 없다                                           |
      | revisions 칸이 목록이 아니다                                  |
      | checkpoints 칸이 없다                                       |
      | project.id가 UUID 형식 문자열이 아니다                          |
      | 순번 2 revision의 recordedAt이 문자열이다                       |
      | 순번 2 revision의 sequence가 2.5다                           |
      | 순번 2 revision의 snapshotSchemaVersion 칸이 0이다             |
      | 순번 2 revision의 snapshotSchemaVersion 칸이 -1이다            |
      | 순번 2 revision의 snapshotSchemaVersion 칸이 문자열 "2"다       |
      | 순번 2 revision에 snapshot 칸이 없다                          |
      | project.origin의 종류가 "copy"다                              |
      | project.origin에 원본 revision ID가 없다                       |
      | 체크포인트 C1의 첨부 X1에 byteCount 칸이 없다                    |

  @A16
  Scenario Outline: 관계나 기록이 맞지 않는 묶음은 가져오지 않는다
    Given 묶음의 manifest에서 <맞지 않는 내용>
    When 그 묶음을 가져온다
    Then 결과는 rejected_damaged_bundle이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 맞지 않는 내용                                                       |
      | revisions가 빈 목록이다                                                |
      | 현재 revision ID가 묶음의 어느 revision도 아니다                           |
      | 순번 3과 순번 4 revision의 ID가 같다                                     |
      | 순번 4 revision의 순번이 3이라 순번 3이 둘이다                             |
      | 순번 1 revision의 순번이 0이다                                          |
      | 순번 5 revision의 순번이 정수 최댓값(9223372036854775807)이다               |
      | 순번 3 revision의 snapshotSchemaVersion 칸은 2인데 snapshot 안의 버전이 3이다  |
      | 순번 3 revision의 snapshot 안에 버전 칸이 없다                             |
      | 순번 2 revision의 원인 문자열이 "sorted"다                                |
      | 순번 5 revision(restored)에 복원 출처가 없다                              |
      | 순번 5 revision의 복원 출처가 묶음의 어느 revision도 아니다                   |
      | 순번 3 revision(addWebLink)에 복원 출처가 있다                            |
      | 순번 3 revision의 snapshot에 nodes 칸이 없다                             |
      | 순번 3 revision의 snapshot 안의 버전이 1인데 snapshotSchemaVersion 칸은 2다 |
      | 순번 3 revision의 projectName 칸이 snapshot 안의 Board 이름과 다르다         |
      | 순번 4 구성의 "backend"가 references에 없는 참조 ID를 가리킨다               |
      | references에 같은 ID의 항목이 둘 있다                                    |
      | 참조 R1의 종류가 "volume"이다                                          |
      | 참조 R1의 종류가 file인데 그것을 가리키는 "backend"는 Bishop 폴더다           |
      | 참조 R1의 최초 경로가 빈 문자열이다                                       |
      | 참조 R1의 최초 경로가 "dev/api"(상대 경로)다                              |
      | 참조 R1의 마지막 확인 경로가 빈 문자열이다                                  |
      | 체크포인트 C1의 연결 revision ID가 묶음의 어느 revision도 아니다              |
      | 체크포인트 C1과 C2의 ID가 같다                                          |
      | 서로 다른 체크포인트의 첨부 둘이 같은 ID를 쓴다                              |
      | 체크포인트 C1의 첨부 둘의 순서 값이 같다                                   |
      | 순번 2에서 Wing인 "개발"의 Node ID가 순번 3에서는 웹 링크다                   |

  @A16
  Scenario Outline: 구성 규칙을 어긴 revision이 하나라도 있으면 가져오지 않는다
    Given 묶음의 <revision> 구성이 <위반>
    When 그 묶음을 가져온다
    Then 결과는 rejected_damaged_bundle이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | revision     | 위반                                                    |
      | 순번 3(과거)  | Wing 둘이 서로의 부모라 순환이 있다                           |
      | 순번 3(과거)  | "명세"의 부모 ID가 그 구성에 없는 Node다                       |
      | 순번 3(과거)  | "명세"의 부모가 Bishop 폴더 "backend"다                      |
      | 순번 3(과거)  | 같은 Node ID가 두 번 나온다                                 |
      | 순번 3(과거)  | 최상위 형제의 순서 값이 0, 2다                               |
      | 순번 2(과거)  | "backend"의 이름이 공백뿐이다                               |
      | 순번 2(과거)  | "backend"의 이름 앞에 공백이 있다                            |
      | 순번 2(과거)  | Bishop "backend"에 참조 ID가 없다                          |
      | 순번 2(과거)  | Bishop "backend"에 당시 경로가 없다                         |
      | 순번 2(과거)  | Wing "개발"에 참조 ID가 있다                                |
      | 순번 3(과거)  | 웹 링크 "명세"의 URL이 "example"이다                         |
      | 순번 3(과거)  | 웹 링크 "명세"에 URL이 없다                                 |
      | 순번 2(과거)  | Wing "개발"에 용도 code가 있다                              |
      | 순번 3(과거)  | 웹 링크 "명세"에 용도 document가 있다                         |
      | 순번 5(현재)  | Board 이름이 공백뿐이다                                     |
      | 순번 5(현재)  | Wing 둘이 서로의 부모라 순환이 있다                           |

  @A16
  Scenario Outline: 가져올 수 없는 첨부가 하나라도 있으면 가져오지 않는다
    Given 묶음에서 <첨부 상태>
    When 그 묶음을 가져온다
    Then 결과는 rejected_attachment_unavailable이다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 첨부 상태                                                              |
      | attachments 폴더에 "X1.png"가 없다                                       |
      | "X1.png"의 크기가 1,000바이트다                                          |
      | X1의 path가 "attachments/../../secret.png"이고 그 위치에 1,024바이트 파일이 있다 |
      | X1의 path가 "../X1.png"이고 그 위치에 1,024바이트 파일이 있다                 |
      | X1의 path가 절대 경로 "/tmp/X1.png"이고 그 위치에 1,024바이트 파일이 있다       |
      | X1의 path가 "X1.png"(attachments 밖, 묶음 폴더 바로 아래)이다                 |
      | X1의 path가 "attachments/sub/X1.png"이다                                |
      | X1의 path가 "attachments/./X1.png"이다                                  |
      | X1의 path가 "attachments//X1.png"이다                                   |
      | X1의 path가 "Attachments/X1.png"이다                                    |
      | X1의 path가 "attachments/"이다                                          |
      | X1의 path가 "attachments/.."이다                                        |
      | "X1.png"가 묶음 밖의 1,024바이트 파일을 가리키는 심볼릭 링크다                  |
      | attachments가 묶음 밖 폴더를 가리키는 심볼릭 링크다                           |
      | "X1.png"가 폴더다                                                      |
      | X1의 mediaType이 "image/gif"다                                         |
      | X1의 path가 "attachments/X1.jpg"이고 mediaType은 image/png다              |
      | X1의 path가 빈 문자열이다                                                |

  @A16
  Scenario: 첨부 상태를 확인할 수 없으면 가져오지 않고 다시 시도할 수 있게 알린다
    Given "X1.png"의 크기를 확인하는 호출이 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 failed_read다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

  @A16
  Scenario Outline: manifest.json을 확인하거나 읽는 호출이 실패하면 가져오지 않는다
    Given <호출>이 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 failed_read다
    And 저장소의 레코드 수와 첨부 저장 폴더는 그대로다

    Examples:
      | 호출                                        |
      | manifest.json이 있는지·어떤 종류인지 확인하는 호출 |
      | manifest.json을 읽는 호출                     |

  @A16
  Scenario: 거부된 요청은 앱 저장소와 첨부 저장 폴더에 쓰기를 시작하지 않는다
    Given 묶음의 순번 3 구성에 순환이 있고 체크포인트 C1의 첨부 파일은 정상이다
    When 그 묶음을 가져온다
    Then 결과는 rejected_damaged_bundle이다
    And 첨부 저장 폴더에 대한 쓰기 호출과 저장소 쓰기 호출은 한 번도 없다

  @A16
  Scenario: 저장소 커밋이 실패하면 새 Board가 생기지 않고 복사한 첨부도 남지 않는다
    Given 저장소 커밋이 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 failed_save다
    And 저장소의 Project·revision·참조·체크포인트 레코드 수는 가져오기 전과 같고 Board는 "기존" 하나다
    And 첨부 저장 폴더는 비어 있다
    And 저장소를 다시 열어도 "서비스 A"는 없다

  @A16
  Scenario Outline: 첨부를 복사하다 실패하면 새 Board가 생기지 않고 복사하던 파일도 남지 않는다
    Given C1의 첨부가 X1과 X2 둘이고 <실패 지점>에서 실패하도록 주입했다
    When 그 묶음을 가져온다
    Then 결과는 <결과>다
    And 저장소의 레코드 수는 가져오기 전과 같고 첨부 저장 폴더는 비어 있다

    Examples:
      | 실패 지점                          | 결과          |
      | 묶음의 X2 파일을 읽는 단계            | failed_read  |
      | X2를 첨부 저장 폴더에 쓰는 단계        | failed_save  |
      | 첨부 저장 폴더를 만드는 단계           | failed_save  |

  @A16
  Scenario: 실패 뒤 복사한 첨부를 지우는 것까지 실패해도 새 Board는 생기지 않는다
    Given 저장소 커밋이 실패하고 복사한 첨부 파일을 지우는 것도 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 결과는 failed_save다
    And 저장소의 레코드 수는 가져오기 전과 같다
    And 첨부 저장 폴더에 남은 파일이 있다면 어느 첨부 레코드도 가리키지 않는 파일뿐이다

  @A16
  Scenario Outline: 어떤 거부나 실패에서도 기존 Board·묶음 폴더·연결 대상은 그대로다
    Given 가져오기 결과가 <결과>가 되도록 준비했다
    And Board "기존"의 Bishop이 가리키는 실제 폴더가 임시 폴더에 있다
    When 그 묶음을 가져온다
    Then 결과는 <결과>다
    And "기존"의 Project·revision·참조(접근 정보·마지막 확인 경로 포함)·체크포인트 레코드는 값이 가져오기 전과 같다
    And 묶음 폴더의 모든 파일과 "기존"의 Bishop이 가리키는 실제 폴더는 바이트와 수정 시각이 가져오기 전과 같다
    And 저장소에 어느 Board에도 속하지 않는 revision·체크포인트·참조 레코드가 새로 생기지 않았다

    Examples:
      | 결과                             |
      | rejected_not_a_bundle           |
      | rejected_unsupported_version    |
      | rejected_damaged_bundle         |
      | rejected_attachment_unavailable |
      | failed_read                     |
      | failed_save                     |

  Scenario: 저장 실패 뒤 같은 시트에서 같은 폴더를 다시 골라 성공할 수 있다
    Given 저장소 커밋이 한 번 실패하도록 주입했다
    When "서비스 A 내보내기"를 가져온다
    Then 시트는 "가져온 내용을 저장하지 못했습니다. 다시 시도하세요."를 보인다
    When '다른 폴더 선택…'으로 "서비스 A 내보내기"를 다시 고른다
    Then 결과는 imported이고 새 Board는 하나이며 첨부 저장 폴더의 파일은 하나다

  # ── 서비스 경계와 규모 ──────────────────────────────────

  Scenario Outline: 서비스는 결정표 import_request_outcome의 순서대로 결과를 정한다
    Given manifest는 <manifest>, 기록은 <records>, 첨부는 <attachments>, 저장은 <commit>이 되도록 준비했다
    When 그 묶음을 가져온다
    Then 결과는 <outcome>이다

    Examples:
      | manifest            | records | attachments  | commit                  | outcome                         |
      | missing             | invalid | unavailable  | save_failed             | rejected_not_a_bundle           |
      | not_a_bundle        | invalid | check_failed | save_failed             | rejected_not_a_bundle           |
      | read_failed         | invalid | unavailable  | save_failed             | failed_read                     |
      | unsupported_version | invalid | unavailable  | save_failed             | rejected_unsupported_version    |
      | malformed           | invalid | unavailable  | save_failed             | rejected_damaged_bundle         |
      | readable            | invalid | unavailable  | save_failed             | rejected_damaged_bundle         |
      | readable            | invalid | check_failed | saved                   | rejected_damaged_bundle         |
      | readable            | valid   | check_failed | save_failed             | failed_read                     |
      | readable            | valid   | unavailable  | save_failed             | rejected_attachment_unavailable |
      | readable            | valid   | available    | attachment_read_failed  | failed_read                     |
      | readable            | valid   | available    | attachment_write_failed | failed_save                     |
      | readable            | valid   | available    | save_failed             | failed_save                     |
      | readable            | valid   | available    | saved                   | imported                        |

  Scenario: 새 형식 번호와 손상이 함께 있으면 형식 번호를 먼저 알린다
    Given 묶음의 formatVersion이 2이고 project 칸이 없다
    When 그 묶음을 가져온다
    Then 결과는 rejected_unsupported_version이다

  Scenario: revision이 1,000개인 묶음도 한 번의 저장 단위로 가져온다
    Given 묶음에 revision이 1,000개 있고 각 구성에 Node가 20개 있다
    When 그 묶음을 가져온다
    Then 결과는 imported이고 새 Board의 revision은 1,001개다
    And 저장소 커밋은 한 번이고 같은 원본 Node는 1,001개 구성에서 같은 새 ID를 가진다

  Scenario: 가져온 Board는 다른 Board와 같은 명령을 쓸 수 있다
    Given "서비스 A 내보내기"를 가져왔고 새 Board의 현재 구성을 보고 있다
    When 최상위에 Wing "새 묶음"을 더한다
    Then 새 Board의 revision은 7개이고 순번 7의 원인은 addGroup이다
    And 순번 6 이하의 구성과 "기존"은 그대로다
