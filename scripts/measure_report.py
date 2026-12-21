#!/usr/bin/env python3
"""측정 결과를 정리한다(W26, 0042). 값을 옮기고 합칠 뿐이며 합격 기준이나 목표 수치는 두지 않는다.

  measure_report.py app    --events <e.json>... --cpu <top 출력> --footprint <footprint 출력> --bundle-id <id> --date <yyyy-MM-dd> --out <app.json>
  measure_report.py screen --events <e.json> --floor-ms <n> --date <yyyy-MM-dd> --out <screen.json>
  measure_report.py merge  --record <record.json> --app <app.json> --screen <screen.json> --os <버전> --model <기기>
                           --record-date <yyyy-MM-dd> --out <baseline.json> --swift <BaselineMeasurement.swift>
"""
import argparse
import json
import re
import statistics
import sys

STEPS = [
    ("앱을 실행해 Board 목록이 보일 때까지", True),
    ("선택 프로젝트를 열어 현재 구성이 보일 때까지", True),
    ("500개 구성의 트리를 모두 펼치고 끝까지 스크롤", False),
    ("아이콘 보기로 바꿔 끝까지 스크롤", False),
    ("이력 목록을 열고 끝까지 스크롤", False),
    ("과거 구성 하나를 골라 보일 때까지", True),
    ("과거 구성과 현재의 비교가 보일 때까지", True),
    ("과거 구성으로 복원해 현재 구성이 보일 때까지", True),
]


def load(path):
    with open(path, encoding="utf-8") as file:
        return json.load(file)


def save(path, value):
    with open(path, "w", encoding="utf-8") as file:
        json.dump(value, file, ensure_ascii=False, indent=2, sort_keys=True)
        file.write("\n")


def first(signposts, name, after):
    """after 이후(같은 때 포함) 처음 나온 그 이름의 표시 시각."""
    for signpost in signposts:
        if signpost["name"] == name and signpost["ns"] >= after:
            return signpost["ns"]
    return None


def shown(signposts, name, after):
    """after 이후 그 화면이 보인 때. 앱은 표시를 낸 뒤 긴 화면 갱신이 이어지면 같은 이름으로 다시 내므로,
    다음 조작이 시작되기 전까지 이어서 나온 것 가운데 마지막을 쓴다."""
    begin = first(signposts, name, after)
    if begin is None:
        return None
    until = min((s["ns"] for s in signposts if s["name"].endswith("Requested") and s["ns"] > begin), default=None)
    return max(s["ns"] for s in signposts if s["name"] == name and s["ns"] >= begin and (until is None or s["ns"] < until))


def report_app(args):
    startups = []
    for path in args.events:
        events = load(path)
        visible = shown(events["signposts"], "CurrentConfigurationShown", 0)
        if events["processStartNs"] is None or visible is None:
            sys.exit(f"FAIL: 시작 시간을 구할 수 없다 ({path})")
        startups.append((visible - events["processStartNs"]) / 1e6)

    # top의 첫 표본은 프로세스 시작부터의 누적이라 버린다.
    with open(args.cpu, encoding="utf-8") as file:
        samples = [float(line) for line in file.read().split("\n") if re.fullmatch(r"\s*\d+(\.\d+)?\s*", line)]
    samples = samples[1:]
    if len(samples) < 60:
        sys.exit(f"FAIL: 유휴 CPU 표본이 {len(samples)}개다 (기대값 60개)")

    with open(args.footprint, encoding="utf-8") as file:
        match = re.search(r"Footprint:\s*([\d.]+)\s*(KB|MB|GB)", file.read())
    if not match:
        sys.exit("FAIL: 메모리 사용량을 읽을 수 없다")
    megabytes = float(match.group(1)) * {"KB": 1 / 1024, "MB": 1, "GB": 1024}[match.group(2)]

    save(args.out, {
        "appBuild": {"buildConfiguration": "Release", "bundleIdentifier": args.bundle_id},
        "startupMs": {"median": statistics.median(startups), "max": max(startups), "count": len(startups)},
        "idleCpuPercent": {"mean": statistics.fmean(samples[:60]), "count": 60},
        "idleMemoryMB": round(megabytes, 1),
        "measuredOn": args.date,
    })


def report_screen(args):
    events = load(args.events)
    signposts, hangs, floor = events["signposts"], events["hangs"], float(args.floor_ms)
    start = events["processStartNs"]

    marks = {"launch": start}

    def mark(key, name, after_key, find=first):
        after = marks.get(after_key)
        marks[key] = find(signposts, name, after) if after is not None else None

    # 구간은 조작을 시작한 지점에서 자른다. 보기 전환, 이력 열기, 복원 시트 열기의 시간이 제 조작에 들게 한다.
    mark("boards", "BoardListShown", "launch", shown)
    mark("openRequested", "BoardOpenRequested", "boards")
    mark("current", "CurrentConfigurationShown", "openRequested", shown)
    mark("iconsRequested", "IconViewRequested", "current")
    mark("historyRequested", "HistoryRequested", "iconsRequested")
    mark("pastRequested", "PastConfigurationRequested", "historyRequested")
    mark("past", "PastConfigurationShown", "pastRequested", shown)
    mark("compareRequested", "ComparisonRequested", "past")
    mark("comparison", "ComparisonShown", "compareRequested", shown)
    mark("restoreRequested", "RestoreRequested", "comparison")
    mark("restored", "CurrentConfigurationShown", "restoreRequested", shown)

    regions = [
        ("launch", "boards"), ("openRequested", "current"), ("current", "iconsRequested"),
        ("iconsRequested", "historyRequested"), ("historyRequested", "pastRequested"), ("pastRequested", "past"),
        ("compareRequested", "comparison"), ("restoreRequested", "restored"),
    ]
    steps = []
    for (name, records_interval), (begin_key, end_key) in zip(STEPS, regions):
        begin, end = marks.get(begin_key), marks.get(end_key)
        if begin is None or end is None:
            steps.append({"name": name, "performed": False, "notPerformedReason": "기록에서 이 조작의 표시 지점을 찾지 못했다"})
            continue
        overlaps = [
            (min(end, hang["startNs"] + hang["durationNs"]) - max(begin, hang["startNs"])) / 1e6
            for hang in hangs
            if hang["startNs"] < end and hang["startNs"] + hang["durationNs"] > begin
        ]
        step = {"name": name, "performed": True}
        if overlaps:
            step["longestUnresponsiveMs"] = round(max(overlaps), 1)
            step["belowDetectionFloor"] = False
        else:
            # 도구가 무응답을 보고하지 않았다. 감지 기준값을 상한으로 적는다.
            step["longestUnresponsiveMs"] = floor
            step["belowDetectionFloor"] = True
        if records_interval:
            step["intervalMs"] = round((end - begin) / 1e6, 1)
        steps.append(step)
    # 어느 조작 구간에도 걸치지 않은 무응답(조작 사이의 동작)은 따로 남긴다. 숨기지 않는다.
    spans = [(marks[b], marks[e]) for b, e in regions if marks.get(b) is not None and marks.get(e) is not None]
    outside = [
        round(hang["durationNs"] / 1e6, 1) for hang in hangs
        if not any(hang["startNs"] < end and hang["startNs"] + hang["durationNs"] > begin for begin, end in spans)
    ]
    save(args.out, {"floorMs": floor, "steps": steps, "outsideStepsMs": outside, "measuredOn": args.date})
    missing = [step["name"] for step in steps if not step["performed"]]
    if missing:
        print("미수행: " + ", ".join(missing))
        sys.exit(2)


def report_merge(args):
    record, app, screen = load(args.record), load(args.app), load(args.screen)

    def timed(item):
        return [
            {"subject": t["subject"], "value": round(t["medianMs"], 2), "unit": "ms", "maxValue": round(t["maxMs"], 2), "count": t["count"]}
            for t in record["timings"][item]
        ]

    attachment = {"value": record["attachmentBytes"], "unit": "bytes"}
    if record.get("attachmentNote"):
        attachment["note"] = record["attachmentNote"]
    metrics = [
        {"name": "시작 시간", "values": [{
            "value": round(app["startupMs"]["median"], 1), "unit": "ms", "maxValue": round(app["startupMs"]["max"], 1),
            "count": app["startupMs"]["count"], "note": "Time Profiler로 기록하는 동안 잰 값",
        }]},
        {"name": "유휴 CPU", "values": [{"value": round(app["idleCpuPercent"]["mean"], 2), "unit": "%", "count": app["idleCpuPercent"]["count"]}]},
        {"name": "유휴 메모리", "values": [{"value": app["idleMemoryMB"], "unit": "MB"}]},
        {"name": "revision 저장 지연", "values": timed("revision 저장 지연")},
        {"name": "과거 구성 표시 시간", "values": timed("과거 구성 표시 시간")},
        {"name": "비교 시간", "values": timed("비교 시간")},
        {"name": "DB 크기", "values": [{"value": record["databaseBytes"], "unit": "bytes"}]},
        {"name": "첨부 크기", "values": [attachment]},
    ]
    baseline = {
        "conditions": record["conditions"],
        "appBuild": app["appBuild"],
        "environment": {
            "kind": "개발 기기 실기", "osVersion": args.os, "deviceModel": args.model,
            "notMinimumOS": not args.os.startswith("26."),
        },
        "tools": ["xcodebuild test (측정 실행기)", "xctrace (Time Profiler, os_signpost, Hangs)", "top", "footprint"],
        "unresponsiveDetectionFloorMs": screen["floorMs"],
        # 세 측정 가운데 가장 늦은 날.
        "measuredOn": max(args.record_date, app["measuredOn"], screen["measuredOn"]),
        "metrics": metrics,
        "screenCheck": screen["steps"],
        "unresponsiveOutsideStepsMs": screen.get("outsideStepsMs", []),
    }
    save(args.out, baseline)
    text = json.dumps(baseline, ensure_ascii=False, indent=2, sort_keys=True)
    if '"""' in text or "\\(" in text:
        sys.exit("FAIL: 기준 측정 결과에 Swift 문자열로 옮길 수 없는 글자가 있다")
    with open(args.swift, "w", encoding="utf-8") as file:
        file.write(
            "// scripts/measure.sh merge가 만든 파일이다. 손으로 고치지 않는다. 다시 재려면 docs/performance-baseline.md를 본다.\n"
            "enum BaselineMeasurement {\n"
            "    /// 저장소에 남기는 기준 측정 결과(W26, 0042). BaselineResult로 읽는다.\n"
            '    static let json = #"""\n' + text + '\n"""#\n'
            "}\n"
        )


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    app = commands.add_parser("app")
    app.add_argument("--events", nargs="+", required=True)
    app.add_argument("--cpu", required=True)
    app.add_argument("--footprint", required=True)
    app.add_argument("--bundle-id", required=True)
    app.add_argument("--date", required=True)
    app.add_argument("--out", required=True)
    screen = commands.add_parser("screen")
    screen.add_argument("--events", required=True)
    screen.add_argument("--floor-ms", required=True)
    screen.add_argument("--date", required=True)
    screen.add_argument("--out", required=True)
    merge = commands.add_parser("merge")
    for name in ["record", "app", "screen", "os", "model", "record-date", "out", "swift"]:
        merge.add_argument(f"--{name}", required=True)
    args = parser.parse_args()
    {"app": report_app, "screen": report_screen, "merge": report_merge}[args.command](args)


if __name__ == "__main__":
    main()
