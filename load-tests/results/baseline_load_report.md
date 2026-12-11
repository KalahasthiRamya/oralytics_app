# Oralytics Baseline / Load Test Report

- **Executed At:** 2026-12-11T11:55:49.986Z
- **Target:** `http://127.0.0.1:3399`
- **Virtual Users (Concurrent):** 100
- **Test Duration:** 60s (Actual: 60.01s)
- **Total Requests Sent:** 38748
- **Throughput (RPS):** **645.69 req/sec**
- **Network / Socket Errors:** 0

## Response Time Summary

- **Average:** 5.12 ms
- **Min (Fastest):** 0.16 ms
- **Max (Slowest):** 55.91 ms
- **Median (P50):** 4.41 ms
- **P95:** 11 ms
- **P99:** 18.99 ms

## HTTP Status Distribution

| HTTP Status | Count | Meaning |
| --- | ---: | --- |
| `200` | 4845 | OK |
| `403` | 29058 | Forbidden / Email Guard |
| `503` | 4845 | Degraded Health (Mongo Disconnected) |

## Per-Endpoint Performance Breakdown

| Endpoint | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | P95 (ms) | P99 (ms) | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `/live` | 4845 | 80.74 | 5.1 | 0.19 | 55.23 | 10.99 | 18.81 | 0 |
| `/api/health` | 4845 | 80.74 | 5.06 | 0.16 | 55.52 | 10.97 | 18.89 | 0 |
| `/api/user/profile` | 4843 | 80.7 | 5.09 | 0.21 | 55.73 | 11.05 | 18.9 | 0 |
| `/api/tracking/daily-summary` | 4843 | 80.7 | 5.12 | 0.28 | 55.91 | 11.06 | 18.99 | 0 |
| `/api/assessment/summary` | 4842 | 80.69 | 5.13 | 0.23 | 54.32 | 10.93 | 18.87 | 0 |
| `/api/recovery/smoking` | 4842 | 80.69 | 5.14 | 0.21 | 54.53 | 10.96 | 19.14 | 0 |
| `/api/reports/weekly` | 4844 | 80.72 | 5.17 | 0.23 | 54.74 | 11 | 19.07 | 0 |
| `/api/notifications` | 4844 | 80.72 | 5.18 | 0.22 | 55.06 | 11 | 19.03 | 0 |

## 5-Second Time-Series Throughput

| Window | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0s - 5s | 3200 | 640 | 6.77 | 0.28 | 55.91 | 0 |
| 5s - 10s | 3178 | 635.6 | 5.56 | 0.23 | 20.3 | 0 |
| 10s - 15s | 3184 | 636.8 | 3.72 | 0.28 | 46.81 | 0 |
| 15s - 20s | 3186 | 637.2 | 3.11 | 0.21 | 20.29 | 0 |
| 20s - 25s | 3138 | 627.6 | 4.52 | 0.21 | 16.48 | 0 |
| 25s - 30s | 3185 | 637 | 5 | 0.16 | 14.44 | 0 |
| 30s - 35s | 3200 | 640 | 5.03 | 0.22 | 25.3 | 0 |
| 35s - 40s | 3047 | 609.4 | 6.39 | 0.23 | 14.5 | 0 |
| 40s - 45s | 3174 | 634.8 | 5.66 | 0.27 | 13.69 | 0 |
| 45s - 50s | 3120 | 624 | 5.12 | 0.2 | 21.59 | 0 |
| 50s - 55s | 3200 | 640 | 5.19 | 0.19 | 15.02 | 0 |
| 55s - 60s | 3936 | 787.2 | 5.38 | 0.17 | 21.81 | 0 |
