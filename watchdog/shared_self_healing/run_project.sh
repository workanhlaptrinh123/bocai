#!/usr/bin/env bash
set -u
umask 077

center_dir="/root/Automation/watchdog/shared_self_healing"
project_name="${1:-}"
config_file="$center_dir/project_config.json"

if [ -z "$project_name" ]; then
  printf 'Usage: %s <project_name>\n' "$0" >&2
  exit 2
fi

mapfile -t project_config < <(/usr/bin/python3 - "$config_file" "$project_name" <<'PY'
import json
import sys

config_file, project_name = sys.argv[1:]
data = json.load(open(config_file, encoding="utf-8"))
if project_name not in data:
    raise SystemExit(f"unknown project: {project_name}")
for key in ("project_root", "run_command", "log_file", "lock_file"):
    print(data[project_name].get(key, ""))
PY
)

if [ "${#project_config[@]}" -ne 4 ]; then
  exit 2
fi
project_root="${project_config[0]}"
run_command="${project_config[1]}"
log_file="${project_config[2]}"
lock_file="${project_config[3]}"

mkdir -p "$(dirname "$log_file")" "$(dirname "$lock_file")"
{
  printf '[%s] start %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$project_name"
  exec 9> "$lock_file"
  if ! /usr/bin/flock -n 9; then
    printf 'maintenance_skipped reason=project_lock_busy\n'
    exit 0
  fi
  if [[ "$project_name" == member_* ]] && [[ "$project_name" != *_gateway_supervisor ]] && [[ "$project_name" != *_resource_guard ]]; then
    if ! /usr/bin/python3 - <<'PY'
from pathlib import Path
import re
import sys

memory = Path("/proc/meminfo").read_text()
available = int(re.search(r"^MemAvailable:\s+(\d+)", memory, re.M).group(1))
pressure = Path("/proc/pressure/memory")
full_pressure = 0.0
if pressure.exists():
    full_pressure = float(re.search(r"^full avg10=([\d.]+)", pressure.read_text(), re.M).group(1))
sys.exit(0 if available >= 1024 * 1024 and full_pressure < 20 else 1)
PY
    then
      printf 'maintenance_skipped reason=host_memory_pressure\n'
      exit 0
    fi
    maintenance_admitted=0
    for maintenance_slot in 0 1; do
      exec 8> "/run/lock/openclaw-member-maintenance-${maintenance_slot}.lock"
      if /usr/bin/flock -n 8; then
        maintenance_admitted=1
        break
      fi
    done
    if [ "$maintenance_admitted" -ne 1 ]; then
      printf 'maintenance_skipped reason=global_concurrency_limit\n'
      exit 0
    fi
  fi
  cd "$project_root" || exit 1
  if [[ "$project_name" == member_* ]]; then
    /usr/bin/timeout --signal=TERM --kill-after=10s 240s /bin/bash -lc "$run_command"
  else
    /bin/bash -lc "$run_command"
  fi
  status=$?
  printf '[%s] finish %s status=%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$project_name" "$status"
  exit "$status"
} >> "$log_file" 2>&1
