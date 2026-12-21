# W26 성능 측정 데이터와 Release 측정 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 기준 규모의 검증 데이터(프로젝트 10개, 선택 프로젝트 Node 500개 중 가상 그룹 50개, revision 1,000개)를 결정적으로 만들고, 동작별 디코딩 범위를 테스트로 고정한 뒤, 측정 전용 번들 식별자의 Release 빌드로 여덟 수치와 화면 확인 여덟 조작을 재서 완료 상태의 기준 측정 결과를 저장소에 남긴다(A17).

**Architecture:** 생성기는 테스트 target의 순수 코드 `SampleData`가 시드에서 `BoardImportPlan` 열 개를 만들고 `ProjectStore.importProject`로 쓴다(앱 target에 넣지 않는다). 디코딩 범위는 `ProjectStore`에 주입하는 관찰 지점으로 본다. 측정은 테스트 target의 `MeasurementRun`이 주입된 시계·동작으로 실행해 `MeasurementRecord`(JSON)를 쓰고, 스크립트가 Release 구성 + 측정 전용 번들 식별자로 이 실행과 앱 수준 측정을 돌린다. 기준 측정 결과는 테스트 target의 Swift 소스에 JSON 문자열로 커밋하고 `BaselineResult` 검사기가 완료 상태를 확인한다.

**Tech Stack:** Swift 6(strict concurrency), SwiftData, Swift Testing, `xcodebuild`, `xcrun xctrace`, `top`, `footprint`, OSSignposter.

**Spec:** `.spec-gate/runs/t-w26-cc250b95/spec-brief.md`(READY handoff의 렌더. 명세 게이트가 brainstorming을 대신했다). 시나리오 원문 `.spec-gate/runs/t-w26-cc250b95/specs/revision-1/task-W26.feature`. 결정 `docs/decisions/0042-performance-measurement-on-dev-device.md`, 선례 `0033`(번들 ID 분리), `0031`(격리 실행), `0029`(UI 테스트는 VM), `0023`(날짜 조회는 분 단위), `0041`(첨부 보류).

## Global Constraints

- 작업 브랜치 `feature/w26-performance`(기반 `main` f97f805, 이미 만들어져 있다). 기본 브랜치에 직접 커밋하지 않는다. 첫 커밋은 게이트 산출물·결정 기록 0042·이 계획·W26 상태 줄이다(Task 1).
- **모든 테스트의 이름에 그 테스트가 증명하는 obligation_id를 넣는다.** 형식 `@Test("[W26-…] 동작 서술")`. A17을 증명하는 테스트에는 `.tags(.A17)`(`AcceptanceTags.swift`에 없으면 더한다).
- **기준 문서 `docs/PRD.md`·`docs/TECH_STACK.md`, `docs/work-items.yaml`의 W26 상태 줄 외 내용, `docs/decisions/`의 기존 기록을 이 브랜치에서 고치지 않는다**(`/spec-cycle:verify`가 거부한다). `docs/DESIGN.md`·`README.md`와 새 문서는 고쳐도 된다.
- **설치된 Release 앱(`/Applications/Fianchetto.app`, 번들 식별자 `io.github.u-nae.Fianchetto`)과 그 컨테이너를 읽지도 쓰지도 실행하지도 않는다.** 측정 전용 번들 식별자는 `io.github.u-nae.Fianchetto.perf`다. 이 값이 아닌 Release 구성으로 테스트나 앱을 실행하지 않는다.
- 배포 대상 macOS 26.0. 의존 방향 `Features → Services → Domain`, Domain은 `Foundation`만 import. 앱 target 외부 패키지 0개. `SchemaV1`을 바꾸지 않는다. 생성기·측정 실행기·기준 결과 검사기는 테스트 target(`FianchettoTests/Performance/`)에 둔다.
- 기준 규모(글자 그대로): 프로젝트 10개, 선택 프로젝트 Node 500개(가상 그룹 50개), revision 1,000개(순번 1..1,000), 현재 revision은 순번 1,000. 나머지 9개는 각각 Node 20개·revision 20개이고 하나는 보관 상태다. 기본 시드는 `26`이다.
- 검증 데이터의 모양: 기록 시각은 `Date(timeIntervalSinceReferenceDate: 800_000_000)`에서 순번마다 3,600초씩 늘린다. 순번 600에 체크포인트가 있다. 순번 200·400·800·1,000의 구성은 서로 다르다. 참조는 접근 정보 없음(빈 `Data()`)이고 경로는 모두 `/fianchetto-sample/` 아래다. 첨부는 없다. 무작위·현재 시각·`UUID()`를 쓰지 않는다(모두 시드에서 만든다).
- 자동 측정 항목 일곱 개(이름 글자 그대로): `revision 저장 지연`, `과거 구성 표시 시간`, `비교 시간`, `Board 열기 시간`, `이력 첫 묶음 시간`, `DB 크기`, `첨부 크기`. 시간 항목은 대상마다 5회 이상 재서 중앙값·최댓값·반복 횟수를 밀리초로 남긴다. 대상: 과거 구성 표시는 순번 1·500·999, 비교는 (순번 1, 현재)·(순번 999, 현재). 저장 지연은 검증 데이터의 사본에서 재고 첫 편집 전 revision 수 1,000을 남긴다.
- 기준 측정 결과의 수치 항목 여덟 개: `시작 시간`, `유휴 CPU`, `유휴 메모리`, `revision 저장 지연`, `과거 구성 표시 시간`, `비교 시간`, `DB 크기`, `첨부 크기`. 화면 확인 조작 여덟 개와 구간 시간 기록 여부는 feature의 'W26-baseline-screen-check' 표 그대로다. 유휴 구간은 현재 구성이 보인 뒤 입력 없이 60초다.
- 측정은 합격 기준·목표 수치를 두지 않는다. 시간으로 실패하는 단언을 쓰지 않는다. 시계는 주입하고 실제 측정은 `ContinuousClock`을 쓴다. sleep을 쓰지 않는다(유휴 60초는 스크립트의 `top` 표본 수집이 맡는다).
- 측정 요청 표시는 환경 값 `FIANCHETTO_MEASURE=1`이다(`xcodebuild`에는 `TEST_RUNNER_FIANCHETTO_MEASURE=1`). 평소 검증(`verify.sh`, `vm-verify.sh`)에는 측정을 넣지 않는다.
- 로그·signpost·측정 기록·기준 측정 결과에 구성 내용(이름, 경로, 메모)을 남기지 않는다. signpost 이름은 고정 문자열이다.
- 테스트: Persistence·Service는 임시 디렉터리의 실제 SwiftData 저장소, mock 금지. 임시 디렉터리는 테스트가 정리한다. 검증 데이터는 프로세스마다 한 번 만든 읽기 전용 원본을 테스트마다 복제해 쓴다(원본을 고치는 테스트는 없다).
- 단위 테스트 실행: `sh /private/tmp/claude-501/s/247361727797/scratchpad/unit26.sh <Suite|ALL>`(Task 1에서 만든다. `xcodebuild … test -skip-testing:FianchettoUITests [-only-testing:FianchettoTests/<Suite>]`, DerivedData는 `~/Library/Developer/Xcode/DerivedData/Fianchetto-verify`, 로그는 스크래치패드). 아래 `UNIT <Suite>`는 이 명령이다. 실패 메시지는 `xcrun xcresulttool get test-results summary --path <최신 xcresult>`의 `testFailures`로 읽는다.
- **XCUITest를 호스트에서 실행하지 않는다.** `scripts/vm-verify.sh`(Tart VM, macOS 26)로만 돌린다. 이 계획은 UI 테스트를 더하지 않는다.
- 경고 0개. 커밋 메시지 `[Area] Imperative subject`(영어, 72자 이하), 본문은 왜, 롱대시·이모지 금지, 마지막 줄 `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.

## Review Focus

- Release 앱의 평소 시작이 바뀌지 않는지: 테스트 환경이 아니면 Release는 지금처럼 기본 저장소를 열고, Release에서는 UI 테스트용 환경 값(`FIANCHETTO_UI_TEST_ID`)을 무시해야 한다. Task 1에 두 경우 테스트를 둔다.
- 시드의 경계(0, `UInt64.max`)에서도 생성기가 규모와 구성 규칙을 지키는지. Task 2에 두 시드 테스트를 둔다.
- 이전 실행이 남긴 측정 기록이 이번 실행의 것으로 읽히는 경우: 실행을 시작할 때 출력 폴더의 이전 기록을 지우고, 실패한 실행은 기록을 남기지 않아야 한다. Task 4에 테스트를 둔다.
- 측정 스크립트가 잘못된 번들 식별자로 빌드하거나 설치 앱의 컨테이너 경로를 다루는 경우: 스크립트는 빌드 산출물의 번들 식별자가 `io.github.u-nae.Fianchetto.perf`가 아니면 실행 전에 멈춰야 한다. Task 5에 `scripts/tests/check-scripts-test.sh` 검사를 둔다.
- 디코딩 관찰 지점이 Release 동작을 바꾸는 경우: 앱 조립은 관찰 지점을 주지 않고(기본값 무동작), 관찰 지점은 revision ID만 받는다. Task 3에 "관찰 지점 없이 연 저장소의 읽기 결과가 같다" 테스트를 둔다.

---

### Task 1: 준비와 테스트 호스트 보호

**Obligations:** W26-test-host-opens-no-store

**Files:**
- Modify: `Fianchetto/App/AppComposition.swift`
- Modify: `FianchettoTests/Domain/AcceptanceTags.swift`(`A17`이 없으면)
- Test: `FianchettoTests/AppFoundationTests.swift`(같은 파일에 더한다. 조립 테스트가 다른 파일에 있으면 그 파일)
- Create: `/private/tmp/claude-501/s/247361727797/scratchpad/unit26.sh`

**Interfaces:**
- Produces: `AppComposition.launchMode(environment: [String: String] = ProcessInfo.processInfo.environment, isDebugBuild: Bool = AppComposition.isDebugBuild) -> LaunchMode`, `AppComposition.isDebugBuild: Bool`(`#if DEBUG`로 정한 상수). `LaunchMode`는 테스트에서 비교할 수 있게 `storeURL`을 꺼내는 도우미를 테스트 쪽에 둔다(타입을 Equatable로 만들지 않는다: `lastBoard`가 existential이다).

- [ ] **Step 1: 스크립트와 첫 커밋.** `unit26.sh`를 만든다(W25의 `unit25.sh`와 같은 모양, 로그는 스크래치패드 `w26-logs/`). `git add .spec-gate/runs/t-w26-cc250b95 docs/decisions/0042-performance-measurement-on-dev-device.md docs/superpowers/plans/2026-12-21-w26-performance.md docs/work-items.yaml` 뒤 커밋 `[Spec] Add the W26 measurement gate artifacts and plan`.
- [ ] **Step 2: 실패하는 테스트를 쓴다.**
  - `@Test("[W26-test-host-opens-no-store] 테스트 실행을 품고 시작한 앱은 빌드 구성과 관계없이 기본 저장소를 열지 않는다", arguments: [true, false])`: `launchMode(environment: ["XCTestConfigurationFilePath": "/x"], isDebugBuild: flag)`가 `.unitTestHost`다.
  - `@Test("Release 빌드는 테스트 환경이 아니면 기본 저장 위치를 연다")`: `launchMode(environment: [:], isDebugBuild: false)`가 `.app`이고 `storeURL == (try? StoreOpener.defaultStoreURL())`.
  - `@Test("Release 빌드는 UI 테스트용 환경 값을 무시한다")`: `launchMode(environment: ["FIANCHETTO_UI_TEST_ID": "abc"], isDebugBuild: false)`의 `storeURL`이 기본 저장 위치다.
  - `@Test("Debug 빌드의 UI 테스트 환경은 전용 저장소를 쓴다")`: `isDebugBuild: true`, 같은 환경에서 `storeURL`의 마지막 두 경로 요소가 `abc/Fianchetto.store`다.
- [ ] **Step 3: RED 확인.** `UNIT AppFoundationTests` → 컴파일 실패(`isDebugBuild` 인자 없음).
- [ ] **Step 4: 구현.** `XCTestConfigurationFilePath` 검사를 `#if DEBUG` 밖으로 꺼내 맨 앞에 둔다. UI 테스트 분기는 `if isDebugBuild, let id = …`로 바꾸고 `#if DEBUG`를 없앤다(선택 창 초기 폴더 설정 포함). `isDebugBuild`만 `#if DEBUG`로 정한다.
- [ ] **Step 5: GREEN 확인.** `UNIT AppFoundationTests` → TEST SUCCEEDED. `UNIT ALL` → TEST SUCCEEDED.
- [ ] **Step 6: 커밋** `[App] Keep the test host away from the store in every build`.

### Task 2: 검증 데이터 생성기

**Obligations:** W26-data-scale, W26-data-deterministic, W26-data-seed-varies, W26-data-valid-trees, W26-data-history-kinds, W26-data-shape-for-checks, W26-data-stays-in-folder, W26-data-opens-in-app-store

**Files:**
- Create: `FianchettoTests/Performance/SampleData.swift`, `FianchettoTests/Performance/SampleStore.swift`
- Test: `FianchettoTests/Performance/SampleDataTests.swift`

**Interfaces:**
- Consumes: `BoardImportPlan`, `ProjectStore.importProject(_:attachmentFileNames:)`, `ConfigurationEditor.apply`, `SnapshotCodec`, `SnapshotValidator`, `RevisionCause.storedForm`, `StoreOpener`.
- Produces:
  ```swift
  struct SeededGenerator: RandomNumberGenerator { init(seed: UInt64) }   // SplitMix64
  enum SampleData {
      static let defaultSeed: UInt64 = 26
      static let pathRoot = "/fianchetto-sample"
      static let baseDate = Date(timeIntervalSinceReferenceDate: 800_000_000)
      struct Scale: Equatable, Sendable, Codable { var projects = 10, nodes = 500, groups = 50, revisions = 1_000 }
      /// 첫 요소가 선택 프로젝트다. origin은 nil, 마지막 revision의 원인은 편집 종류다.
      static func plans(seed: UInt64) -> [BoardImportPlan]
  }
  /// 임시 폴더의 검증 데이터 저장소. 원본은 프로세스마다 한 번 만들고 clone()이 복제본을 준다.
  struct SampleStore: Sendable {
      let directory: URL; let storeURL: URL; let selectedProjectID: UUID
      let revisionIDs: [Int: UUID]        // 선택 프로젝트의 순번 → revision ID
      let otherProjectIDs: [UUID]
      static func write(seed: UInt64, to directory: URL) async throws -> SampleStore
      static func clone(seed: UInt64 = SampleData.defaultSeed) async throws -> SampleStore   // 호출자가 directory를 지운다
  }
  ```

- [ ] **Step 1: 실패하는 테스트를 쓴다**(`SampleDataTests`, 각 이름 앞에 obligation ID).
  - `[W26-data-scale]`: `plans(seed: 26)`이 10개, 첫 계획의 revision 1,000개에 순번이 1...1,000, 마지막 구성(디코딩)의 Node 500개 중 `kind == .group` 50개, `project.currentRevisionID`가 순번 1,000의 ID, 나머지 9개는 revision 20개·마지막 구성 Node 20개, 그중 정확히 하나가 `archivedAt != nil`. `arguments: [0, 26, UInt64.max]`로 규모만 다시 확인한다.
  - `[W26-data-deterministic]`: `plans(seed: 26) == plans(seed: 26)`. 두 폴더에 `write`한 뒤 `allStoreRows`(기존 `ExportTestSupport`의 도우미)가 같다.
  - `[W26-data-seed-varies]`: `plans(seed: 27)`의 규모가 같고 선택 프로젝트의 마지막 `snapshotData`가 시드 26과 다르다.
  - `[W26-data-valid-trees]`: 모든 계획의 모든 revision에서 `SnapshotValidator.violations(...)`가 비어 있다. 원인이 renameNode·move·replaceTarget인 revision은 바로 앞 revision과 Node ID 집합이 같다.
  - `[W26-data-history-kinds]`: 순번 1은 `created`이고 Node 0개. 순번 2...1,000은 앞과 `snapshotData`가 다르다. 원인 집합이 addGroup 또는 addLinkedItems 또는 addWebLink, renameNode, move, remove, replaceTarget, restored를 모두 포함한다.
  - `[W26-data-shape-for-checks]`: `recordedAt`이 순번 n에서 `baseDate + 3600 * (n - 1)`. 순번 600의 새 revision ID에 연결된 체크포인트가 1개 이상. 순번 200·400·800·1,000의 구성이 서로 다르다(여섯 쌍). 모든 체크포인트의 `attachments`가 비어 있다.
  - `[W26-data-stays-in-folder]`: 빈 임시 폴더 `root/store`에 `write`한 뒤 `root`의 항목이 `store` 하나뿐이다. 모든 참조의 `initialPath`가 `/fianchetto-sample/`로 시작하고 저장소의 참조 `bookmarkData`가 비어 있다. Board 이름·Node 이름·메모가 `plans(seed:)`의 값과 같다(시드에서 나온 값).
  - `[W26-data-opens-in-app-store]`: `StoreOpener.open(at: storeURL)`로 연 `ProjectStore`의 `projectListings()`가 10개다.
- [ ] **Step 2: RED 확인.** `UNIT SampleDataTests` → 컴파일 실패(타입 없음).
- [ ] **Step 3: `SampleData.plans(seed:)` 구현.** 선택 프로젝트는 순번 1(빈 구성) 뒤 999개의 연산을 `ConfigurationEditor.apply`로 차례로 적용한다. 연산 일정은 시드에서 고르되 다음을 지킨다: 마지막에 Node 500·그룹 50이 되도록 추가·제거 수를 미리 정한다(그룹은 깊이 4 이하), 복원은 다섯 번이고 두 순번 앞의 구성으로 되돌리며 순번 200·400·600·800·1,000 근처(±5)에 두지 않는다, 순번 190~1,000 구간에 추가·이름 변경이 고르게 있어 네 순번의 구성이 달라진다. 연결 대상 교체는 새 참조를 만든다. UUID는 `SeededGenerator`의 바이트로 만든다. 구성 기록은 `SnapshotCodec.encode`의 바이트다. 체크포인트 20개는 순번 50의 배수 20곳(600 포함)에 붙인다.
- [ ] **Step 4: `SampleStore.write`·`clone` 구현.** `write`는 `StoreOpener.open`으로 연 `ProjectStore`에 계획마다 `importProject(plan, attachmentFileNames: [:])`를 부른다. `clone`은 actor로 보호한 원본(임시 폴더 `fianchetto-sample-<seed>`, 처음 쓸 때 지우고 다시 만든다)을 새 임시 폴더로 `FileManager.copyItem`한다.
- [ ] **Step 5: GREEN 확인.** `UNIT SampleDataTests` → TEST SUCCEEDED.
- [ ] **Step 6: 커밋** `[Perf] Add the seeded sample data generator`.

### Task 3: 디코딩 범위와 오프라인

**Obligations:** W26-history-open-bounded, W26-history-more-bounded, W26-decode-only-touched, W26-launch-decodes-last-opened-only, W26-offline-no-network-entitlement, W26-offline-view-compare-restore

**Files:**
- Modify: `Fianchetto/Persistence/ProjectStore.swift`
- Create: `FianchettoTests/Performance/SampleBrowser.swift`
- Test: `FianchettoTests/Performance/DecodeScopeTests.swift`, `FianchettoTests/Performance/OfflineTests.swift`

**Interfaces:**
- Consumes: Task 2의 `SampleStore`, 기존 `BoardBrowserModel`·`AppComposition.makeModel`의 조립 순서, `InMemoryLastBoard`.
- Produces:
  ```swift
  // ProjectStore.init에 인자를 더한다(기본값 무동작). 구성 기록을 해석하는 읽기 경로마다 그 revision ID로 부른다:
  // snapshot(revisionID:), currentSnapshot(projectID:), appendRevision의 현재·복원 대상 읽기. 내보내기 읽기는 부르지 않는다.
  init(container:, beforeSave:, beforeExportRead:, onSnapshotDecode: @escaping @Sendable (UUID) -> Void = { _ in })

  /// 검증 데이터 복제본 위의 실제 모델. 디코딩된 revision ID와 연 저장소 위치를 모은다.
  @MainActor struct SampleBrowser {
      let sample: SampleStore; let model: BoardBrowserModel; let lastBoard: InMemoryLastBoard
      init(sample: SampleStore, lastBoardID: UUID?, now: Date)      // start()는 부르지 않는다
      var decoded: Set<UUID> { get }; func resetDecoded(); var openedStoreURLs: [URL] { get }
      func selectedSequences() -> Set<Int>      // decoded 가운데 선택 프로젝트의 것을 순번으로
      func otherDecoded() -> Set<UUID>          // decoded 가운데 선택 프로젝트 것이 아닌 것
  }
  ```
  `now`는 순번 1,000의 기록 시각 뒤 하루로 준다(날짜 조회의 처음 값).

- [ ] **Step 1: 실패하는 테스트를 쓴다**(모두 `.tags(.A17)`).
  - `[W26-history-open-bounded]`: 선택 프로젝트를 연 뒤 `resetDecoded()`, 이력 탭을 연다. `model.history.rows`의 revision 행 수가 `HistoryPanelModel.pageSize`와 같고 다음 묶음이 남아 있다(`hasMore`, 비평 F-W26-12: 묶음 뒤에 읽지 않은 revision이 남는다). `decoded`가 비어 있다.
  - `[W26-history-more-bounded]`: 이어서 다음 묶음을 읽으면 더해진 행이 `pageSize`와 같고 `decoded`가 비어 있다.
  - `[W26-decode-only-touched]`: `arguments:`로 아홉 동작을 돌린다. 동작마다 `resetDecoded()` 뒤 실행하고 `selectedSequences()`가 허용 집합의 부분집합, `otherDecoded()`가 허용 집합의 부분집합인지 본다. 허용 집합은 feature 표 그대로다: 다른 프로젝트를 골랐다가 다시 고름 `{1000}`/그 프로젝트의 현재 revision, 과거 400 `{400}`, 400을 보다가 현재와 비교 `{400, 1000}`, 200과 800 비교 `{200, 800}`, 400으로 복원 `{400, 1000, 1001}`, 400에서 새 프로젝트 `{400}`/새 프로젝트의 첫 revision, 이름 변경 `{1000, 1001}`, 순번 600의 체크포인트 `{600}`, 순번 300의 분으로 날짜 조회 `{300}`. 각 동작이 실제로 끝났는지(과거 구성이 보임, 비교가 열림, 현재 revision이 1,001 등)도 단언해 빈 통과를 막는다.
  - `[W26-launch-decodes-last-opened-only]`: `lastBoardID`가 선택 프로젝트인 `SampleBrowser`에서 `start()` 뒤 Board 10개가 보이고 `selectedSequences() ⊆ {1000}`, `otherDecoded()`가 비어 있다. `lastBoardID: nil`이면 `decoded`가 비어 있다.
  - `@Test("관찰 지점 없이 연 저장소의 읽기 결과가 같다")`: 같은 복제본을 관찰 지점 있는 `ProjectStore`와 없는 것으로 열어 `snapshot(revisionID:)`(순번 400)이 같다.
  - `[W26-offline-no-network-entitlement]`: `SecTaskCopyValueForEntitlement(SecTaskCreateFromSelf(nil)!, key, nil)`이 `com.apple.security.network.client`와 `com.apple.security.network.server`에서 nil이고, `com.apple.security.app-sandbox`에서 true다(테스트가 sandbox 안에서 돈다는 것까지 본다).
  - `[W26-offline-view-compare-restore]`: 위 권한 단언 뒤 선택 프로젝트에서 순번 400을 골라 과거 구성이 읽기 전용으로 보이고, 현재와 비교해 차이가 1개 이상이고, 복원 뒤 현재 revision이 순번 1,001·원인 restored이며 순번 1...1,000의 요약(ID·순번·시각·원인)이 복원 전과 같다.
- [ ] **Step 2: RED 확인.** `UNIT DecodeScopeTests` → 컴파일 실패(`onSnapshotDecode`, `SampleBrowser` 없음).
- [ ] **Step 3: 구현.** `ProjectStore`에 관찰 지점을 더한다. `SampleBrowser`는 `AppComposition.makeModel`과 같은 서비스 조립을 쓰되 `openStore`가 연 URL을 기록하고 `ProjectStore`에 관찰 지점을 준다(북마크는 기존 `ScriptedBookmarkSystem`). 앱의 `AppComposition`은 고치지 않는다.
- [ ] **Step 4: GREEN 확인.** `UNIT DecodeScopeTests`, `UNIT OfflineTests` → TEST SUCCEEDED. 표의 어느 행이 실패하면 표를 넓히지 않는다: 그 동작이 다루지 않는 revision을 디코딩하는 것이므로 `superpowers:systematic-debugging`으로 원인을 찾아 앱 코드를 고친다(고친 내용은 Ruling으로 남긴다).
- [ ] **Step 5: 커밋** `[Perf] Pin which revisions each action decodes`.

### Task 4: 측정 실행기와 측정 기록

**Obligations:** W26-measure-opens-sample-store-only, W26-measure-refuses-installed-bundle, W26-measure-opt-in, W26-measure-requested-must-record-all, W26-measure-no-threshold, W26-measure-operation-failure, W26-measure-timings, W26-measure-save-latency, W26-measure-sizes, W26-measure-conditions, W26-measure-debug-not-baseline

**Files:**
- Create: `FianchettoTests/Performance/MeasurementRecord.swift`, `FianchettoTests/Performance/MeasurementRun.swift`, `FianchettoTests/Performance/PerformanceMeasurementTests.swift`(요청했을 때만 도는 실제 측정)
- Test: `FianchettoTests/Performance/MeasurementRunTests.swift`

**Interfaces:**
- Consumes: Task 2 `SampleStore`, Task 3 `SampleBrowser`.
- Produces:
  ```swift
  struct MeasurementRecord: Codable, Equatable, Sendable {
      struct Timing: Codable, Equatable, Sendable { var target: String; var medianMs: Double; var maxMs: Double; var count: Int }
      struct Conditions: Codable, Equatable, Sendable {
          var scale: SampleData.Scale; var seed: UInt64
          var buildConfiguration: String      // "Release" | "Debug"
          var notBaseline: Bool               // Release가 아니면 true("기준 아님")
          var bundleIdentifier: String; var testabilityEnabled: Bool
          var osVersion: String; var deviceModel: String; var measuredAt: Date
      }
      var conditions: Conditions
      var timings: [String: [Timing]]         // 키는 항목 이름 그대로
      var revisionCountBeforeSaveLatency: Int?
      var databaseBytes: Int?; var attachmentBytes: Int?; var attachmentNote: String?   // 첨부가 없으면 "첨부 없음"
      static let automaticItems: [String]     // 일곱 개
      var missingAutomaticItems: [String] { get }
  }
  enum MeasurementError: Error, Equatable { case installedBundleIdentifier, operationFailed(item: String), incomplete(missing: [String]) }
  struct MeasurementOperations: Sendable {      // 실제 구현은 SampleBrowser를 쓴다. 테스트는 가짜를 준다.
      var prepare: @Sendable () async throws -> Void                          // 검증 데이터를 만들고 저장소를 연다
      var timed: [(item: String, target: String, run: @Sendable () async throws -> Void)]
      var sizes: @Sendable () async throws -> (databaseBytes: Int, attachmentBytes: Int)
      var revisionCountBeforeSaveLatency: @Sendable () async throws -> Int
      var openedStoreURLs: @Sendable () async -> [URL]
  }
  enum MeasurementRun {
      static let installedBundleIdentifier = "io.github.u-nae.Fianchetto"
      static func isRequested(_ environment: [String: String]) -> Bool      // FIANCHETTO_MEASURE == "1"
      /// 요청이 없으면 아무것도 하지 않고 nil. 있으면 output의 이전 기록을 지우고 측정한 뒤 record.json을 쓴다.
      static func run(environment: [String: String], bundleIdentifier: String, isDebugBuild: Bool, testabilityEnabled: Bool,
                      iterations: Int, seed: UInt64, output: URL, now: Date, osVersion: String, deviceModel: String,
                      elapsed: @Sendable (@Sendable () async throws -> Void) async throws -> Duration,
                      operations: MeasurementOperations) async throws -> MeasurementRecord?
      static func liveOperations(seed: UInt64) -> MeasurementOperations
  }
  ```

- [ ] **Step 1: 실패하는 테스트를 쓴다**(`MeasurementRunTests`). 가짜 동작과 가짜 시계(`elapsed`가 정한 `Duration`을 돌려준다)를 쓰는 것은 실행기의 규칙을 보는 테스트이고, `liveOperations`를 쓰는 것은 실제 검증 데이터에서 도는 테스트다.
  - `[W26-measure-opt-in]`: `environment: [:]`이면 `run`이 nil, `prepare`가 불리지 않고 `output`에 파일이 없다.
  - `[W26-measure-refuses-installed-bundle]`: `bundleIdentifier: "io.github.u-nae.Fianchetto"`이면 `.installedBundleIdentifier`를 던지고 `prepare`·`timed`·`sizes`가 한 번도 불리지 않으며 `output`에 파일이 없다(비평 F-W26-11: 이 테스트는 생성기를 먼저 돌리지 않는다).
  - `[W26-measure-no-threshold]`: `elapsed`가 3,600초를 돌려줘도 `run`이 성공하고 `maxMs == 3_600_000`. 인코딩한 JSON의 키에 `threshold`, `target`(Timing의 `target` 제외), `goal`, `limit`이 없다(`MeasurementRecord`에 그런 칸이 없음을 키 목록으로 본다).
  - `[W26-measure-operation-failure]`: 가짜 동작 하나가 던지면 `.operationFailed(item:)`가 나오고 `output`에 `record.json`이 없다. 시작 전에 `output`에 이전 `record.json`을 넣어 두면 실패 뒤에도 없다(Review Focus).
  - `[W26-measure-requested-must-record-all]`: `timed`에서 `비교 시간`을 뺀 가짜 동작으로 요청하면 `.incomplete(missing: ["비교 시간"])`을 던지고 기록을 쓰지 않는다.
  - `[W26-measure-timings]`: `liveOperations(seed: 26)`, `iterations: 5`로 실제 실행한다. `timings["과거 구성 표시 시간"]`의 대상이 `순번 1`·`순번 500`·`순번 999`, `timings["비교 시간"]`이 `순번 1과 현재`·`순번 999와 현재`, `Board 열기 시간`·`이력 첫 묶음 시간`이 대상 하나씩이고, 모든 Timing이 `count == 5`, `0 <= medianMs <= maxMs`다. 가짜 시계 테스트 하나로 중앙값을 따로 본다: 경과 `[5, 1, 9, 3, 7]`ms이면 `medianMs == 5`, `maxMs == 9`.
  - `[W26-measure-save-latency]`: 같은 실제 실행에서 `timings["revision 저장 지연"]`이 `count == 5`, `revisionCountBeforeSaveLatency == 1000`. 실행 뒤 다른 측정이 쓴 저장소의 선택 프로젝트 revision 수가 1,000이다.
  - `[W26-measure-sizes]`: `databaseBytes`가 그 저장 폴더의 `Fianchetto.store`·`-wal`·`-shm` 크기 합과 같고 0보다 크다. `attachmentBytes == 0`, `attachmentNote == "첨부 없음"`. 첨부 폴더에 10바이트 파일을 둔 가짜 `sizes`로는 `attachmentBytes == 10`, `attachmentNote == nil`.
  - `[W26-measure-conditions]`: 기록의 `scale == SampleData.Scale()`, `seed == 26`, `bundleIdentifier`·`osVersion`·`deviceModel`·`measuredAt`이 준 값 그대로. `record.json` 글자에 `SampleData.plans(seed: 26)`의 Board 이름·Node 이름·메모·`/fianchetto-sample`이 하나도 없다.
  - `[W26-measure-debug-not-baseline]`: `isDebugBuild: true`이면 `buildConfiguration == "Debug"`, `notBaseline == true`. `false`이면 `"Release"`, `false`.
  - `[W26-measure-opens-sample-store-only]`: 실제 실행 뒤 `openedStoreURLs()`가 비어 있지 않고 모두 그 실행의 검증 데이터 폴더 아래이며 `StoreOpener.defaultStoreURL()`과 같은 것이 없다.
- [ ] **Step 2: RED 확인.** `UNIT MeasurementRunTests` → 컴파일 실패.
- [ ] **Step 3: 구현.** `run`의 순서: 요청 확인 → 번들 식별자 확인 → `output`의 이전 `record.json` 삭제 → `prepare` → 항목·대상마다 `iterations`번 `elapsed` → 크기 → 누락 확인 → 기록 쓰기(임시 이름으로 쓴 뒤 이름 바꾸기). `liveOperations`: 읽기 측정은 복제본 하나의 `SampleBrowser`, 저장 지연은 별도 복제본에서 이름 변경(`beginRenameNode` → `confirmRename` 경로)을 반복한다. 반복 사이에 과거 구성·비교를 닫아 다음 반복이 같은 일을 하게 한다.
- [ ] **Step 4: `PerformanceMeasurementTests` 작성.** `@Suite(.enabled(if: MeasurementRun.isRequested(ProcessInfo.processInfo.environment)), .serialized)`, 테스트 하나 `@Test("[W26-measure-opt-in] 요청한 실행은 자동 측정 항목을 모두 기록한다")`: `Bundle.main.bundleIdentifier`, `AppComposition.isDebugBuild`, `iterations: 10`, `output: FileManager.default.temporaryDirectory.appending(path: "fianchetto-measure")`로 `run`을 부르고 결과가 nil이 아니며 `missingAutomaticItems`가 비어 있음을 단언한다.
- [ ] **Step 5: GREEN 확인.** `UNIT MeasurementRunTests` → TEST SUCCEEDED. `UNIT ALL` → TEST SUCCEEDED(측정 묶음은 건너뜀으로 보인다).
- [ ] **Step 6: 커밋** `[Perf] Add the measurement runner and its record`.

### Task 5: 기준 결과 검사기, signpost, 측정 스크립트

**Obligations:** W26-baseline-incomplete-rejected

**Files:**
- Create: `FianchettoTests/Performance/BaselineResult.swift`, `Fianchetto/Platform/AppSignpost.swift`, `scripts/measure.sh`
- Modify: `Fianchetto.xcodeproj/project.pbxproj`(앱 Release의 번들 식별자 한 줄), `Fianchetto/Features/BoardBrowser/BoardBrowserView.swift`와 관련 View(표시 signpost), `scripts/tests/check-scripts-test.sh`
- Test: `FianchettoTests/Performance/BaselineResultTests.swift`

**Interfaces:**
- Produces:
  ```swift
  struct BaselineResult: Codable, Equatable, Sendable {
      struct Metric: Codable, Equatable, Sendable {      // 값이 있거나 미측정 사유가 있다
          var name: String; var values: [Value]; var notMeasuredReason: String?
          struct Value: Codable, Equatable, Sendable { var target: String?; var value: Double; var unit: String; var maxValue: Double?; var count: Int?; var note: String? }
      }
      struct ScreenStep: Codable, Equatable, Sendable {
          var name: String; var performed: Bool; var notPerformedReason: String?
          var longestUnresponsiveMs: Double?; var belowDetectionThreshold: Bool?     // true면 값은 감지 기준(상한)이다
          var intervalMs: Double?
      }
      struct Environment: Codable, Equatable, Sendable { var kind: String; var osVersion: String; var deviceModel: String; var notMinimumOS: Bool }
      var conditions: MeasurementRecord.Conditions       // 자동 측정의 조건
      var appBuild: AppBuild                             // 앱 수준 수치를 잰 앱: buildConfiguration, bundleIdentifier
      var environment: Environment                       // kind == "개발 기기 실기"
      var tools: [String]; var hangDetectionThresholdMs: Double; var measuredOn: String   // yyyy-MM-dd
      var metrics: [Metric]; var screenCheck: [ScreenStep]
      static let metricNames: [String]                   // 여덟 개
      static let screenSteps: [(name: String, recordsInterval: Bool)]   // 여덟 개
      enum Status: String { case complete = "완료", incomplete = "미완료" }
      var missing: [String] { get }                      // 빠졌거나 값이 없는 항목·조작 이름
      var status: Status { get }
      func validateAsBaseline() throws(BaselineError)    // 미완료면 .incomplete(missing:)
  }
  ```
  signpost(고정 이름, `OSSignposter(subsystem: AppLog.subsystem, category: "measure")`): 이벤트 `BoardListShown`, `CurrentConfigurationShown`, `IconViewShown`, `HistoryShown`, `PastConfigurationShown`, `ComparisonShown`. 해당 화면 상태가 처음 그려진 뒤(`onAppear`/`onChange`)에 한 번씩 낸다. 인자를 붙이지 않는다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**(`BaselineResultTests`). 완료 상태의 견본 `BaselineResult.sampleComplete`(테스트 파일 안, 값은 임의의 수)를 두고:
  - `[W26-baseline-incomplete-rejected]` `arguments:` 네 경우: 수치 항목 하나를 `values: []`·`notMeasuredReason: "도구 오류"`로, 수치 항목 하나를 제거, 조작 하나를 `performed: false`·사유만, 조작 하나를 제거. 각각 `status == .incomplete`, `validateAsBaseline()`이 `.incomplete(missing:)`를 던지고 `missing`에 그 이름이 있다.
  - 견본 그대로는 `status == .complete`이고 던지지 않는다.
  - 구간 시간이 "기록"인 조작에서 `intervalMs`가 nil이면 미완료다. `longestUnresponsiveMs`가 nil이면 미완료다. `belowDetectionThreshold == true`이고 값이 `hangDetectionThresholdMs`와 같으면 완료다(비평 F-W26-13).
- [ ] **Step 2: RED 확인.** `UNIT BaselineResultTests` → 컴파일 실패.
- [ ] **Step 3: `BaselineResult` 구현 → GREEN.** `UNIT BaselineResultTests` → TEST SUCCEEDED.
- [ ] **Step 4: 번들 식별자 접미사.** pbxproj에서 앱 target Release 구성의 `PRODUCT_BUNDLE_IDENTIFIER`를 `"io.github.u-nae.Fianchetto$(FIANCHETTO_BUNDLE_SUFFIX)"`로 바꾼다(기본값은 빈 값이라 평소 빌드는 그대로다). `scripts/check-build-settings.sh` 실행 → 통과(Release 값 `io.github.u-nae.Fianchetto`).
- [ ] **Step 5: signpost.** `AppSignpost.swift`와 View의 이벤트 여섯 개를 더한다. `UNIT ALL` → TEST SUCCEEDED, 경고 0.
- [ ] **Step 6: `scripts/measure.sh`.** 하위 명령 세 개. 모두 DerivedData `~/Library/Developer/Xcode/DerivedData/Fianchetto-measure`, `-configuration Release FIANCHETTO_BUNDLE_SUFFIX=.perf`를 쓰고, 시작할 때 빌드 산출물의 `CFBundleIdentifier`가 `io.github.u-nae.Fianchetto.perf`가 아니면 `FAIL`을 내고 멈춘다. 설치 앱과 그 컨테이너 경로를 어디에도 쓰지 않는다. 결과는 `build/measure/`에 둔다.
  - `auto`: `TEST_RUNNER_FIANCHETTO_MEASURE=1 xcodebuild test -configuration Release ENABLE_TESTABILITY=YES FIANCHETTO_BUNDLE_SUFFIX=.perf -only-testing:FianchettoTests/PerformanceMeasurementTests`. 로그에서 통과 수가 1이 아니면 실패(0031과 같은 방향). `.perf` 컨테이너의 `tmp/fianchetto-measure/record.json`을 `build/measure/record.json`으로 복사한다.
  - `app`: 측정용 앱을 빌드하고, 검증 데이터를 `.perf` 컨테이너의 저장 위치에 넣는다(`auto`가 남긴 검증 데이터 폴더를 복사하고 마지막 Board를 선택 프로젝트로 기록). `xcrun xctrace record --template 'Time Profiler' --instrument os_signpost --launch`로 실행해 프로세스 시작부터 `CurrentConfigurationShown`까지를 시작 시간으로 뽑고, 이어서 `top -l 61 -s 1 -pid`의 CPU 평균과 `footprint`의 phys_footprint를 유휴 수치로 적는다. 5회 반복해 중앙값을 `build/measure/app.json`에 쓴다.
  - `screen`: 측정용 앱을 `xctrace`(Time Profiler, os_signpost, Hangs)로 실행해 사용자가 조작 여덟 개를 차례로 수행하고 앱을 종료할 때까지 기록한 뒤, signpost 시각으로 구간을 나누고 구간마다 가장 긴 무응답 시간을 `build/measure/screen.json`에 쓴다. 조작 순서와 구간 경계: 실행→`BoardListShown`, →`CurrentConfigurationShown`, →`IconViewShown`(트리 스크롤 구간의 끝), →`HistoryShown`(아이콘 스크롤 구간의 끝), →`PastConfigurationShown`(이력 스크롤 구간의 끝이자 과거 구성 구간), →`ComparisonShown`, →둘째 `CurrentConfigurationShown`(복원). 도구가 무응답을 보고하지 않은 구간은 감지 기준값과 `belowDetectionThreshold: true`를 쓴다.
- [ ] **Step 7: 스크립트 검사.** `scripts/tests/check-scripts-test.sh`에 더한다: `measure.sh`에 `/Applications/Fianchetto.app`과 `Containers/io.github.u-nae.Fianchetto/`(접미사 없는 경로) 문자열이 없다, 번들 식별자 확인 줄이 있다. 실행 → 통과.
- [ ] **Step 8: 커밋** `[Perf] Add the baseline checker, signposts and measure script`.

### Task 6: 측정 수행과 기준 측정 결과

**Obligations:** W26-baseline-metrics-complete, W26-baseline-release-and-scale, W26-baseline-environment-label, W26-baseline-screen-check, W26-baseline-no-sample-content

**Files:**
- Create: `FianchettoTests/Performance/BaselineMeasurement.swift`(`enum BaselineMeasurement { static let json = """…""" }`), `docs/performance-baseline.md`
- Modify: `README.md`(진행 수치와 측정 실행 방법 한 단락)
- Test: `FianchettoTests/Performance/BaselineMeasurementTests.swift`

**Interfaces:**
- Consumes: Task 4 `MeasurementRecord`, Task 5 `BaselineResult`·`scripts/measure.sh`.

- [ ] **Step 1: 실패하는 테스트를 쓴다**(`BaselineMeasurementTests`, `BaselineMeasurement.json`을 디코딩한 값 하나를 본다).
  - `[W26-baseline-metrics-complete]`(`.tags(.A17)`): `status == .complete`, `validateAsBaseline()`이 던지지 않는다. `metricNames` 여덟 개가 모두 있고 각 `values`가 비어 있지 않으며 `unit`이 비어 있지 않다. `과거 구성 표시 시간`의 대상이 3개, `비교 시간`이 2개다. JSON 키에 목표·기준 칸이 없다.
  - `[W26-baseline-release-and-scale]`(`.tags(.A17)`): `conditions.buildConfiguration == "Release"`, `notBaseline == false`, `conditions.bundleIdentifier == "io.github.u-nae.Fianchetto.perf"`, `appBuild`도 같다. `conditions.scale == SampleData.Scale()`, `seed == 26`, `testabilityEnabled == true`(비평 F-W26-15), `osVersion`·`deviceModel`·`measuredOn`·`tools`가 비어 있지 않다.
  - `[W26-baseline-environment-label]`: `environment.kind == "개발 기기 실기"`, `notMinimumOS == true`, `osVersion`이 `26.`으로 시작하지 않는다.
  - `[W26-baseline-screen-check]`(`.tags(.A17)`): `screenSteps` 여덟 개가 순서대로 있고 모두 `performed == true`, `longestUnresponsiveMs != nil`, 구간 시간 "기록" 다섯 개는 `intervalMs != nil`.
  - `[W26-baseline-no-sample-content]`: JSON 글자에 `SampleData.plans(seed: 26)`의 Board 이름·Node 이름·메모, `/fianchetto-sample`, `/Users/`가 없다.
- [ ] **Step 2: RED 확인.** `UNIT BaselineMeasurementTests` → 컴파일 실패(`BaselineMeasurement` 없음).
- [ ] **Step 3: 자동 측정과 앱 수준 측정.** `scripts/measure.sh auto` → `build/measure/record.json`. `scripts/measure.sh app` → `build/measure/app.json`. 둘 다 사용자 입력이 필요 없다. 기대: 번들 식별자 확인 통과, 측정 테스트 1개 통과.
- [ ] **Step 4: 화면 확인(사용자 조작).** 사용자에게 조작 목록 여덟 개와 순서를 한국어로 안내하고 `scripts/measure.sh screen`을 실행한다. 사용자가 조작을 끝내고 앱을 종료하면 `build/measure/screen.json`을 확인한다. **이 단계는 사용자 없이는 끝낼 수 없다.** 사용자가 자리에 없으면 Step 3까지의 결과를 보고하고 이 단계에서 멈춘다(미수행을 값으로 채우지 않는다).
- [ ] **Step 5: 기준 측정 결과를 만든다.** 세 파일을 합쳐 `BaselineMeasurement.json`을 쓴다(값을 손으로 고치지 않는다). `docs/performance-baseline.md`에 같은 수치를 표로 적는다: 측정 조건, 여덟 수치, 화면 확인 여덟 조작, "개발 기기(macOS 27) 수치이며 최소 OS(macOS 26) 수치가 아니다", 감지 기준값의 뜻, 목표 수치는 정하지 않았다는 것, 다시 재는 방법.
- [ ] **Step 6: GREEN 확인.** `UNIT BaselineMeasurementTests` → TEST SUCCEEDED.
- [ ] **Step 7: README**(27/29, 측정 문서 링크) 뒤 커밋 `[Perf] Record the baseline measurement`.

### Task 7: 마무리 검증

**Obligations:** (새 obligation 없음. 전체 확인)

- [ ] **Step 1:** `SKIP_UI_TESTS=1 scripts/verify.sh` → 통과(경고 0, Release 빌드, entitlement 검사).
- [ ] **Step 2:** `node /Users/unae/Documents/u.naee/spec-cycle/scripts/spec-cycle.mjs verify-obligations --task W26`(`--mark-done` 없이) → `uncovered_count: 0`(32/32).
- [ ] **Step 3:** `scripts/vm-verify.sh` → "OK: 가상 머신 검증 통과"(macOS 26에서 단위·UI 테스트, 측정 묶음은 건너뜀). 약 20분.
- [ ] **Step 4:** 실패가 있으면 고치고 커밋한 뒤 Step 1부터 다시 한다.

구현이 끝나면 브랜치 마무리(`superpowers:finishing-a-development-branch`) **전에** 사용자가 `/spec-cycle:verify W26`을 실행한다. done 뒤에 기준 문서 갱신(TECH_STACK '구조와 경량화 원칙'에 0042와 측정 문서 포인터)을 커밋으로 넣는다.
