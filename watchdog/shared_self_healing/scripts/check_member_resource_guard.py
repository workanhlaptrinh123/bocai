#!/usr/bin/env python3
import argparse
import json
import re
import subprocess


parser = argparse.ArgumentParser()
parser.add_argument("--container", required=True)
parser.add_argument("--member-home", required=True)
parser.add_argument("--member-label", required=True)
parser.add_argument("--account", default="")
parser.add_argument("--dry-run", action="store_true")
parser.add_argument("--no-notify", action="store_true")
args = parser.parse_args()

meminfo = open("/proc/meminfo", encoding="utf-8").read()
available = int(re.search(r"^MemAvailable:\s+(\d+)", meminfo, re.M).group(1))
swap_total = int(re.search(r"^SwapTotal:\s+(\d+)", meminfo, re.M).group(1))
swap_free = int(re.search(r"^SwapFree:\s+(\d+)", meminfo, re.M).group(1))
stats = subprocess.run(["docker", "stats", "--no-stream", "--format", "{{.Name}} {{.MemUsage}}", args.container], capture_output=True, text=True, check=False, timeout=20)
member_line = next((line for line in stats.stdout.splitlines() if line.startswith(args.container + " ")), "unavailable")
result = {"member": args.member_label, "mem_available_kb": available, "swap_total_kb": swap_total, "swap_free_kb": swap_free, "member_mem": member_line}
print(json.dumps(result, ensure_ascii=False))
if available < 512 * 1024 or (swap_total > 0 and swap_free < 128 * 1024):
    print("resource_warning=low_memory_or_swap")
else:
    print("resource_status=healthy")
