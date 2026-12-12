# Oralytics Baseline / Load Test Report

- **Executed At:** 2026-12-12T06:27:28.313Z
- **Target:** `http://127.0.0.1:3399`
- **Virtual Users (Concurrent):** 100
- **Test Duration:** 60s (Actual: 60.07s)
- **Total Requests Sent:** 38394
- **Throughput (RPS):** **639.15 req/sec**
- **Network / Socket Errors:** 0

## Response Time Summary

- **Average:** 5.26 ms
- **Min (Fastest):** 0.17 ms
- **Max (Slowest):** 97.75 ms
- **Median (P50):** 3.62 ms
- **P95:** 13.48 ms
- **P99:** 31.71 ms

## HTTP Status Distribution

| HTTP Status | Count | Meaning |
| --- | ---: | --- |
| `200` | 38394 | OK |

## Per-Endpoint Performance Breakdown

| Endpoint | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | P95 (ms) | P99 (ms) | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `/live` | 5484 | 91.29 | 5.05 | 0.17 | 89.52 | 13.29 | 30.67 | 0 |
| `/api/user/profile` | 5487 | 91.34 | 5.21 | 0.29 | 89.29 | 13.36 | 32.41 | 0 |
| `/api/tracking/daily-summary` | 5487 | 91.34 | 5.24 | 0.31 | 97.75 | 13.52 | 31.91 | 0 |
| `/api/assessment/summary` | 5484 | 91.29 | 5.18 | 0.29 | 97.66 | 13.58 | 32.34 | 0 |
| `/api/recovery/smoking` | 5486 | 91.33 | 5.19 | 0.29 | 89.17 | 13.3 | 32.58 | 0 |
| `/api/reports/weekly` | 5483 | 91.28 | 5.58 | 0.52 | 90.47 | 13.84 | 31.24 | 0 |
| `/api/notifications` | 5483 | 91.28 | 5.37 | 0.39 | 97.63 | 13.52 | 31.09 | 0 |

## 5-Second Time-Series Throughput

| Window | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0s - 5s | 3142 | 628.4 | 8.75 | 0.22 | 85.97 | 0 |
| 5s - 10s | 3205 | 641 | 5.36 | 0.24 | 31.03 | 0 |
| 10s - 15s | 3208 | 641.6 | 3.97 | 0.34 | 34.7 | 0 |
| 15s - 20s | 3204 | 640.8 | 3.43 | 0.25 | 18.01 | 0 |
| 20s - 25s | 3222 | 644.4 | 3.43 | 0.34 | 11.84 | 0 |
| 25s - 30s | 3204 | 640.8 | 3.64 | 0.31 | 19.93 | 0 |
| 30s - 35s | 3211 | 642.2 | 3.63 | 0.29 | 13.18 | 0 |
| 35s - 40s | 3190 | 638 | 4.78 | 0.35 | 18.32 | 0 |
| 40s - 45s | 3212 | 642.4 | 3.82 | 0.17 | 11.93 | 0 |
| 45s - 50s | 3191 | 638.2 | 4.12 | 0.34 | 18.25 | 0 |
| 50s - 55s | 3128 | 625.6 | 9.38 | 0.2 | 45.94 | 0 |
| 55s - 60s | 3277 | 655.4 | 8.9 | 0.59 | 97.75 | 0 |
