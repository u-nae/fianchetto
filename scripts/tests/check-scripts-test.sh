#!/usr/bin/env bash
# 검사 스크립트 자체의 동작을 임시 fixture로 검증한다. 만든 파일은 끝에 지운다.
set -euo pipefail

SCRIPTS="$(cd "$(dirname "$0")/.." && pwd)"
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

passed=0
failed=0
expect() { # expect <설명> <기대 종료 코드 0|nonzero> <명령...>
  local description="$1" expected="$2"
  shift 2
  local status=0
  "$@" >/dev/null 2>&1 || status=$?
  if [[ "$expected" == 0 && $status -eq 0 ]] || [[ "$expected" == nonzero && $status -ne 0 ]]; then
    passed=$((passed + 1))
  else
    echo "FAIL: $description (종료 코드 $status)" >&2
    failed=$((failed + 1))
  fi
}

make_tree() { # make_tree <루트>
  mkdir -p "$1"/{App,Features,Services,Domain,Persistence,Platform}
  printf '{ "sourceLanguage" : "ko", "strings" : {}, "version" : "1.0" }\n' >"$1/Localizable.xcstrings"
}

# check-structure.sh
valid="$workdir/valid"
make_tree "$valid"
printf 'import Foundation\n\nstruct Snapshot {}\n' >"$valid/Domain/Snapshot.swift"
expect "구조가 맞으면 통과한다" 0 "$SCRIPTS/check-structure.sh" "$valid"

missing="$workdir/missing"
make_tree "$missing"
rmdir "$missing/Persistence"
expect "폴더 하나가 없으면 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$missing"

index=0
for statement in 'import SwiftUI' '@preconcurrency import SwiftData' 'import struct AppKit.NSRect' '  import OSLog'; do
  index=$((index + 1))
  bad="$workdir/bad-$index"
  make_tree "$bad"
  printf 'import Foundation\n%s\n' "$statement" >"$bad/Domain/Rule.swift"
  expect "Domain의 '$statement' 는 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$bad"
done

nested="$workdir/nested"
make_tree "$nested"
mkdir -p "$nested/Domain/Tree"
printf 'import SwiftUI\n' >"$nested/Domain/Tree/Rule.swift"
expect "Domain 하위 폴더의 금지 import도 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$nested"

outside="$workdir/outside"
make_tree "$outside"
printf 'import SwiftUI\n' >"$outside/Features/View.swift"
expect "Domain 밖의 SwiftUI import는 허용한다" 0 "$SCRIPTS/check-structure.sh" "$outside"

nocatalog="$workdir/nocatalog"
make_tree "$nocatalog"
rm "$nocatalog/Localizable.xcstrings"
expect "String Catalog가 없으면 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$nocatalog"

english="$workdir/english"
make_tree "$english"
printf '{ "sourceLanguage" : "en", "strings" : {}, "version" : "1.0" }\n' >"$english/Localizable.xcstrings"
expect "String Catalog 원본 언어가 ko가 아니면 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$english"

broken="$workdir/broken"
make_tree "$broken"
printf '{ "sourceLanguage" : ' >"$broken/Localizable.xcstrings"
expect "String Catalog가 손상되면 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$broken"

# W04-swiftdata-confined: SwiftData는 Persistence·App 폴더에서만 import한다.
for folder in Domain Services Features Platform; do
  leaked="$workdir/swiftdata-$folder"
  make_tree "$leaked"
  printf 'import Foundation\nimport SwiftData\n' >"$leaked/$folder/Store.swift"
  expect "$folder 의 SwiftData import는 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$leaked"
done

attributed="$workdir/swiftdata-attributed"
make_tree "$attributed"
printf '@preconcurrency import SwiftData\n' >"$attributed/Services/Store.swift"
expect "속성이 붙은 SwiftData import도 실패한다" nonzero "$SCRIPTS/check-structure.sh" "$attributed"

allowed="$workdir/swiftdata-allowed"
make_tree "$allowed"
printf 'import SwiftData\n' >"$allowed/Persistence/Schema.swift"
printf 'import SwiftData\n' >"$allowed/App/App.swift"
expect "Persistence·App의 SwiftData import는 허용한다" 0 "$SCRIPTS/check-structure.sh" "$allowed"

# W07-terms-in-catalog: 화면 용어 검사
terms_tree() { # terms_tree <루트> <카탈로그 키 JSON> <Swift 문자열>
  make_tree "$1"
  printf '{ "sourceLanguage" : "ko", "strings" : { %s }, "version" : "1.0" }\n' "$2" >"$1/Localizable.xcstrings"
  printf 'import SwiftUI\nlet text = %s\n' "$3" >"$1/Features/View.swift"
}
required='"Board 만들기" : {}, "보관된 Board" : {}, "Bishop" : {}, "Bishop 추가" : {}, "연결 대상 변경" : {}, "Board 이름 변경" : {}, "Board 보관" : {}, "보관 해제" : {}, "Wing 추가" : {}, "웹 링크 추가" : {}, "이름 변경" : {}, "URL 변경" : {}, "Wing" : {}, "웹 링크" : {}, "위로 이동" : {}, "아래로 이동" : {}, "이동" : {}, "Bishop 제거" : {}, "Wing 제거" : {}, "웹 링크 제거" : {}, "제거" : {}, "열기" : {}, "Finder에서 보기" : {}, "다시 선택…" : {}, "상태 새로고침" : {}, "권한 필요" : {}, "대상 없음" : {}, "볼륨 연결 필요" : {}, "확인 실패" : {}, "아이콘으로 보기" : {}, "목록으로 보기" : {}, "아이콘" : {}, "기본" : {}, "문서" : {}, "데이터" : {}, "이미지" : {}, "코드" : {}, "참고" : {}, "발표" : {}, "할 일" : {}, "디자인" : {}, "Bishop · 폴더" : {}, "이력" : {}, "항목" : {}, "이력 보기" : {}, "날짜로 찾기" : {}, "현재 구성" : {}, "이 시점의 기록 없음" : {}, "이 기록을 읽을 수 없습니다" : {}, "기록을 불러오지 못했습니다" : {}, "오늘 · %@" : {}, "어제 · %@" : {}, "#%lld · %@" : {}, "#%lld에서 복원" : {}, "아이콘 변경" : {}, "과거 구성에서 만듦" : {}, "가져오기" : {}, "과거 구성 · 읽기 전용" : {}, "현재로 돌아가기" : {}, "현재 구성으로 돌아가기" : {}, "#%lld · %@ 기록" : {}, "과거 구성, 읽기 전용, #%lld, %@ 기록" : {}, "고른 항목" : {}, "당시 경로" : {}, "현재 위치" : {}, "당시와 다른 위치" : {}, "당시 URL" : {}, "구성 비교" : {}, "현재와 비교" : {}, "이 기록과 비교" : {}, "비교 닫기" : {}, "순서 변경 표시" : {}, "바뀐 항목만 보기" : {}, "변화 %lld개" : {}, "Board 이름" : {}, "같은 구성입니다" : {}, "변화 없음" : {}, "순서 변경 %lld개 숨김" : {}, "표시할 변화 없음" : {}, "변경 내용" : {}, "추가됨" : {}, "제거됨" : {}, "‘%@’에서 이동" : {}, "순서 변경" : {}, "대상 교체" : {}, "이전 구성" : {}, "이후 구성" : {}, "최상위" : {}, "%@ → %@" : {}, "이름" : {}, "위치" : {}, "대상" : {}, "URL" : {}, "확인" : {}, "항목을 고르세요" : {}, "이 구성으로…" : {}, "복원…" : {}, "이 구성으로 복원…" : {}, "#%lld 구성으로 복원" : {}, "복원" : {}, "현재와 같은 구성입니다" : {}, "구성 복원" : {}, "새 Board 만들기…" : {}, "이 구성으로 새 Board 만들기…" : {}, "#%lld 구성으로 새 Board 만들기" : {}, "%@ 사본" : {}, "체크포인트 저장…" : {}, "체크포인트 저장" : {}, "진행 메모" : {}, "다음 할 일" : {}, "체크포인트 접기" : {}, "체크포인트 펴기" : {}, "체크포인트 · #%lld · %@" : {}, "Board 내보내기…" : {}, "Board 내보내기" : {}, "위치 선택…" : {}, "내보내기" : {}, "내보냈습니다" : {}, "완료" : {}'
terms_tree "$workdir/terms-ok" "$required" '"Board 만들기"'
expect "필수 용어가 있고 금지어가 없으면 통과한다" 0 "$SCRIPTS/check-terms.sh" "$workdir/terms-ok"
terms_tree "$workdir/terms-missing" '"Board 만들기" : {}' '"Board 만들기"'
expect "필수 용어가 빠지면 실패한다" nonzero "$SCRIPTS/check-terms.sh" "$workdir/terms-missing"
index=0
for word in 'DB' 'JSON' 'bookmark' '북마크' '파일 삭제' '그룹'; do
  index=$((index + 1))
  terms_tree "$workdir/terms-catalog-$index" "$required, \"$word 오류\" : {}" '"Board 만들기"'
  expect "카탈로그의 '$word' 는 실패한다" nonzero "$SCRIPTS/check-terms.sh" "$workdir/terms-catalog-$index"
  terms_tree "$workdir/terms-source-$index" "$required" "\"$word 열기\""
  expect "화면 소스 문자열의 '$word' 는 실패한다" nonzero "$SCRIPTS/check-terms.sh" "$workdir/terms-source-$index"
done
terms_tree "$workdir/terms-identifier" "$required" '"Board 만들기"'
printf 'let bookmarkData = Data()\n' >>"$workdir/terms-identifier/Features/View.swift"
expect "문자열이 아닌 코드 식별자의 bookmark는 허용한다" 0 "$SCRIPTS/check-terms.sh" "$workdir/terms-identifier"

# check-entitlements.sh: 임시 실행 파일을 ad-hoc 서명해 entitlement 조합을 검사한다.
sign() { # sign <이름> <entitlement 키...>  → 서명된 실행 파일 경로 출력
  local name="$1"
  shift
  local binary="$workdir/$name" plist="$workdir/$name.entitlements"
  cp /usr/bin/true "$binary"
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0"><dict>'
    for key in "$@"; do echo "<key>$key</key><true/>"; done
    echo '</dict></plist>'
  } >"$plist"
  codesign --force --sign - --entitlements "$plist" "$binary" >/dev/null 2>&1
  echo "$binary"
}

base=(com.apple.security.app-sandbox com.apple.security.files.user-selected.read-write com.apple.security.files.bookmarks.app-scope)
expect "필수 entitlement만 있으면 통과한다" 0 "$SCRIPTS/check-entitlements.sh" "$(sign ok "${base[@]}")"
expect "Debug 디버거 권한은 허용한다" 0 "$SCRIPTS/check-entitlements.sh" "$(sign debug "${base[@]}" com.apple.security.get-task-allow)"
expect "read-only가 함께 있으면 실패한다" nonzero "$SCRIPTS/check-entitlements.sh" \
  "$(sign readonly "${base[@]}" com.apple.security.files.user-selected.read-only)"
expect "네트워크 권한이 있으면 실패한다" nonzero "$SCRIPTS/check-entitlements.sh" \
  "$(sign network "${base[@]}" com.apple.security.network.client)"
expect "북마크 권한이 없으면 실패한다" nonzero "$SCRIPTS/check-entitlements.sh" \
  "$(sign nobookmark com.apple.security.app-sandbox com.apple.security.files.user-selected.read-write)"
expect "sandbox가 없으면 실패한다" nonzero "$SCRIPTS/check-entitlements.sh" \
  "$(sign nosandbox com.apple.security.files.user-selected.read-write com.apple.security.files.bookmarks.app-scope)"
expect "경로가 없으면 실패한다" nonzero "$SCRIPTS/check-entitlements.sh" "$workdir/does-not-exist"

# check-warnings.sh: 컴파일러·빌드 경고는 실패, XCTest 런타임 내부 진단([Internal])은 따로 보고만 한다.
log() { # log <이름> <내용>
  printf '%s\n' "$2" >"$workdir/$1.log"
  echo "$workdir/$1.log"
}
expect "경고가 없으면 통과한다" 0 "$SCRIPTS/check-warnings.sh" "$(log clean 'Build succeeded')"
expect "컴파일러 경고가 있으면 실패한다" nonzero "$SCRIPTS/check-warnings.sh" \
  "$(log compiler '/src/App.swift:12:5: warning: variable was never used')"
expect "빌드 시스템 경고가 있으면 실패한다" nonzero "$SCRIPTS/check-warnings.sh" \
  "$(log buildsystem 'warning: The app icon set has no images')"
expect "XCTest 내부 진단만 있으면 통과한다" 0 "$SCRIPTS/check-warnings.sh" \
  "$(log internal "<unknown>:0: warning: -[FianchettoUITests.BoardBrowserUITests test_W11] : [Internal] Thread running at User-interactive quality-of-service class waiting on a lower QoS thread")"
expect "XCTest 내부 진단과 컴파일러 경고가 함께 있으면 실패한다" nonzero "$SCRIPTS/check-warnings.sh" \
  "$(log mixed "<unknown>:0: warning: -[A test] : [Internal] Thread running
/src/App.swift:3:1: warning: deprecated")"
expect "테스트 이름이 붙은 다른 런타임 경고는 실패한다" nonzero "$SCRIPTS/check-warnings.sh" \
  "$(log runtime "<unknown>:0: warning: -[FianchettoUITests.LaunchTests test_W01] : Main thread checker: UI API called on a background thread")"
expect "로그 파일이 없으면 실패한다" nonzero "$SCRIPTS/check-warnings.sh" "$workdir/no-such.log"

# measure.sh(W26): 설치된 앱과 그 저장 위치를 다루지 않고, 측정 전용 번들 식별자를 확인한 뒤에만 실행한다.
measure="$SCRIPTS/measure.sh"
expect "측정 스크립트에 설치된 앱 경로가 없다" nonzero grep -q '/Applications/Fianchetto' "$measure"
expect "측정 스크립트에 설치된 앱의 저장 위치가 없다" nonzero grep -Eq 'Containers/io\.github\.u-nae\.Fianchetto(/|"|$)' "$measure"
expect "측정 스크립트는 이름으로 프로세스를 끝내지 않는다" nonzero grep -Eq 'pkill|killall' "$measure"
expect "측정 스크립트는 번들 식별자를 확인한다" 0 grep -q 'require_perf_bundle "\$APP"' "$measure"
expect "측정용 앱도 번들 식별자를 확인한다" 0 grep -q 'require_perf_bundle "\$PERF_APP"' "$measure"
expect "측정 전용 번들 식별자는 설치된 앱의 것과 다르다" 0 grep -q '^BUNDLE_ID="io.github.u-nae.Fianchetto.perf"$' "$measure"
expect "모르는 하위 명령은 실패한다" nonzero "$measure" nothing

# 이전 실행의 결과가 새 결과와 섞이지 않는다.
expect "앱 수준 측정은 이전 결과를 먼저 지운다" 0 grep -q 'rm -f "\$OUT/app.json"' "$measure"
expect "화면 확인은 이전 결과를 먼저 지운다" 0 grep -q 'rm -f "\$OUT/screen.json" "\$OUT/screen-events.json"' "$measure"

# measure_report.py screen: 표시 지점이 모두 있으면 통과하고, 하나라도 없으면 실패한다.
events() { # events <이름> <빼는 표시 이름> [더하는 표시 JSON] [무응답 JSON]
  python3 - "$workdir/$1.json" "$2" "${3:-[]}" "${4:-[[4.1, 0.6]]}" <<'PY'
import json, sys
names = ["BoardListShown", "BoardOpenRequested", "CurrentConfigurationShown", "IconViewRequested", "IconViewShown",
         "HistoryRequested", "HistoryShown", "PastConfigurationRequested", "PastConfigurationShown",
         "ComparisonRequested", "ComparisonShown", "RestoreRequested", "CurrentConfigurationShown"]
signposts = [{"name": name, "ns": (index + 2) * 1_000_000_000} for index, name in enumerate(names) if name != sys.argv[2]]
signposts += [{"name": name, "ns": int(at * 1e9)} for name, at in json.loads(sys.argv[3])]
signposts.sort(key=lambda signpost: signpost["ns"])
hangs = [{"startNs": int(start * 1e9), "durationNs": int(length * 1e9)} for start, length in json.loads(sys.argv[4])]
json.dump({"processStartNs": 1_000_000_000, "signposts": signposts, "hangs": hangs}, open(sys.argv[1], "w"))
PY
  echo "$workdir/$1.json"
}
report="$SCRIPTS/measure_report.py"
screen() { python3 "$report" screen --events "$1" --floor-ms 250 --date 2026-12-22 --out "$2"; }
expect "조작이 모두 있으면 화면 확인이 통과한다" 0 screen "$(events complete none)" "$workdir/screen.json"
expect "조작마다 무응답 시간이 값으로 있다" 0 python3 -c "
import json
result = json.load(open('$workdir/screen.json'))
steps = result['steps']
assert result['measuredOn'] == '2026-12-22'
assert len(steps) == 8 and all(s['performed'] and s['longestUnresponsiveMs'] is not None for s in steps)
assert [('intervalMs' in s) for s in steps] == [True, True, False, False, False, True, True, True]
assert steps[2]['longestUnresponsiveMs'] == 600.0 and steps[2]['belowDetectionFloor'] is False
assert steps[0]['longestUnresponsiveMs'] == 250.0 and steps[0]['belowDetectionFloor'] is True
assert steps[1]['intervalMs'] == 1000.0
"
expect "조작 하나가 빠지면 화면 확인이 실패한다" nonzero screen "$(events partial ComparisonShown)" "$workdir/partial.json"
expect "빠진 조작은 미수행으로 남는다" 0 python3 -c "
import json
steps = json.load(open('$workdir/partial.json'))['steps']
assert [s['performed'] for s in steps] == [True, True, True, True, True, True, False, False]
"
# 같은 표시가 이어서 나오면(표시 뒤에 긴 화면 갱신이 이어진 경우) 마지막 것이 그 화면이 보인 때다.
expect "이어서 나온 표시는 마지막 것을 쓴다" 0 screen \
  "$(events burst none '[["CurrentConfigurationShown", 4.8], ["BoardListShown", 2.4]]' '[[4.1, 0.6], [2.05, 0.3]]')" "$workdir/burst.json"
expect "긴 화면 갱신은 그 화면을 여는 조작에 든다" 0 python3 -c "
import json
steps = json.load(open('$workdir/burst.json'))['steps']
assert steps[0]['intervalMs'] == 1400.0 and steps[0]['longestUnresponsiveMs'] == 300.0
assert steps[1]['intervalMs'] == 1800.0 and steps[1]['longestUnresponsiveMs'] == 600.0
assert steps[2]['belowDetectionFloor'] is True
"
# 보기 전환, 이력 열기, 복원 시트 열기의 무응답은 그 조작에 든다. 조작 사이의 무응답은 따로 남는다.
expect "요청 지점으로 구간을 나눈다" 0 screen "$(events regions none '[]' '[[5.2, 0.3], [7.2, 0.4], [13.1, 0.5], [12.4, 0.35]]')" "$workdir/regions.json"
expect "이력 열기와 복원 준비의 무응답이 제 조작에 든다" 0 python3 -c "
import json
result = json.load(open('$workdir/regions.json'))
steps = result['steps']
assert steps[2]['belowDetectionFloor'] is True
assert steps[3]['longestUnresponsiveMs'] == 300.0
assert steps[4]['longestUnresponsiveMs'] == 400.0
assert steps[7]['longestUnresponsiveMs'] == 500.0 and steps[7]['intervalMs'] == 1000.0
assert result['outsideStepsMs'] == [350.0]
"

# measure_report.py merge: 측정한 날은 세 결과 가운데 가장 늦은 날이다.
python3 - "$workdir" <<'PY'
import json, sys
root = sys.argv[1]
timing = lambda subject: {"subject": subject, "medianMs": 1.0, "maxMs": 2.0, "count": 10}
json.dump({
    "timings": {name: [timing("대상")] for name in ["revision 저장 지연", "과거 구성 표시 시간", "비교 시간"]},
    "attachmentBytes": 0, "attachmentNote": "첨부 없음", "databaseBytes": 10, "conditions": {"seed": 26},
}, open(f"{root}/m-record.json", "w"))
json.dump({
    "appBuild": {"buildConfiguration": "Release", "bundleIdentifier": "x.perf"}, "measuredOn": "2026-12-21",
    "startupMs": {"median": 1.0, "max": 2.0, "count": 5}, "idleCpuPercent": {"mean": 0.5, "count": 60}, "idleMemoryMB": 66.0,
}, open(f"{root}/m-app.json", "w"))
PY
merge() {
  python3 "$report" merge --record "$workdir/m-record.json" --app "$workdir/m-app.json" --screen "$workdir/screen.json" \
    --os 27.0.1 --model Mac1,1 --record-date "$1" --out "$workdir/m-baseline.json" --swift "$workdir/M.swift"
}
expect "결과 세 개를 합친다" 0 merge 2026-12-20
expect "측정한 날은 가장 늦은 측정일이다" 0 python3 -c "
import json
assert json.load(open('$workdir/m-baseline.json'))['measuredOn'] == '2026-12-22'
"
expect "기록이 더 늦으면 그 날이 측정한 날이다" 0 merge 2026-12-23
expect "가장 늦은 날을 쓴다" 0 python3 -c "
import json
assert json.load(open('$workdir/m-baseline.json'))['measuredOn'] == '2026-12-23'
"

echo "check-scripts-test: $passed passed, $failed failed"
((failed == 0))
