#!/usr/bin/env python3
import argparse
import json
import subprocess
import sys


def run(command):
    return subprocess.run(command, capture_output=True, text=True, check=False)


parser = argparse.ArgumentParser()
parser.add_argument("--container", required=True)
parser.add_argument("--member-home", required=True)
parser.add_argument("--member-label", required=True)
parser.add_argument("--gateway-user", default="root")
parser.add_argument("--dry-run", action="store_true")
args = parser.parse_args()

result = run(["docker", "exec", args.container, "supervisorctl", "status", "openclaw-gateway"])
output = (result.stdout + result.stderr).strip()
print(output)
if "RUNNING" in output:
    print(json.dumps({"member": args.member_label, "gateway": "running"}))
    raise SystemExit(0)

if args.dry_run:
    print(json.dumps({"member": args.member_label, "gateway": "not_running", "action": "would_start"}))
    raise SystemExit(1)

restart = run(["docker", "exec", args.container, "supervisorctl", "start", "openclaw-gateway"])
print((restart.stdout + restart.stderr).strip())
raise SystemExit(restart.returncode)
