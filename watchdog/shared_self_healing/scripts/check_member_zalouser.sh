#!/usr/bin/env bash
set -u

container="${CONTAINER:?CONTAINER is required}"
member_home="${MEMBER_HOME:?MEMBER_HOME is required}"
member_label="${MEMBER_LABEL:?MEMBER_LABEL is required}"
project_key="${PROJECT_KEY:-member_${member_label}_zalouser}"
cooldown_seconds="${COOLDOWN_SECONDS:-600}"
state_dir="/root/Automation/watchdog/shared_self_healing/state"
state_file="$state_dir/${project_key}.json"
dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1
skip_not_configured="${SKIP_NOT_CONFIGURED:-0}"
mkdir -p "$state_dir"

probe_output="$(docker exec -e HOME=/root "$container" sh -lc 'timeout --signal=TERM --kill-after=5s 55s openclaw channels status --probe' 2>&1 || true)"
printf '%s\n' "$probe_output" | sed -E 's/(token|authorization|password|secret|cookie|api[_-]?key)[=:][^ ,}\"]+/\1=[REDACTED]/Ig'

if [ "$skip_not_configured" = "1" ] && {
  ! printf '%s\n' "$probe_output" | grep -Eiq '(Zalo Personal|zalouser)' ||
  printf '%s\n' "$probe_output" | grep -Eiq \
    '(not configured|configured[=: ]+(false|no)|not linked|linked[=: ]+(false|no)|pairing|qr code|scan qr|login required|account disabled)';
}; then
  printf '[watchdog] %s Zalo not_configured; no restart\n' "$member_label"
  exit 0
fi

if printf '%s\n' "$probe_output" | grep -i 'Zalo Personal' | grep -Eiq 'running.*connected|connected.*works'; then
  printf '[watchdog] %s Zalo healthy\n' "$member_label"
  exit 0
fi

now="$(date +%s)"
last_restart=0
if [ -f "$state_file" ]; then
  last_restart="$(/usr/bin/python3 - "$state_file" <<'PY'
import json, sys
try:
    print(int(json.load(open(sys.argv[1])).get("last_restart", 0)))
except Exception:
    print(0)
PY
)"
fi

if [ "$dry_run" -eq 1 ]; then
  printf '[watchdog] %s unhealthy; dry-run, no restart\n' "$member_label"
  exit 1
fi

if [ $((now - last_restart)) -lt "$cooldown_seconds" ]; then
  printf '[watchdog] %s unhealthy; cooldown active\n' "$member_label"
  exit 1
fi

printf '[watchdog] %s unhealthy; restarting Supervisor-managed Gateway\n' "$member_label"
if docker exec "$container" supervisorctl restart openclaw-gateway; then
  /usr/bin/python3 - "$state_file" "$now" <<'PY'
import json, sys
json.dump({"last_restart": int(sys.argv[2]), "reason": "zalo_probe_unhealthy"}, open(sys.argv[1], "w"), indent=2)
PY
  exit 0
fi
exit 1
