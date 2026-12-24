# Fianchetto

<p align="center">
  <img src="docs/images/app_icon.png" width="128" height="128" alt="Fianchetto 앱 아이콘" />
</p>

<p align="center">
  <strong>흩어진 파일·폴더·웹 링크를 옮기지 않고 한 Board에 모으고, 구성의 변화를 기억하는 macOS 앱</strong><br>
  <em>macOS 26+ · Swift 6 · SwiftUI · SwiftData</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-macOS%2026.0%2B-blue.svg" alt="Platform" />
  <img src="https://img.shields.io/badge/Swift-6.0-orange.svg" alt="Swift Version" />
  <img src="https://img.shields.io/badge/Architecture-Apple%20Silicon-success.svg" alt="Architecture" />
  <img src="https://img.shields.io/badge/Dependencies-0-lightgrey.svg" alt="No external dependencies" />
</p>

---

## 개요

개발하다 보면 소스 저장소, 문서, 디자인 에셋, 참고 자료가 여러 디렉토리에 흩어집니다. 폴더 구조만으로는
"서비스 A 리팩토링"처럼 여러 위치에 걸친 논리적 작업 단위를 표현하기 어렵고, 시간이 지나면 한 달 전에 무엇을
보며 어디까지 했는지 다시 맞추기도 어렵습니다.

Fianchetto는 파일을 옮기거나 복사하지 않고 **연결만** 모읍니다. 그리고 구성이 바뀔 때마다 자동으로 기록해서
과거 시점의 구성과 작업 메모로 돌아갈 수 있게 합니다.

> **제품의 약속:** 프로젝트에 어떤 자료가 연결되어 있었고, 그때 어디까지 작업했는지 기억한다.

<p align="center">
  <img src="docs/images/board-tree.png" width="85%" alt="Board 트리 보기. 왼쪽 사이드바에 Board 목록, 가운데에 Wing과 Bishop 트리, 오른쪽 인스펙터에 고른 항목의 정보" />
</p>

<!-- GIF 자리: 이력에서 과거 구성 보기 → 현재와 비교 → 복원. 촬영 절차는 docs/images/CAPTURE.md
<p align="center">
  <img src="docs/images/history-compare.gif" width="85%" alt="이력에서 과거 구성을 보고 현재와 비교한 뒤 복원하는 흐름" />
</p>
-->

핵심 기능:

- **연결만 모음:** 로컬 파일·폴더(Bishop)와 웹 링크를 Wing으로 묶어 한 Board에 둡니다. 원본은 원래 자리에 그대로 있습니다.
- **옮겨진 파일 추적:** 파일을 옮겨도 지금 위치로 엽니다. 권한 필요·대상 없음·볼륨 연결 필요는 기호와 문구로 표시합니다.
- **자동 기록:** 확정한 편집 하나가 구성 기록 하나로 남습니다. 이력은 자동으로 정리·삭제하지 않습니다.
- **과거 구성 보기:** 어느 시점의 구성이든 읽기 전용으로 보고, 당시 연결했던 대상을 지금 파일로 엽니다.
- **구성 비교:** 두 시점을 한 트리(통합) 또는 두 열(나란히)로 비교합니다. 추가·제거·이름 변경·이동·대상 교체를 표시합니다.
- **복원과 새 Board 만들기:** 과거 구성으로 돌아가거나 그 구성에서 새 Board를 시작합니다. 이전 기록은 바뀌지 않습니다.
- **체크포인트:** 제목·진행 메모·다음 할 일을 현재 구성에 남겨, 그때 어디까지 했는지 기억합니다.
- **로컬 전용:** 서버·계정·분석·동기화가 없습니다. 모든 데이터는 이 Mac 안에만 있습니다.

---

## 화면

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/images/icon-view.png" alt="아이콘 보기. Wing 안의 Bishop과 웹 링크를 큰 타일로 보여 준다" /><br>
      <em>아이콘 보기 — Finder처럼 Wing 하나씩 타일로 들어가고 나옵니다</em>
    </td>
    <td width="50%" align="center">
      <img src="docs/images/link-status.png" alt="연결 상태. 원본 폴더가 사라진 Bishop에 대상 없음 표시" /><br>
      <em>연결 상태 — 원본이 사라지거나 권한이 필요하면 기호와 문구로 알립니다</em>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/images/checkpoint.png" alt="이력 탭에서 체크포인트를 골라 과거 구성과 메모를 보는 화면" /><br>
      <em>이력과 체크포인트 — 기록을 고르면 그때의 구성을 읽기 전용으로 보여 줍니다</em>
    </td>
    <td width="50%" align="center">
      <img src="docs/images/compare.png" alt="구성 비교. 과거 구성과 현재 구성을 한 트리에서 추가됨·이름 변경 표시와 함께 보여 준다" /><br>
      <em>구성 비교 — 과거와 현재의 차이를 한 트리에서 봅니다</em>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/images/restore.png" alt="복원 시트. 과거 구성으로 복원하면 현재 구성에서 바뀌는 내용을 미리 보여 준다" /><br>
      <em>복원 — 바뀌는 내용을 먼저 확인한 뒤 새 기록으로 복원합니다</em>
    </td>
    <td width="50%"></td>
  </tr>
</table>

---

## 설치

아직 배포본(DMG·Homebrew)이 없습니다. 소스에서 빌드해 사용합니다.

```sh
git clone https://github.com/u-nae/fianchetto.git
cd fianchetto
open Fianchetto.xcodeproj        # Xcode에서 scheme "Fianchetto" 선택 후 ⌘R
```

- 기본은 팀 없는 ad-hoc 서명이라 어느 Mac에서도 빌드됩니다. 설치해서 계속 쓸 앱을 개인 Apple Development 인증서로 서명하려면
  `Config/Local.xcconfig.example`을 `Config/Local.xcconfig`로 복사해 팀 ID를 채웁니다. 이 파일은 커밋하지 않습니다(0033).
- 배포(공증·App Store) 설정은 없습니다.

---

## 이름과 용어

체스의 피앙케토(Fianchetto)는 비숍을 긴 대각선에 배치하는 수입니다. 비숍이 대각선을 따라 먼 칸까지 닿듯이,
디스크의 먼 위치에 있는 자료까지 한 Board로 이어 준다는 뜻으로 지었습니다. 체스 규칙을 알 필요는 없습니다.

| 화면 용어 | 의미 |
| --- | --- |
| **Board** | 하나의 논리적 프로젝트. Wing·Bishop·웹 링크를 계층으로 담습니다 |
| **Bishop** | 로컬 파일이나 폴더에 대한 연결. 원본은 원래 자리에 그대로 있습니다 |
| **Wing** | 항목을 묶는 가상 폴더. 체스 판의 한쪽 구역(윙)에서 따온 이름이고, 디스크에는 존재하지 않습니다 |
| 웹 링크 | 기본 브라우저로 여는 http/https 주소 |
| 체크포인트 | 이름·진행 메모·다음 할 일을 남긴 의미 있는 시점 |
| 과거 구성 | 이력에 남은 어느 시점의 Board 구성. 읽기 전용으로 보고 지금 구성과 비교할 수 있습니다 |

코드와 데이터 형식에는 중립 용어(Project, Group, Node, ResourceReference)를 씁니다([0006](docs/decisions/0006-board-and-bishop-terms.md), [0017](docs/decisions/0017-group-screen-term-wing.md)).

---

## 기능

**구현 진행 중: 작업 항목 29개 중 26개 완료(W01–W22, W24, W25, W28, W29).**
구성 편집·열기, 연결 상태 표시, 이력 조회와 과거 구성 보기, 두 구성의 비교(통합 트리·나란히), 과거 구성으로 복원, 과거 구성에서 새 Board 만들기, 체크포인트, Board 내보내기와 가져오기를 쓸 수 있습니다.
체크포인트 이미지 첨부는 첫 버전에서 보류했습니다(0041).

### 1. 구성 편집

| 기능 | 메뉴 | 단축키 |
| --- | --- | --- |
| Board 만들기 | 파일 > Board 만들기… | ⌘N |
| Bishop 추가(파일·폴더 선택, 또는 Finder에서 끌어다 놓기) | 파일 > Bishop 추가… | ⇧⌘A |
| 연결 대상 변경(이름·위치·이력은 유지하고 대상만 교체) | 파일 > 연결 대상 변경… | ⇧⌘R |
| Wing 추가 | 파일 > Wing 추가… | ⌥⌘N |
| 웹 링크 추가 | 파일 > 웹 링크 추가… | ⌥⌘L |
| Board 이름 변경 · 보관 · 보관 해제 | 파일 메뉴 | — |
| 항목 이름 변경 · URL 변경 | 편집 메뉴 | — |
| 위로 이동 · 아래로 이동(형제 순서) | 편집 메뉴 | ⌥⌘↑ · ⌥⌘↓ |
| 이동…(다른 Wing·최상위로, 또는 트리 안에서 끌어다 놓기) | 편집 > 이동… | — |
| Bishop 아이콘(용도: 문서·데이터·이미지·코드·참고·발표·할 일·디자인) | 편집 > 아이콘 | — |
| 제거(현재 구성에서만 빼기, 원본은 그대로) | 편집 > 제거… | ⌘⌫, 목록·아이콘 보기에서 Delete |

### 2. 열기와 연결 상태

| 기능 | 메뉴 | 단축키 |
| --- | --- | --- |
| 열기(기본 앱·기본 브라우저, 트리 행 이중 클릭) | 파일 > 열기 | ⌘O |
| Finder에서 보기 | 파일 > Finder에서 보기 | ⌘R |
| 다시 선택…(Bishop의 대상을 다시 골라 접근 복구. 다른 대상을 고르면 연결 대상 변경 확인) | 파일 > 다시 선택… | — |
| 상태 새로고침(연결 상태 다시 확인) | 파일 > 상태 새로고침 | — |

- Bishop은 파일을 옮겨도 지금 위치로 엽니다. 연결에 문제가 있으면 트리 행에
  "권한 필요·대상 없음·볼륨 연결 필요·확인 실패"를 기호와 문구로 표시합니다.

### 3. 보기

| 기능 | 메뉴 | 단축키 |
| --- | --- | --- |
| 아이콘으로 보기 · 목록으로 보기 | 보기 메뉴 | ⌘1 · ⌘2 |
| 들어가기 · 상위 Wing으로 · 뒤로(아이콘 보기) | 보기 메뉴 | ⌘↓ · ⌘↑ · ⌘[ |
| 사이드바 가리기/보기 | 보기 메뉴 | ⌃⌘S |
| 인스펙터 보기/가리기 | 보기 메뉴 | ⌥⌘I |

- 아이콘 보기는 Finder처럼 Wing 하나씩 큰 타일로 보며 들어가고 나올 수 있습니다. 설정에서 Bishop 타일을 기호(기본) 대신
  파일 종류 아이콘으로 바꿀 수 있습니다.
- 오른쪽 클릭 메뉴는 항목 종류에 맞는 명령을 메뉴 막대와 같은 이름으로 보여 줍니다.

### 4. 이력·비교·복원

| 기능 | 메뉴 | 단축키 |
| --- | --- | --- |
| 이력 보기(기록 목록, 날짜로 찾기) | 보기 > 이력 보기 | ⌘Y |
| 현재 구성으로 돌아가기(과거 구성을 보는 중) | 보기 메뉴 | — |
| 현재와 비교 · 비교 닫기 | 보기 메뉴 | 비교 닫기는 Esc |
| 이 구성으로 복원(과거 구성을 보는 중, 바뀌는 내용을 확인한 뒤 복원) | 파일 > 이 구성으로 복원…, 과거 구성 띠의 '이 구성으로…' | — |
| 이 구성으로 새 Board 만들기(과거 구성을 보는 중, 보관된 Board에서도) | 파일 > 이 구성으로 새 Board 만들기…, 과거 구성 띠의 '이 구성으로…' | — |

- **자동 기록:** 확정한 편집 하나가 구성 기록(revision) 하나로 남습니다. 취소, 바뀐 것이 없는 확정, 열기·조회는 기록하지 않습니다.
- **이력과 과거 구성:** 이력 탭에서 기록을 날짜별로 보고, 날짜·시각으로 그 시점의 기록을 찾습니다. 기록을 고르면 그때의 구성을
  읽기 전용으로 보여 주고, 당시 연결했던 대상을 지금 파일로 열 수 있습니다. 파일 내용의 과거 버전은 보관하지 않습니다.
  이력 목록의 행에는 '이 기록과 비교'가 있습니다.
- **구성 비교:** 과거 구성과 현재 구성(또는 두 기록)을 한 트리(통합) 또는 두 열(나란히)로 비교합니다. 추가·제거·이름 변경·이동·순서 변경·대상 교체·URL 변경·
  아이콘 변경을 기호와 문구로 표시하고, 고른 항목의 이전 → 이후 값을 인스펙터에 보여 줍니다.
- **복원:** 과거 구성을 보는 중에 '이 구성으로 복원…'을 고르면 현재 구성에서 바뀌는 내용을 먼저 보여 주고, 확인하면 그 구성을
  새 기록으로 복원합니다. 이전 기록은 지우거나 고치지 않습니다.
- **새 Board 만들기:** 과거 구성을 보는 중에 '이 구성으로 새 Board 만들기…'를 고르면 그 구성으로 시작하는 새 Board를 만듭니다.
  새 Board의 이력은 새로 쌓이고, 원래 Board와 그 이력은 바뀌지 않습니다. 연결한 원본 파일·폴더도 그대로입니다.

### 5. 체크포인트

| 기능 | 메뉴 | 단축키 |
| --- | --- | --- |
| 체크포인트 저장(제목·진행 메모·다음 할 일, 현재 구성에서) | 파일 > 체크포인트 저장…, 툴바의 깃발 버튼 | — |

- 현재 구성에 제목·진행 메모·다음 할 일을 남깁니다. 저장해도 구성 기록은 늘지 않고, 저장한 체크포인트는 고치지 않습니다.
  이력 목록에서 체크포인트를 고르면 그때의 구성을 읽기 전용으로 보여 주고, 그 위에 메모와 다음 할 일을 펼칩니다.

### 6. 그 밖에

- **보관된 Board:** 읽기 전용입니다. 편집은 막고 열기·Finder에서 보기는 됩니다.
- **안전한 저장:** 저장에 실패하면 안내하고 화면과 저장소를 이전 상태로 둡니다. 저장소를 열 수 없으면 빈 저장소로 바꾸지 않고 다시 시도·Finder에서 보기·종료를 제안합니다.

### 첫 버전 전체 범위

| ID | 기능 | 상태 |
| --- | --- | --- |
| F01 | Board 생성·이름 변경·보관·보관 해제 | 구현됨 |
| F02 | 중첩 Wing과 파일·폴더·웹 링크 항목 | 구현됨 |
| F03 | 표시 이름, Wing 위치, 형제 순서 편집 | 구현됨 |
| F04 | 연결 대상 교체, 현재 대상 열기·Finder 표시 | 구현됨 |
| F05 | 구성 변경 자동 기록, 재실행 후 유지 | 구현됨 |
| F11 | 연결 실패 표시와 재연결 | 구현됨 |
| F06 | 이력 목록과 날짜·시점별 읽기 전용 구성 조회 | 구현됨 |
| F07 | 두 구성의 차이 비교 | 구현됨 |
| F08 | 과거 구성 복원, 그 구성에서 새 Board 만들기 | 구현됨 |
| F09 | 체크포인트(이름, 진행 메모, 다음 할 일) | 구현됨 |
| F10 | 체크포인트 이미지 첨부 | 보류(W23, [0041](docs/decisions/0041-defer-checkpoint-image-attachment.md)) |
| F12 | Board 내보내기·가져오기 | 구현됨(W24 내보내기, W25 가져오기) |

작업 항목에는 아이콘 보기(W28)와 Bishop 용도 아이콘(W29)이 더해졌습니다. 마지막으로 Release 성능 측정(W26)과
실사용·최소 OS(macOS 26) 호환성 검증(W27)을 합니다. 성능 측정 결과와 다시 재는 방법은
[docs/performance-baseline.md](docs/performance-baseline.md)에 있습니다(개발 기기 수치이며 목표 수치는 두지 않습니다). 작업 항목 전체는 [docs/work-items.yaml](docs/work-items.yaml)에 있습니다.

---

## 지키는 것

[PRD §5](docs/PRD.md)의 데이터 불변식 중 사용자에게 중요한 것입니다.

- 앱은 연결한 원본 파일·폴더를 **옮기거나 복사·수정·삭제하지 않습니다.** 제거는 Board에서 빼는 것뿐입니다.
- 항목은 이름·위치·대상이 바뀌어도 같은 항목으로 남고, 과거 기록은 바뀌지 않습니다.
- 이력은 자동으로 정리·삭제하지 않습니다.
- 서버·계정·분석·동기화가 없습니다. 모든 데이터는 이 Mac 안에만 있습니다. 웹 링크를 여는 것은 기본 브라우저의 동작입니다.
- 파일 접근은 App Sandbox 안에서 사용자가 고른 대상에만, 읽기 전용 보안 범위 북마크로 합니다([0001](docs/decisions/0001-sandbox-file-access.md)).

---

## 요구 사항과 빌드

### 요구 사항

- macOS 26.0 이상, Apple Silicon(arm64)
- 빌드: Xcode(Swift 6 지원 버전)

개발 기기(macOS 27)와 검증용 가상 머신(macOS 26)에서 확인합니다. Release 앱의 실사용 확인은 W27에서 합니다.

### 명령줄 검증

```sh
scripts/verify.sh                    # 전체 검증: 구조·용어·빌드 설정·Debug 테스트(UI 포함)·Release 빌드·entitlement·경고 0개
SKIP_UI_TESTS=1 scripts/verify.sh    # UI 테스트 제외
scripts/vm-verify.sh                 # 같은 전체 검증을 Tart 가상 머신 안에서 실행(검증 중 키보드·마우스 사용 가능, 0029)
xcodebuild -project Fianchetto.xcodeproj -scheme Fianchetto -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/Fianchetto-verify \
  test -skip-testing:FianchettoUITests   # 단위 테스트만(스키마 이전 테스트 2개는 건너뜀, verify.sh가 따로 실행, 0031)
```

- 빌드 산출물은 `~/Documents` 밖(`~/Library/Developer/Xcode/DerivedData/Fianchetto-verify`)에 둡니다. 저장소가
  `~/Documents` 아래에 있으면 UI 테스트 러너가 문서 폴더 접근 승인 창을 띄워 테스트가 멈추기 때문입니다.
- 호스트에서 UI 테스트를 돌리는 동안에는 키보드·마우스를 쓰지 마세요. 테스트가 입력을 합성합니다. 가상 머신 준비는
  `docs/decisions/0029-ui-tests-in-tart-vm.md`를 따릅니다.
- **스냅샷 테스트:** Bishop 타일·배지 같은 작은 화면 부품을 기준 이미지와 비교합니다(라이트·다크, 0028). 기준 이미지를 새로 기록하면
  `scripts/record-snapshots.sh`로 저장소에 옮기고, 이미지를 확인한 뒤 커밋합니다. 시스템 파일 아이콘처럼 OS와 설치된 앱에 따라
  달라지는 그림은 기준 이미지에 넣지 않습니다.
- **README 이미지:** `scripts/vm-capture-readme-screenshots.sh`가 샘플 Board를 만들어 창을 찍습니다. 절차는 [docs/images/CAPTURE.md](docs/images/CAPTURE.md).
- **데이터 위치:** 앱은 sandbox 컨테이너의 `~/Library/Containers/<번들 ID>/Data/Library/Application Support/Fianchetto/`에 저장합니다.
  Release(설치해서 쓰는 앱)는 `io.github.u-nae.Fianchetto`, Debug(Xcode 실행·테스트)는 `io.github.u-nae.Fianchetto.debug`라
  저장소가 서로 다릅니다(0033). 개발 중 만든 Board는 설치한 앱에 보이지 않습니다.
  단위 테스트는 임시 디렉토리만 쓰고, UI 테스트는 Debug 컨테이너 안의 별도 테스트 폴더를 씁니다.

---

## 구조

한 앱 target에 기능별 폴더를 두고, 의존은 위에서 아래로만 흐릅니다.

```text
Fianchetto/
  App/           진입점, 의존성 조립, 메뉴(Commands)
  Features/      SwiftUI 화면과 @Observable @MainActor 화면 상태 (BoardBrowser: 트리·아이콘 보기·이력·비교, Shared)
  Services/      구성 변경 커밋, Bishop 연결, 대상 교체, 연결 상태 확인, 보관, 열기
  Domain/        순수 Swift 값 타입과 규칙 (구성 스냅샷, 트리 검증, 편집 연산, 이력, 차이 계산, 비교 트리) — Foundation만 사용
  Persistence/   SwiftData 스키마 V1, 마이그레이션 계획, 저장소 열기·복구, 저장소 어댑터
  Platform/      AppKit·파일 시스템 어댑터 (파일 선택 창, NSWorkspace, 보안 범위 북마크, 로그)
  Assets.xcassets 색(Color Set), 앱 아이콘, 커스텀 심볼(Bishop·Board·Wing)
FianchettoTests/     Swift Testing 단위·서비스·화면 상태 테스트 (실제 SwiftData, 임시 디렉토리), 스냅샷 테스트(Snapshots/)
FianchettoUITests/   XCUITest 핵심 흐름, README 화면 캡처
scripts/             검증 스크립트, 디자인 자산 생성 스크립트(design/), README 캡처 스크립트
docs/                기준 문서, 결정 기록, 작업 항목, 디자인 규칙, README 이미지(images/)
```

기술 선택: Swift 6(strict concurrency complete), SwiftUI, SwiftData, App Sandbox, 앱의 외부 패키지 0개(테스트 전용 스냅샷 도구만, 0028).
현재 구성은 최신 구성 기록(revision)을 가리키는 방식으로 저장합니다([0007](docs/decisions/0007-current-configuration-is-revision-pointer.md)).

---

## 개발 절차

1. **명세 게이트:** 작업 항목(W01–W29)마다 `fianchetto-spec-gate`로 Gherkin 명세를 쓰고 독립 비평을 통과시킵니다.
   산출물은 `.spec-gate/runs/`에 남습니다.
2. **TDD:** 게이트가 넘긴 test obligation을 테스트 이름에 표기하고(`[W14-open-moved-target] …`), 수용 기준(A01–A18)은 태그로 연결합니다.
   구현 뒤 변이 검사로 테스트가 동작을 실제로 잡는지 확인합니다.
3. **검증:** `scripts/verify.sh` 전체 통과(경고 0개 포함). 빌드 성공·테스트 통과·실제 환경 확인을 구분해 보고합니다.
4. **브랜치·PR:** 작업 항목마다 `feature/wNN-<slug>` 브랜치와 PR을 만들고 merge commit으로 병합합니다.
   아직 병합되지 않은 항목에 의존하면 그 브랜치 위에 PR을 쌓습니다.

---

## 문서

| 문서 | 내용 |
| --- | --- |
| [docs/PRD.md](docs/PRD.md) | 제품 동작, 데이터 불변식, 수용 기준(A01–A18) |
| [docs/TECH_STACK.md](docs/TECH_STACK.md) | 기술 선택 |
| [docs/decisions/](docs/decisions/) | 기준 문서의 공백·모순 해소와 이후 결정 기록(0001부터 번호순) |
| [docs/work-items.yaml](docs/work-items.yaml) | 구현 작업 항목과 진행 상태 |
| [docs/DESIGN.md](docs/DESIGN.md) | 시각 디자인 규칙(초안): 색, 기호, 상태 표현, 메뉴·키보드, 이력·아이콘 보기·비교 화면 |
| [docs/design/](docs/design/) | 디자인 레퍼런스(REFERENCES.md)와 네이티브 동작 점검 기록(AUDIT-날짜.md) |
| [docs/images/CAPTURE.md](docs/images/CAPTURE.md) | README 이미지 촬영 절차 |
| [CLAUDE.md](CLAUDE.md) | 개발 규칙 |
