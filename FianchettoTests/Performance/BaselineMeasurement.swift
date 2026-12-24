// scripts/measure.sh merge가 만든 파일이다. 손으로 고치지 않는다. 다시 재려면 docs/performance-baseline.md를 본다.
enum BaselineMeasurement {
    /// 저장소에 남기는 기준 측정 결과(W26, 0042). BaselineResult로 읽는다.
    static let json = #"""
{
  "appBuild": {
    "buildConfiguration": "Release",
    "bundleIdentifier": "io.github.u-nae.Fianchetto.perf"
  },
  "conditions": {
    "buildConfiguration": "Release",
    "bundleIdentifier": "io.github.u-nae.Fianchetto.perf",
    "deviceModel": "MacBookPro18,3",
    "hardenedRuntimeEnabled": false,
    "measuredAt": "2026-12-21T16:21:15Z",
    "notBaseline": false,
    "osVersion": "27.0.1",
    "scale": {
      "groups": 50,
      "nodes": 500,
      "projects": 10,
      "revisions": 1000
    },
    "seed": 26,
    "testabilityEnabled": true
  },
  "environment": {
    "deviceModel": "MacBookPro18,3",
    "kind": "개발 기기 실기",
    "notMinimumOS": true,
    "osVersion": "27.0.1"
  },
  "measuredOn": "2026-12-24",
  "metrics": [
    {
      "name": "시작 시간",
      "values": [
        {
          "count": 5,
          "maxValue": 1567.7,
          "note": "Time Profiler로 기록하는 동안 잰 값",
          "unit": "ms",
          "value": 1138.3
        }
      ]
    },
    {
      "name": "유휴 CPU",
      "values": [
        {
          "count": 60,
          "unit": "%",
          "value": 0.02
        }
      ]
    },
    {
      "name": "유휴 메모리",
      "values": [
        {
          "unit": "MB",
          "value": 74.0
        }
      ]
    },
    {
      "name": "revision 저장 지연",
      "values": [
        {
          "count": 10,
          "maxValue": 29.46,
          "subject": "항목 이름 변경",
          "unit": "ms",
          "value": 22.84
        }
      ]
    },
    {
      "name": "과거 구성 표시 시간",
      "values": [
        {
          "count": 10,
          "maxValue": 0.6,
          "subject": "순번 1",
          "unit": "ms",
          "value": 0.36
        },
        {
          "count": 10,
          "maxValue": 2.22,
          "subject": "순번 500",
          "unit": "ms",
          "value": 1.82
        },
        {
          "count": 10,
          "maxValue": 3.16,
          "subject": "순번 999",
          "unit": "ms",
          "value": 2.94
        }
      ]
    },
    {
      "name": "비교 시간",
      "values": [
        {
          "count": 10,
          "maxValue": 216.22,
          "subject": "순번 1과 현재",
          "unit": "ms",
          "value": 178.21
        },
        {
          "count": 10,
          "maxValue": 183.0,
          "subject": "순번 999와 현재",
          "unit": "ms",
          "value": 171.08
        }
      ]
    },
    {
      "name": "DB 크기",
      "values": [
        {
          "unit": "bytes",
          "value": 61140992
        }
      ]
    },
    {
      "name": "첨부 크기",
      "values": [
        {
          "note": "첨부 없음",
          "unit": "bytes",
          "value": 0
        }
      ]
    }
  ],
  "screenCheck": [
    {
      "belowDetectionFloor": false,
      "intervalMs": 2368.2,
      "longestUnresponsiveMs": 468.8,
      "name": "앱을 실행해 Board 목록이 보일 때까지",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "intervalMs": 1163.1,
      "longestUnresponsiveMs": 472.0,
      "name": "선택 프로젝트를 열어 현재 구성이 보일 때까지",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "longestUnresponsiveMs": 297.9,
      "name": "500개 구성의 트리를 모두 펼치고 끝까지 스크롤",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "longestUnresponsiveMs": 472.6,
      "name": "아이콘 보기로 바꿔 끝까지 스크롤",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "longestUnresponsiveMs": 1200.3,
      "name": "이력 목록을 열고 끝까지 스크롤",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "intervalMs": 757.7,
      "longestUnresponsiveMs": 330.9,
      "name": "과거 구성 하나를 골라 보일 때까지",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "intervalMs": 635.4,
      "longestUnresponsiveMs": 271.8,
      "name": "과거 구성과 현재의 비교가 보일 때까지",
      "performed": true
    },
    {
      "belowDetectionFloor": false,
      "intervalMs": 2788.8,
      "longestUnresponsiveMs": 982.4,
      "name": "과거 구성으로 복원해 현재 구성이 보일 때까지",
      "performed": true
    }
  ],
  "tools": [
    "xcodebuild test (측정 실행기)",
    "xctrace (Time Profiler, os_signpost, Hangs)",
    "top",
    "footprint"
  ],
  "unresponsiveDetectionFloorMs": 250.0,
  "unresponsiveOutsideStepsMs": []
}
"""#
}
