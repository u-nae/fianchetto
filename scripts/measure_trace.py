#!/usr/bin/env python3
"""xctrace 기록(.trace)에서 화면 표시 지점과 주 스레드 무응답을 뽑는다(W26, 0042).

usage: measure_trace.py <trace>
출력(JSON): processStartNs, signposts[{name, ns}], hangs[{startNs, durationNs}]
시각은 기록 시작부터의 나노초다. 구성 내용은 읽지 않는다(표시 이름은 앱이 낸 고정 문자열이다).
"""
import json
import re
import subprocess
import sys

SUBSYSTEM_CATEGORY = "measure"


def export(trace, schema):
    xpath = f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'
    result = subprocess.run(
        ["xcrun", "xctrace", "export", "--input", trace, "--xpath", xpath],
        capture_output=True, text=True, check=True,
    )
    return re.findall(r"<row>(.*?)</row>", result.stdout, flags=re.S)


def resolver(rows, tag):
    """id로 한 번 정의되고 그 뒤에는 ref로만 나오는 값을 찾는다."""
    table = {}
    for row in rows:
        for match in re.finditer(rf'<{tag} id="(\d+)" fmt="([^"]*)"', row):
            table[match.group(1)] = match.group(2)

    def value(row):
        match = re.search(rf'<{tag} (?:id="\d+" fmt="([^"]*)"|ref="(\d+)")', row)
        if not match:
            return None
        return match.group(1) if match.group(1) is not None else table.get(match.group(2))

    return value


def main():
    trace = sys.argv[1]

    rows = export(trace, "os-signpost")
    name_of, category_of = resolver(rows, "signpost-name"), resolver(rows, "category")
    signposts = []
    for row in rows:
        if category_of(row) != SUBSYSTEM_CATEGORY:
            continue
        time = re.search(r"<event-time[^>]*>(\d+)<", row)
        name = name_of(row)
        if time and name:
            signposts.append({"name": name, "ns": int(time.group(1))})

    hangs = []
    for row in export(trace, "potential-hangs"):
        start = re.search(r"<start-time[^>]*>(\d+)<", row)
        duration = re.search(r"<duration[^>]*>(\d+)<", row)
        if start and duration:
            hangs.append({"startNs": int(start.group(1)), "durationNs": int(duration.group(1))})

    # 프로세스가 시작한 때: 앱 수명 주기 표의 첫 구간.
    starts = []
    for row in export(trace, "life-cycle-period"):
        start = re.search(r"<start-time[^>]*>(\d+)<", row)
        if start:
            starts.append(int(start.group(1)))
    json.dump(
        {
            "processStartNs": min(starts) if starts else None,
            "signposts": sorted(signposts, key=lambda s: s["ns"]),
            "hangs": sorted(hangs, key=lambda h: h["startNs"]),
        },
        sys.stdout,
    )


if __name__ == "__main__":
    main()
