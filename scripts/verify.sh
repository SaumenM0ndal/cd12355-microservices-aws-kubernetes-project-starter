#!/usr/bin/env bash
set -euo pipefail
kubectl -n coworking rollout status deployment/coworking --timeout=120s
kubectl -n coworking exec -i deployment/coworking -- python - <<'PY'
import json
from urllib.request import urlopen

def get(path):
    with urlopen('http://127.0.0.1:5153/' + path, timeout=10) as response:
        print(response.status, path)
        return response.read()

for path in ('health_check', 'readiness_check'):
    assert get(path) == b'ok'
daily = json.loads(get('api/reports/daily_usage'))
users = json.loads(get('api/reports/user_visits'))
assert sum(daily.values()) == 1239
assert sum(u['visits'] for u in users.values()) == 2500
print('Seed checks passed: 1239 used tokens out of 2500')
PY
