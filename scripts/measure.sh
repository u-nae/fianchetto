#!/usr/bin/env bash
# 성능 측정(W26, 0042): Release 구성 + 측정 전용 번들 식별자로만 실행한다.
#   scripts/measure.sh auto     자동 측정(테스트 target의 측정 실행기) -> build/measure/record.json
#   scripts/measure.sh app      시작 시간, 유휴 CPU, 유휴 메모리        -> build/measure/app.json
#   scripts/measure.sh screen   화면 확인(사람이 조작 여덟 개를 수행)   -> build/measure/screen.json
#   scripts/measure.sh merge    세 결과를 기준 측정 결과로 합친다       -> build/measure/baseline.json
# 설치된 앱과 그 저장 위치는 다루지 않는다. 측정용 앱은 번들 식별자가 달라 자기 저장 위치만 쓴다.
# 합격 기준이나 목표 수치는 없다. 값을 기록할 뿐이다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUNDLE_ID="io.github.u-nae.Fianchetto.perf"
DERIVED="$HOME/Library/Developer/Xcode/DerivedData/Fianchetto-measure"
# 자동 측정이 테스트를 싣는 앱.
APP="$DERIVED/Build/Products/Release/Fianchetto.app"
# 앱 수준 측정과 화면 확인에 쓰는 앱. 이름을 달리해 설치된 앱과 섞이지 않게 한다(xctrace는 이름으로 앱을 찾는다).
PERF_NAME="FianchettoPerf"
PERF_APP="$DERIVED/Build/Products/Release/$PERF_NAME.app"
PERF_BIN="$PERF_APP/Contents/MacOS/$PERF_NAME"
OUT="$ROOT/build/measure"
LOGS="$OUT/logs"
DATA="$HOME/Library/Containers/$BUNDLE_ID/Data"
SEED=26

# 서명은 ad-hoc으로 고정한다. 측정용 식별자를 개발자 계정에 등록하지 않는다.
build_args=(
  -project Fianchetto.xcodeproj -scheme Fianchetto -destination 'platform=macOS,arch=arm64'
  -derivedDataPath "$DERIVED" -configuration Release
  FIANCHETTO_BUNDLE_SUFFIX=.perf CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
)

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

# 빌드 산출물의 번들 식별자가 측정 전용 값이 아니면 아무것도 실행하지 않는다.
require_perf_bundle() { # require_perf_bundle <앱 경로>
  [[ -d "$1" ]] || fail "측정용 앱이 없다 ($1)"
  local id
  id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist")
  [[ "$id" == "$BUNDLE_ID" ]] || fail "번들 식별자가 측정 전용 값이 아니다 ($id)"
}

run_logged() { # run_logged <로그 이름> <명령...>
  local log="$LOGS/$1.log"
  shift
  if ! "$@" >"$log" 2>&1; then
    tail -n 30 "$log" >&2
    fail "$log"
  fi
}

# 자동 측정은 테스트 번들을 앱에 실어 실행한다. ad-hoc 서명에서는 hardened runtime이 다른 서명의 번들을 싣지 않으므로
# 이 실행에서만 끈다. 측정 기록의 조건에 testability와 hardened runtime 상태가 함께 남는다.
test_args=(ENABLE_TESTABILITY=YES ENABLE_HARDENED_RUNTIME=NO)

measure_auto() {
  rm -f "$OUT/record.json"
  run_logged build-for-testing xcodebuild "${build_args[@]}" "${test_args[@]}" build-for-testing
  require_perf_bundle "$APP"
  local suite="PerformanceMeasurementTests"
  TEST_RUNNER_FIANCHETTO_MEASURE=1 run_logged test-measure xcodebuild "${build_args[@]}" "${test_args[@]}" \
    test-without-building -only-testing:"FianchettoTests/$suite"
  # 꺼진 채 0개가 통과하는 것을 막는다(0031과 같은 방식).
  local passed
  passed=$(grep -Ec "^Test case '$suite/.*' passed" "$LOGS/test-measure.log" || true)
  ((passed == 1)) || fail "측정 테스트 ${passed}개 통과 (기대값 1개, 꺼진 채 건너뛰었을 수 있다)"
  local record="$DATA/tmp/fianchetto-measure/record.json"
  [[ -f "$record" ]] || fail "측정 기록이 없다 ($record)"
  cp "$record" "$OUT/record.json"
  echo "OK: 자동 측정 -> $OUT/record.json"
}

# 측정용 앱을 빌드하고, 자동 측정이 만든 검증 데이터를 측정 전용 저장 위치에 새로 넣는다.
prepare_perf_app() { # prepare_perf_app <마지막으로 연 프로젝트를 기록할지 yes|no>
  run_logged build-app xcodebuild "${build_args[@]}" PRODUCT_NAME="$PERF_NAME" build
  require_perf_bundle "$PERF_APP"
  local master="$DATA/tmp/fianchetto-sample-master-$SEED" selected="$DATA/tmp/fianchetto-measure/selected-project-id.txt"
  [[ -f "$master/Fianchetto.store" && -f "$selected" ]] || fail "검증 데이터가 없다. 먼저 scripts/measure.sh auto를 실행한다"
  stop_perf_app
  local store="$DATA/Library/Application Support/Fianchetto"
  rm -rf "$store"
  mkdir -p "$store"
  cp "$master"/Fianchetto.store* "$store/"
  # 보기 방식 같은 이전 실행의 설정을 지운다. 측정 전용 식별자의 설정만 다룬다.
  defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
  if [[ "$1" == yes ]]; then
    defaults write "$BUNDLE_ID" lastBoardID "$(cat "$selected")"
  fi
}

# 이 스크립트가 띄운 측정용 앱만 끝낸다(실행 파일 전체 경로로 찾는다).
stop_perf_app() {
  local pid
  for pid in $(pgrep -f "$PERF_BIN" || true); do
    kill "$pid" 2>/dev/null || true
  done
}

record_trace() { # record_trace <기록 파일> <제한 시간> <계측기...>
  local trace="$1" limit="$2"
  shift 2
  rm -rf "$trace"
  local instruments=()
  local name
  for name in "$@"; do instruments+=(--instrument "$name"); done
  xcrun xctrace record --template 'Time Profiler' "${instruments[@]}" --output "$trace" --time-limit "$limit" \
    --no-prompt --launch -- "$PERF_APP" >>"$LOGS/xctrace.log" 2>&1 || true
  [[ -d "$trace" ]] || fail "기록 파일이 없다 ($trace, $LOGS/xctrace.log)"
}

measure_app() {
  # 중간에 실패해도 이전 실행의 결과가 남아 새 결과와 합쳐지지 않게 먼저 지운다.
  rm -f "$OUT/app.json"
  prepare_perf_app yes
  : >"$LOGS/xctrace.log"
  local events=() run
  for run in 1 2 3 4 5; do
    record_trace "$OUT/startup-$run.trace" 10s os_signpost
    stop_perf_app
    python3 "$ROOT/scripts/measure_trace.py" "$OUT/startup-$run.trace" >"$OUT/startup-$run.json"
    events+=("$OUT/startup-$run.json")
    echo "시작 시간 $run/5 기록"
  done

  # 유휴: 계측 없이 실행해 현재 구성이 보인 뒤 60초를 본다. 그동안 측정용 앱을 조작하지 않는다.
  echo "유휴 측정: 측정용 앱($PERF_NAME)을 띄우고 약 75초 동안 그대로 둔다. 그동안 그 창을 조작하지 않는다."
  open -n "$PERF_APP"
  sleep 12
  local pid
  pid=$(pgrep -f "$PERF_BIN" | head -n 1)
  [[ -n "$pid" ]] || fail "측정용 앱이 실행 중이 아니다"
  top -l 61 -s 1 -pid "$pid" -stats cpu >"$OUT/idle-cpu.txt"
  footprint "$pid" >"$OUT/idle-footprint.txt"
  stop_perf_app

  python3 "$ROOT/scripts/measure_report.py" app --events "${events[@]}" --cpu "$OUT/idle-cpu.txt" \
    --footprint "$OUT/idle-footprint.txt" --bundle-id "$BUNDLE_ID" --date "$(date +%Y-%m-%d)" --out "$OUT/app.json"
  echo "OK: 앱 수준 측정 -> $OUT/app.json"
}

FLOOR_MS=250

measure_screen() {
  rm -f "$OUT/screen.json" "$OUT/screen-events.json"
  prepare_perf_app no
  : >"$LOGS/xctrace.log"
  cat <<'GUIDE'
화면 확인: 측정용 앱(FianchettoPerf)이 뜨면 아래 순서대로 조작한다. 설치된 Fianchetto가 아니다.
각 단계는 화면이 다 보인 뒤에 다음으로 넘어간다. 순서를 바꾸지 않는다.
  1. 앱이 떠서 사이드바에 Board 목록이 보일 때까지 기다린다.
  2. 사이드바에서 '검증 프로젝트 1'을 고른다. 구성이 보일 때까지 기다린다.
  3. 목록의 Wing을 모두 펼치고(⌥를 누른 채 펼침 삼각형을 누르면 하위까지 펼쳐진다) 끝까지 스크롤한다.
  4. 보기 메뉴 '아이콘으로 보기'로 바꾸고 끝까지 스크롤한다.
  5. 보기 메뉴 '이력 보기'(⌘Y)로 이력을 열고 목록을 끝까지 스크롤한다.
  6. 이력에서 오래된 기록 하나를 고른다. 과거 구성이 보일 때까지 기다린다.
  7. '현재와 비교'를 누른다. 비교가 보일 때까지 기다린다.
  8. '비교 닫기'로 비교를 닫고 '이 구성으로 복원…'을 눌러 '복원'으로 확정한다. 현재 구성이 보일 때까지 기다린다.
  9. ⌘Q로 앱을 끝낸다. 끝내면 기록을 정리한다(1~2분).
GUIDE
  record_trace "$OUT/screen.trace" 20m os_signpost Hangs
  stop_perf_app
  python3 "$ROOT/scripts/measure_trace.py" "$OUT/screen.trace" >"$OUT/screen-events.json"
  python3 "$ROOT/scripts/measure_report.py" screen --events "$OUT/screen-events.json" --floor-ms "$FLOOR_MS" --date "$(date +%Y-%m-%d)" --out "$OUT/screen.json" \
    || fail "화면 확인에 빠진 조작이 있다 ($OUT/screen.json). 다시 실행한다"
  echo "OK: 화면 확인 -> $OUT/screen.json"
}

measure_merge() {
  local file
  for file in record app screen; do
    [[ -f "$OUT/$file.json" ]] || fail "$OUT/$file.json이 없다"
  done
  python3 "$ROOT/scripts/measure_report.py" merge --record "$OUT/record.json" --app "$OUT/app.json" --screen "$OUT/screen.json" \
    --os "$(sw_vers -productVersion)" --model "$(sysctl -n hw.model)" --record-date "$(date -r "$OUT/record.json" +%Y-%m-%d)" \
    --out "$OUT/baseline.json" --swift "$ROOT/FianchettoTests/Performance/BaselineMeasurement.swift"
  echo "OK: 기준 측정 결과 -> $OUT/baseline.json, FianchettoTests/Performance/BaselineMeasurement.swift"
}

mkdir -p "$LOGS"
case "${1:-}" in
  auto) measure_auto ;;
  app) measure_app ;;
  screen) measure_screen ;;
  merge) measure_merge ;;
  *) fail "usage: scripts/measure.sh auto|app|screen|merge" ;;
esac
