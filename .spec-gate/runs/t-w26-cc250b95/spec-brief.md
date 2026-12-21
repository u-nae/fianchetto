# 명세 브리프: W26 성능 측정 데이터와 Release 측정

## 1. 작업 항목

| task_id | title | route | acceptance_refs |
| --- | --- | --- | --- |
| W26 | 성능 측정 데이터와 Release 측정 | GHERKIN | A17 |

기준 문서:
- docs/PRD.md (3b4b38e9fc73)
- docs/TECH_STACK.md (d7b5c5c3155e)

run_id: t-w26-cc250b95

## 2. 승인된 명세

### .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature

```gherkin
@task-W26
Feature: W26 성능 측정 데이터와 Release 측정
  기준 규모의 검증 데이터(프로젝트 10개, 선택 프로젝트 Node 500개 중 가상 그룹 50개, revision 1,000개)를 결정적으로 만들고,
  그 데이터로 Release 빌드의 지연·자원 수치를 재서 기록한다(PRD §8 경량화, A17).
  측정 전에는 수치를 약속하지 않으므로 측정은 합격 기준 없이 값을 기록한다. 정량 목표는 이 기록을 보고 따로 정한다.
  이력 목록은 필요한 양만 읽고 선택한 revision만 디코딩한다. 모든 revision을 디코딩하는 동작은 수용하지 않는다.
  수치는 개발 기기 실기에서 재고(Q-W26-1), 자동 측정은 화면 상태가 준비될 때까지를, 화면 응답은 정해진 조작 목록을 한 번 수행해 기록한다(Q-W26-2).
  측정은 측정 전용 번들 식별자로만 하고, 설치된 Release 앱(번들 식별자 io.github.u-nae.Fianchetto)의 저장소를 열지 않는다(0033).
  앱은 네트워크 권한이 없으므로 조회·비교·복원은 네트워크 없이 동작한다.

  Background:
    Given 검증 데이터 생성기에 시드 S와 빈 저장 폴더를 주어 검증 데이터를 만들었다
    And 검증 데이터에서 Node 500개와 revision 1,000개를 가진 프로젝트를 "선택 프로젝트"라 한다

  # ── 검증 데이터 생성기 ───────────────────────────────

  Scenario: 검증 데이터는 프로젝트 10개이고 선택 프로젝트는 Node 500개(가상 그룹 50개)와 revision 1,000개를 가진다
    Then 저장소의 프로젝트는 10개다
    And 선택 프로젝트의 현재 구성에는 Node가 500개 있고 그중 가상 그룹이 50개다
    And 선택 프로젝트의 revision은 1,000개이고 순번은 1부터 1,000까지 빠짐없이 하나씩이다
    And 선택 프로젝트의 현재 revision은 순번 1,000이다
    And 나머지 프로젝트 9개는 각각 revision과 Node를 하나 이상 가진다

  Scenario: 같은 시드로 두 번 만들면 모든 기록이 같다
    When 같은 시드 S로 다른 빈 저장 폴더에 검증 데이터를 한 번 더 만든다
    Then 두 저장소의 프로젝트·revision·참조·체크포인트는 ID, 순번, 기록 시각, 원인, 구성 내용이 모두 같다

  Scenario: 다른 시드로 만들면 규모는 같고 내용이 다르다
    When 시드 S와 다른 시드로 다른 빈 저장 폴더에 검증 데이터를 만든다
    Then 그 저장소도 프로젝트 10개, 선택 프로젝트 Node 500개(가상 그룹 50개), revision 1,000개다
    And 선택 프로젝트의 현재 구성은 시드 S로 만든 것과 다르다

  Scenario: 검증 데이터의 모든 revision은 구성 규칙을 지킨다
    Then 선택 프로젝트의 revision 1,000개와 나머지 프로젝트의 모든 revision은 트리 검증을 통과한다
    And 어느 구성에도 순환이 없고 연결 폴더가 다른 항목의 부모인 곳이 없다
    And 이름 변경, 이동, 연결 대상 교체로 생긴 revision은 바로 앞 revision과 Node ID 집합이 같다

  Scenario: 검증 데이터의 이력은 앱의 편집 종류로 이루어진다
    Then 선택 프로젝트의 순번 1은 원인이 created이고 구성이 비어 있다
    And 순번 2부터 1,000까지의 각 revision은 바로 앞 revision과 구성이 다르다
    And 선택 프로젝트의 이력에는 항목 추가, 이름 변경, 이동, 제거, 연결 대상 교체, 복원이 모두 한 번 이상 있다

  Scenario: 검증 데이터는 뒤 측정과 확인이 기대는 모양을 가진다
    Then 선택 프로젝트의 revision 기록 시각은 순번이 클수록 늦고 어느 두 revision도 같은 분에 있지 않다
    And 선택 프로젝트의 순번 600에는 체크포인트가 하나 이상 연결되어 있다
    And 선택 프로젝트의 순번 200, 400, 800, 1,000의 구성은 서로 다르다
    And 선택 프로젝트에는 체크포인트가 하나 이상 있고 첨부는 없다

  Scenario: 검증 데이터는 주어진 저장 폴더 밖을 읽거나 쓰지 않는다
    Then 생성기가 만든 파일은 주어진 저장 폴더 안에만 있다
    And 검증 데이터의 참조에는 접근 정보가 없고 당시 경로는 모두 가짜 최상위 경로 "/fianchetto-sample" 아래다
    And 검증 데이터의 이름과 메모는 시드에서 만든 값이다

  Scenario: 검증 데이터는 앱이 여는 저장소 형식 그대로다
    When 앱의 저장소 열기로 그 저장 폴더의 저장소를 연다
    Then 저장소가 열리고 프로젝트 10개가 목록에 나온다

  # ── 필요한 만큼만 읽고 디코딩한다 ────────────────────

  @A17
  Scenario: 이력 목록을 열면 한 묶음만 더하고 어떤 revision도 디코딩하지 않는다
    Given 선택 프로젝트를 열어 현재 구성이 보이고 있다
    When 이력 목록을 연다
    Then 이력 목록에 더해진 revision 행은 앱이 정한 묶음 크기(현재 50) 이하다
    And 이력 목록을 여는 동안 디코딩된 revision이 없다

  @A17
  Scenario: 이력 목록의 다음 묶음을 읽어도 어떤 revision도 디코딩하지 않는다
    Given 선택 프로젝트의 이력 목록이 첫 묶음까지 열려 있다
    When 이력 목록의 다음 묶음을 읽는다
    Then 이력 목록에 더해진 revision 행은 앱이 정한 묶음 크기(현재 50) 이하다
    And 다음 묶음을 읽는 동안 디코딩된 revision이 없다

  @A17
  Scenario Outline: revision이 1,000개여도 한 동작이 디코딩하는 revision은 그 동작이 다루는 구성뿐이다
    Given 선택 프로젝트를 열어 순번 1,000의 현재 구성이 보이고 있다
    When <동작>
    Then 그 동작 동안 디코딩된 선택 프로젝트의 revision은 모두 <선택 프로젝트의 디코딩 대상>에 속한다
    And 그 동작 동안 디코딩된 다른 프로젝트의 revision은 모두 <다른 프로젝트의 디코딩 대상>에 속한다

    Examples:
      | 동작                                              | 선택 프로젝트의 디코딩 대상                  | 다른 프로젝트의 디코딩 대상       |
      | 다른 프로젝트 하나를 골랐다가 선택 프로젝트를 다시 고른다    | 순번 1,000                             | 그 프로젝트의 현재 revision    |
      | 순번 400의 과거 구성을 고른다                          | 순번 400                               | 없음                       |
      | 순번 400의 과거 구성을 보다가 현재와 비교한다              | 순번 400과 순번 1,000                    | 없음                       |
      | 순번 200과 순번 800을 비교한다                         | 순번 200과 순번 800                      | 없음                       |
      | 순번 400의 구성으로 복원한다                           | 순번 400, 순번 1,000, 복원이 만든 순번 1,001 | 없음                       |
      | 순번 400의 구성에서 새 프로젝트를 만든다                  | 순번 400                               | 새 프로젝트의 첫 revision     |
      | 현재 구성에서 항목 하나의 이름을 바꾼다                    | 순번 1,000과 이름 변경이 만든 순번 1,001     | 없음                       |
      | 순번 600에 연결된 체크포인트를 고른다                    | 순번 600                               | 없음                       |
      | 순번 300의 기록 시각이 있는 분으로 날짜 조회를 한다         | 순번 300                               | 없음                       |

  @A17
  Scenario Outline: 앱을 시작해 Board 목록이 보일 때 디코딩되는 것은 마지막으로 연 프로젝트의 현재 revision뿐이다
    Given 검증 데이터가 든 저장소가 있고 <마지막으로 연 프로젝트>
    When 앱을 시작해 Board 목록에 프로젝트 10개가 보인다
    Then 시작하는 동안 디코딩된 revision은 모두 <디코딩 대상>에 속한다

    Examples:
      | 마지막으로 연 프로젝트                | 디코딩 대상              |
      | 마지막으로 연 프로젝트가 선택 프로젝트다  | 선택 프로젝트의 순번 1,000 |
      | 마지막으로 연 프로젝트의 기록이 없다     | 없음                   |

  # ── 측정이 여는 저장소 ───────────────────────────────

  Scenario: 측정은 검증 데이터를 만든 저장 폴더의 저장소만 연다
    Given 측정을 요청했다
    When 자동 측정이 끝난다
    Then 측정이 연 저장소는 검증 데이터를 만든 저장 폴더의 저장소뿐이다
    And 측정은 앱의 기본 저장 위치의 저장소를 열지 않았다

  Scenario: 설치된 Release 앱과 같은 번들 식별자로는 측정하지 않는다
    Given 측정을 요청했다
    And 측정을 실행하는 프로세스의 번들 식별자가 "io.github.u-nae.Fianchetto"다
    When 자동 측정을 시작한다
    Then 측정은 어떤 저장소도 열기 전에 실패한다
    And 검증 데이터를 만들지 않고 아무 파일도 읽거나 쓰지 않는다

  Scenario Outline: 테스트 실행을 품고 시작한 앱은 빌드 구성과 관계없이 기본 저장 위치의 저장소를 열지 않는다
    Given 앱이 <빌드 구성> 구성으로 빌드되었다
    When 테스트 실행을 품고 앱이 시작한다
    Then 앱은 기본 저장 위치의 저장소를 열지 않는다

    Examples:
      | 빌드 구성 |
      | Debug   |
      | Release |

  # ── 자동 측정 ───────────────────────────────────────

  Scenario: 측정은 요청했을 때만 실행되고 평소 검증에는 포함되지 않는다
    When 측정 요청 없이 전체 테스트를 실행한다
    Then 측정은 실행되지 않고 측정 기록도 생기지 않는다

  Scenario: 측정을 요청했는데 정해진 항목이 모두 기록되지 않으면 실패한다
    Given 측정을 요청했다
    When 자동 측정이 끝났는데 측정 기록에 자동 측정 항목 일곱 개 가운데 빠진 것이 있다
    Then 측정 실행은 실패한다

  Scenario: 측정은 시간이 길어도 실패하지 않고 값을 기록한다
    Given 측정을 요청했다
    When 측정하는 동작이 오류 없이 끝난다
    Then 걸린 시간이 얼마이든 측정은 실패하지 않고 그 값을 기록한다
    And 측정 기록에는 합격 기준이나 목표 수치가 없다

  Scenario: 측정하는 동작이 실패하면 값 대신 실패를 알린다
    Given 측정을 요청했다
    When 측정하는 동작이 오류로 끝난다
    Then 측정은 실패하고 그 항목의 값을 기록하지 않는다

  Scenario Outline: 자동 측정은 대상마다 반복해서 재고 중앙값·최댓값·반복 횟수를 기록한다
    Given 측정을 요청했고 선택 프로젝트가 revision 1,000개인 상태로 열려 있다
    When <대상>마다 <동작>을 5회 이상 반복해 <구간>을 잰다
    Then 측정 기록의 "<항목>"에 대상마다 따로 중앙값, 최댓값, 반복 횟수가 밀리초 단위로 남는다

    Examples:
      | 항목            | 대상                           | 동작              | 구간                                           |
      | 과거 구성 표시 시간 | 순번 1, 순번 500, 순번 999        | 그 과거 구성을 고른다 | revision을 고른 때부터 그 과거 구성의 화면 상태가 준비될 때까지 |
      | 비교 시간        | 순번 1과 현재, 순번 999와 현재      | 그 둘을 비교한다     | 비교를 시작한 때부터 차이 목록의 화면 상태가 준비될 때까지      |
      | Board 열기 시간  | 선택 프로젝트                    | 다시 고른다         | 프로젝트를 고른 때부터 현재 구성의 화면 상태가 준비될 때까지     |
      | 이력 첫 묶음 시간  | 선택 프로젝트                    | 이력 목록을 연다     | 이력 목록을 연 때부터 첫 묶음의 행이 준비될 때까지           |

  Scenario: revision 저장 지연은 검증 데이터의 사본에서 재고 잴 때의 revision 수를 함께 기록한다
    Given 측정을 요청했다
    When 검증 데이터의 사본에서 선택 프로젝트의 항목 하나의 이름을 바꾸는 편집을 5회 이상 반복한다
    Then 측정 기록의 "revision 저장 지연"에 편집을 확정한 때부터 저장이 끝나 새 revision이 현재가 될 때까지의 중앙값, 최댓값, 반복 횟수가 밀리초 단위로 남는다
    And 측정 기록에 첫 편집 전의 revision 수 1,000이 남는다
    And 다른 자동 측정이 쓰는 저장소의 선택 프로젝트는 revision이 1,000개 그대로다

  Scenario: 저장 크기는 저장소 파일과 첨부 저장 폴더의 바이트 수로 기록한다
    Given 측정을 요청했다
    When 검증 데이터의 저장 크기를 잰다
    Then 측정 기록의 "DB 크기"에 저장소 파일과 그 보조 파일을 더한 바이트 수가 남는다
    And 측정 기록의 "첨부 크기"에 첨부 저장 폴더의 바이트 수가 남고 첨부가 없으면 0과 "첨부 없음"이 남는다

  Scenario: 측정 기록에는 측정 조건이 함께 남는다
    Given 측정을 요청했다
    When 자동 측정이 끝난다
    Then 측정 기록에 데이터 규모(프로젝트 10개, Node 500개, 가상 그룹 50개, revision 1,000개)와 시드가 남는다
    And 측정 기록에 빌드 구성, 번들 식별자, OS 버전, 기기 모델, 측정한 시각이 남는다
    And 검증 데이터가 만든 이름, 경로, 메모는 측정 기록에 나오지 않는다

  Scenario: Release가 아닌 빌드에서 잰 값은 기준으로 쓰지 않는다고 표시한다
    Given 측정을 요청했다
    When Debug 빌드에서 자동 측정이 끝난다
    Then 측정 기록의 빌드 구성은 Debug이고 "기준 아님" 표시가 있다

  # ── 기준 측정 결과 ───────────────────────────────────

  Scenario Outline: 미측정이나 미수행이 남은 측정 결과는 미완료이고 기준 측정 결과로 받지 않는다
    Given 측정 결과에 <빠진 것>
    When 그 측정 결과를 기준 측정 결과로 검사한다
    Then 그 측정 결과의 상태는 "미완료"다
    And 검사는 실패하고 빠진 항목의 이름을 알린다

    Examples:
      | 빠진 것                                  |
      | 수치 항목 하나가 값 없이 "미측정"과 이유만 있다   |
      | 수치 항목 하나가 아예 없다                    |
      | 화면 확인 조작 하나가 "미수행"과 이유만 있다     |
      | 화면 확인 조작 하나가 아예 없다                |

  @A17
  Scenario: 저장소에 커밋된 기준 측정 결과는 정해진 수치를 모두 값으로 가진 완료 상태다
    Then 저장소에 커밋된 기준 측정 결과의 상태는 "완료"다
    And 기준 측정 결과의 다음 항목에는 모두 값과 단위가 있다
      | 항목             | 뜻                                                                         |
      | 시작 시간         | 검증 데이터가 들어 있고 마지막으로 연 프로젝트가 선택 프로젝트인 측정용 앱을 실행한 때부터 선택 프로젝트의 현재 구성이 보일 때까지 |
      | 유휴 CPU         | 현재 구성이 보인 뒤 입력 없이 60초 동안의 평균 CPU 사용률                             |
      | 유휴 메모리        | 그 60초가 끝난 때의 앱 메모리 사용량                                             |
      | revision 저장 지연 | 자동 측정 기록의 값                                                          |
      | 과거 구성 표시 시간  | 자동 측정 기록의 값(대상마다)                                                   |
      | 비교 시간         | 자동 측정 기록의 값(대상마다)                                                   |
      | DB 크기          | 자동 측정 기록의 값                                                          |
      | 첨부 크기         | 자동 측정 기록의 값(첨부가 없으면 0과 "첨부 없음")                                   |
    And 기준 측정 결과에 추정값이나 목표 수치가 없다

  @A17
  Scenario: 기준 측정 결과는 Release 빌드와 기준 규모의 검증 데이터로 잰 것이다
    Then 기준 측정 결과의 빌드 구성은 Release이고 "기준 아님" 표시가 없다
    And 기준 측정 결과의 번들 식별자는 "io.github.u-nae.Fianchetto"가 아니다
    And 기준 측정 결과의 데이터 규모는 프로젝트 10개, Node 500개, 가상 그룹 50개, revision 1,000개다
    And 기준 측정 결과에 시드, OS 버전, 기기 모델, 측정한 날짜, 측정 도구가 있다

  Scenario: 기준 측정 결과는 개발 기기에서 잰 수치이고 최소 OS 수치로 표시하지 않는다
    Then 기준 측정 결과의 측정 환경은 개발 기기 실기다
    And 기준 측정 결과는 그 수치가 최소 OS(macOS 26)에서 잰 것이 아님을 밝힌다

  @A17
  Scenario: 기준 측정 결과에는 화면 확인 조작이 모두 수행되어 있다
    Then 기준 측정 결과의 화면 확인에 다음 조작이 모두 수행한 것으로 있다
      | 조작                                   | 구간 시간 |
      | 앱을 실행해 Board 목록이 보일 때까지          | 기록     |
      | 선택 프로젝트를 열어 현재 구성이 보일 때까지     | 기록     |
      | 500개 구성의 트리를 모두 펼치고 끝까지 스크롤    | 없음     |
      | 아이콘 보기로 바꿔 끝까지 스크롤              | 없음     |
      | 이력 목록을 열고 끝까지 스크롤                | 없음     |
      | 과거 구성 하나를 골라 보일 때까지              | 기록     |
      | 과거 구성과 현재의 비교가 보일 때까지           | 기록     |
      | 과거 구성으로 복원해 현재 구성이 보일 때까지      | 기록     |
    And 각 조작에는 그 조작 동안 가장 긴 주 스레드 무응답 시간이 밀리초 값으로 있다
    And 구간 시간이 "기록"인 조작에는 구간 시간이 밀리초 값으로 있다

  Scenario: 기준 측정 결과에는 검증 데이터의 내용이 나오지 않는다
    Then 검증 데이터가 만든 이름, 경로, 메모는 기준 측정 결과에 나오지 않는다
    And 기준 측정 결과에 "/Users/"로 시작하는 경로가 없다

  # ── 오프라인 ────────────────────────────────────────

  @A17
  Scenario: 앱에는 네트워크로 나가거나 들어오는 연결의 권한이 없다
    Then 실행 중인 앱에는 나가는 네트워크 연결 권한이 없다
    And 실행 중인 앱에는 들어오는 네트워크 연결 권한이 없다

  @A17
  Scenario: 네트워크 권한 없이 기준 규모의 데이터에서 조회·비교·복원이 된다
    Given 앱에 네트워크 연결 권한이 없다
    And 선택 프로젝트를 열어 순번 1,000의 현재 구성이 보이고 있다
    When 순번 400의 과거 구성을 고른다
    Then 순번 400의 과거 구성이 읽기 전용으로 보인다
    When 순번 400의 과거 구성을 현재와 비교한다
    Then 두 구성의 차이가 하나 이상 보인다
    When 순번 400의 구성으로 복원한다
    Then 선택 프로젝트의 현재 revision은 순번 1,001이고 원인은 restored다
    And 순번 1부터 1,000까지의 revision은 그대로다
```

## 3. Test obligations

| obligation_id | kind | description | acceptance_refs | source |
| --- | --- | --- | --- | --- |
| W26-data-scale | scenario | 프로젝트 10개, 선택 프로젝트 Node 500개(가상 그룹 50개), revision 1,000개(순번 1..1,000), 현재 revision은 순번 1,000 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터는 프로젝트 10개이고 선택 프로젝트는 Node 500개(가상 그룹 50개)와 revision 1,000개를 가진다 |
| W26-data-deterministic | scenario | 같은 시드면 ID·순번·기록 시각·원인·구성 내용이 모두 같다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#같은 시드로 두 번 만들면 모든 기록이 같다 |
| W26-data-seed-varies | scenario | 다른 시드는 같은 규모에 다른 내용을 만든다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#다른 시드로 만들면 규모는 같고 내용이 다르다 |
| W26-data-valid-trees | scenario | 모든 revision이 트리 검증을 통과하고 이름 변경·이동·대상 교체 revision은 앞 revision과 Node ID 집합이 같다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터의 모든 revision은 구성 규칙을 지킨다 |
| W26-data-history-kinds | scenario | 순번 1은 빈 구성의 created, 이후 revision은 앞과 다르며 추가·이름 변경·이동·제거·대상 교체·복원이 모두 있다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터의 이력은 앱의 편집 종류로 이루어진다 |
| W26-data-shape-for-checks | scenario | 기록 시각은 순번 순이고 서로 다른 분, 순번 600에 체크포인트, 순번 200·400·800·1,000의 구성이 서로 다름, 첨부 없음 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터는 뒤 측정과 확인이 기대는 모양을 가진다 |
| W26-data-stays-in-folder | scenario | 생성물은 주어진 폴더 안에만 있고 참조는 접근 정보 없이 /fianchetto-sample 아래 경로이며 이름·메모는 시드에서 만든 값이다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터는 주어진 저장 폴더 밖을 읽거나 쓰지 않는다 |
| W26-data-opens-in-app-store | scenario | 앱의 저장소 열기로 열리고 프로젝트 10개가 나온다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#검증 데이터는 앱이 여는 저장소 형식 그대로다 |
| W26-history-open-bounded | scenario | revision 1,000개에서 이력 목록 열기는 묶음 크기 이하의 행을 더하고 디코딩이 없다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#이력 목록을 열면 한 묶음만 더하고 어떤 revision도 디코딩하지 않는다 |
| W26-history-more-bounded | scenario | 다음 묶음도 묶음 크기 이하의 행을 더하고 디코딩이 없다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#이력 목록의 다음 묶음을 읽어도 어떤 revision도 디코딩하지 않는다 |
| W26-decode-only-touched | scenario | 아홉 동작마다 디코딩된 revision이 선택 프로젝트와 다른 프로젝트 각각의 정해진 대상에만 속한다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#revision이 1,000개여도 한 동작이 디코딩하는 revision은 그 동작이 다루는 구성뿐이다 |
| W26-launch-decodes-last-opened-only | scenario | 시작 때 디코딩은 마지막으로 연 프로젝트의 현재 revision뿐이고 기록이 없으면 디코딩이 없다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#앱을 시작해 Board 목록이 보일 때 디코딩되는 것은 마지막으로 연 프로젝트의 현재 revision뿐이다 |
| W26-measure-opens-sample-store-only | scenario | 측정이 연 저장소는 검증 데이터 폴더의 것뿐이고 앱의 기본 저장 위치를 열지 않는다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정은 검증 데이터를 만든 저장 폴더의 저장소만 연다 |
| W26-measure-refuses-installed-bundle | scenario | 번들 식별자가 io.github.u-nae.Fianchetto이면 저장소를 열기 전에 실패하고 아무것도 읽거나 쓰지 않는다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#설치된 Release 앱과 같은 번들 식별자로는 측정하지 않는다 |
| W26-test-host-opens-no-store | scenario | Debug와 Release 모두에서 테스트를 품고 시작한 앱은 기본 저장소를 열지 않는다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#테스트 실행을 품고 시작한 앱은 빌드 구성과 관계없이 기본 저장 위치의 저장소를 열지 않는다 |
| W26-measure-opt-in | scenario | 측정 요청이 없으면 측정이 돌지 않고 기록도 없다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정은 요청했을 때만 실행되고 평소 검증에는 포함되지 않는다 |
| W26-measure-requested-must-record-all | scenario | 요청한 실행에서 자동 측정 항목 일곱 개 가운데 빠진 것이 있으면 실패한다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정을 요청했는데 정해진 항목이 모두 기록되지 않으면 실패한다 |
| W26-measure-no-threshold | scenario | 시간 기준으로 실패하지 않고 기록에 합격 기준·목표가 없다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정은 시간이 길어도 실패하지 않고 값을 기록한다 |
| W26-measure-operation-failure | scenario | 동작이 오류로 끝나면 측정이 실패하고 값을 기록하지 않는다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정하는 동작이 실패하면 값 대신 실패를 알린다 |
| W26-measure-timings | scenario | 과거 구성 표시·비교·Board 열기·이력 첫 묶음을 대상마다 5회 이상 재서 중앙값·최댓값·횟수를 밀리초로 기록한다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#자동 측정은 대상마다 반복해서 재고 중앙값·최댓값·반복 횟수를 기록한다 |
| W26-measure-save-latency | scenario | 저장 지연은 사본에서 5회 이상 재고 첫 편집 전 revision 수 1,000을 기록하며 다른 측정의 저장소는 1,000개 그대로다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#revision 저장 지연은 검증 데이터의 사본에서 재고 잴 때의 revision 수를 함께 기록한다 |
| W26-measure-sizes | scenario | DB 크기는 저장소와 보조 파일의 합, 첨부 크기는 첨부 폴더 바이트(없으면 0과 '첨부 없음') |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#저장 크기는 저장소 파일과 첨부 저장 폴더의 바이트 수로 기록한다 |
| W26-measure-conditions | scenario | 데이터 규모·시드·빌드 구성·번들 식별자·OS 버전·기기 모델·시각이 남고 검증 데이터의 내용은 나오지 않는다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#측정 기록에는 측정 조건이 함께 남는다 |
| W26-measure-debug-not-baseline | scenario | Debug 빌드의 기록에는 '기준 아님' 표시가 있다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#Release가 아닌 빌드에서 잰 값은 기준으로 쓰지 않는다고 표시한다 |
| W26-baseline-incomplete-rejected | scenario | 수치 항목이나 화면 확인 조작이 미측정·미수행이거나 없으면 상태가 미완료이고 검사가 실패한다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#미측정이나 미수행이 남은 측정 결과는 미완료이고 기준 측정 결과로 받지 않는다 |
| W26-baseline-metrics-complete | scenario | 커밋된 기준 측정 결과는 완료 상태이고 여덟 수치가 모두 값과 단위를 가지며 추정값·목표가 없다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#저장소에 커밋된 기준 측정 결과는 정해진 수치를 모두 값으로 가진 완료 상태다 |
| W26-baseline-release-and-scale | scenario | 빌드 구성 Release, 설치 앱과 다른 번들 식별자, 기준 규모, 시드·OS·기기·날짜·도구가 있다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#기준 측정 결과는 Release 빌드와 기준 규모의 검증 데이터로 잰 것이다 |
| W26-baseline-environment-label | scenario | 측정 환경이 개발 기기 실기이고 최소 OS 수치가 아님을 밝힌다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#기준 측정 결과는 개발 기기에서 잰 수치이고 최소 OS 수치로 표시하지 않는다 |
| W26-baseline-screen-check | scenario | 여덟 조작이 모두 수행되어 있고 조작마다 가장 긴 주 스레드 무응답 시간, 다섯 조작에는 구간 시간이 값으로 있다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#기준 측정 결과에는 화면 확인 조작이 모두 수행되어 있다 |
| W26-baseline-no-sample-content | scenario | 검증 데이터의 이름·경로·메모와 /Users/ 경로가 결과에 없다 |  | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#기준 측정 결과에는 검증 데이터의 내용이 나오지 않는다 |
| W26-offline-no-network-entitlement | scenario | 실행 중인 앱에 네트워크 client·server 권한이 없다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#앱에는 네트워크로 나가거나 들어오는 연결의 권한이 없다 |
| W26-offline-view-compare-restore | scenario | 네트워크 권한 없이 과거 구성 조회·비교·복원이 되고 복원은 순번 1,001 restored를 만든다 | A17 | .spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature#네트워크 권한 없이 기준 규모의 데이터에서 조회·비교·복원이 된다 |

## 4. 결정 벡터

없음

## 5. 결정

| question_id | question | answer | recommended_default | followed_recommendation |
| --- | --- | --- | --- | --- |
| Q-W26-1 | W26의 성능 수치를 어느 환경에서 재서 기준으로 삼는가? | A: 개발 기기 실기 | A | true |
| Q-W26-2 | 과거 구성 표시 시간과 비교 시간을 어디까지 재는가? | A: 자동 측정 + 화면 확인 한 번 | A | true |

결정 기록:
- docs/decisions/0042-performance-measurement-on-dev-device.md

## 6. Non-blocking notes

- F-W26-11 (W26): Background 는 파일의 모든 시나리오 앞에 놓인다. 그래서 '설치된 Release 앱과 같은 번들 식별자로는 측정하지 않는다'는 검증 데이터를 이미 만든 상태에서 '검증 데이터를 만들지 않고'를 요구하게 되어 글자 그대로는 서로 어긋난다. 테스트를 쓰는 사람이 생성기를 먼저 돌린 뒤 거부를 확인하면 '저장소를 열기 전에 실패한다'가 가려진다. 테스트 호스트 시나리오와 커밋된 기준 측정 결과 시나리오들도 검증 데이터가 필요 없다.
- F-W26-12 (W26): 상한이 앱 자신의 상수라서 위쪽으로 막는 것이 없다. 묶음 크기를 1,000 이상으로 바꾸면 revision 1,000개를 한 번에 읽어도 통과하고, 반대로 행이 0개여도 통과한다. A17 로 표시한 obligation 인데 '필요한 양만 로드'가 깨졌을 때 실패한다고 보장하지 못한다. 디코딩 없음 조건은 그대로 유효하다.
- F-W26-13 (W26): Instruments 의 무응답 계측은 도구가 정한 길이 이상만 보고한다. 어떤 조작에서 도구가 아무것도 보고하지 않으면 무엇을 값으로 적는지 정해져 있지 않다. 0 으로 적으면 실제로는 '도구의 감지 기준 미만'인 것을 0밀리초로 읽히게 하고, 값을 비우면 미완료 규칙에 걸려 W26 이 끝나지 않는다.
- F-W26-14 (W26): 평소 테스트는 Debug 로 컴파일되므로 Release 행은 빌드 구성을 실행 시점 값으로 주입할 때만 관찰된다. 그 전제가 assumptions 에만 있어, 보호를 컴파일 조건 안에 그대로 둔 채 Debug 에서 두 행을 같은 코드로 통과시키는 테스트가 obligation 을 채운 것으로 읽힐 수 있다. 번들 식별자 거부(W26-measure-refuses-installed-bundle)가 두 번째 방어선이라 실데이터 위험은 크지 않지만, 이 obligation 이 잡으려는 회귀(Release 호스트 앱이 기본 저장소를 여는 것)를 놓칠 수 있다.
- F-W26-15 (W26): 자동 측정 값은 테스트 가능 설정을 켜고 번들 식별자를 바꾼 Release 구성에서 나온다. 설치해서 쓰는 Release 앱과 최적화 수준은 같지만 빌드 설정이 하나 다르다. 측정 기록과 기준 측정 결과는 'Release'라고만 적으므로 이후 변경과 비교하거나 정량 목표를 정할 때 같은 조건인지 알 수 없다.
- F-W26-16 (W26): 이전 패스의 발견을 새 fingerprint 에서 다시 확인했다. F-W26-1: 측정이 여는 저장소, 설치 앱 번들 식별자 거부, 테스트 호스트의 기본 저장소 미개방이 시나리오와 obligation 세 개로 올라왔고 현재 코드의 공백(보호가 DEBUG 에만 있음)과 맞는다. 닫힘. F-W26-2: 표가 선택 프로젝트와 다른 프로젝트로 나뉘었고 아홉 행을 코드와 대조했다. 과거 구성 고르기·체크포인트·날짜 조회는 그 revision 만, 비교는 고른 두 구성만(현재 쪽은 화면 상태에서 가져온다), 복원과 이름 변경은 저장 때 현재 revision 과 복원 대상을 읽고, 새 프로젝트 만들기는 원본 revision 을 읽은 뒤 새 Board 를 골라 그 첫 revision 을 읽는다. 모두 표의 대상 안이다. 닫힘. F-W26-3: 미완료 거부와 완료 조건이 들어갔다. 닫힘. F-W26-4: 서로 다른 분, 순번 600 체크포인트, 순번 200·400·800·1,000 의 구성 차이가 생성기 시나리오에 있다. 닫힘. F-W26-5: 세는 대상이 목록에 더해진 revision 행으로 정해졌다. 닫힘(남은 것은 F-W26-12). F-W26-6: 앱 시작 행이 생겼고 start() 가 Board 목록을 목록 정보로만 만들고 마지막 Board 의 현재 revision 만 읽는 것과 일치한다. 목록 정보를 넓게 읽는 두 동작은 근거와 함께 허용 동작으로 적혔다. 닫힘. F-W26-7: 시작·유휴의 뜻, 대상별 기록, 사본 측정이 시나리오에 있다. 닫힘. F-W26-8: 항목 누락 실패 시나리오가 있다. 닫힘. F-W26-9: 네 곳이 값과 모양으로 바뀌었다. 닫힘(남은 것은 F-W26-13). 그 밖에: Q-W26-1, Q-W26-2 의 답은 명세에 반영돼 있고 매니페스트 사본은 questions.yaml 과 같다. 결정표는 없고 GHERKIN 경로가 맞다. A17 의 두 절(수치 보고, 네트워크 없이 조회·비교·복원)은 각각 실패할 수 있는 obligation 으로 이어진다. entitlement 는 세 개뿐이고 네트워크 권한이 없다. 0023, 0029, 0031, 0033, 0038, 0040, 0041 과 어긋나는 곳은 찾지 못했다. 오프라인 시나리오(256-265)는 한 시나리오에 When 이 세 번 나오지만 형식 문제라 고칠 것을 요청하지 않는다.

## 7. 검증 계약

모든 테스트의 이름 또는 태그에 그 테스트가 증명하는 obligation_id를 포함한다. /spec-cycle:verify 가 이 문자열을 찾는다.
