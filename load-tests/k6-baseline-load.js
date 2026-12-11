import http from 'k6/http';
import { check, sleep } from 'k6';

/**
 * Standard k6 Baseline Load Test (100 Virtual Users x 1 Minute)
 * Usage:
 *   k6 run -e BASE_URL=https://oralytics-backend-staging.onrender.com load-tests/k6-baseline-load.js
 */
export const options = {
  vus: 100,
  duration: '60s',
  thresholds: {
    http_req_duration: ['avg<500', 'p(95)<1500'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://127.0.0.1:3000';
const AUTH_TOKEN = __ENV.AUTH_TOKEN || '';

export default function () {
  const headers = AUTH_TOKEN ? { Authorization: `Bearer ${AUTH_TOKEN}` } : {};

  const endpoints = [
    `${BASE_URL}/live`,
    `${BASE_URL}/api/health`,
    `${BASE_URL}/api/user/profile`,
    `${BASE_URL}/api/tracking/daily-summary`,
    `${BASE_URL}/api/assessment/summary`,
    `${BASE_URL}/api/recovery/smoking`,
    `${BASE_URL}/api/reports/weekly`,
    `${BASE_URL}/api/notifications`,
  ];

  const target = endpoints[(__VU + __ITER) % endpoints.length];
  const res = http.get(target, { headers });

  check(res, {
    'no 5xx unexpected crash': (r) => r.status !== 500 && r.status !== 502 && r.status !== 504,
    'fast response (<1500ms)': (r) => r.timings.duration < 1500,
  });

  sleep(0.15);
}
