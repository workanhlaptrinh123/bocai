#!/usr/bin/env python3
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time


CONTAINER = None
STATE = None
LOGIN_LOCK = None
COOLDOWN_SECONDS = 600
CONFIRM_SECONDS = 15


def classify(payload):
    channels = payload.get("channelAccounts")
    if not isinstance(channels, dict) or not isinstance(channels.get("zalouser"), list):
        return "unknown"
    accounts = [account for account in channels["zalouser"]
                if isinstance(account, dict) and account.get("accountId") == "default"]
    if len(accounts) != 1:
        return "unknown"
    account = accounts[0]
    if any(account.get(key) is not True for key in ("enabled", "configured", "linked")):
        return "not_ready"
    probe = account.get("probe")
    if not isinstance(probe, dict) or not isinstance(probe.get("ok"), bool):
        return "unknown"
    error = " ".join(str(value) for value in (account.get("lastError"), probe.get("error")) if value)
    if re.search(r"not authenticated|no saved.*session|login required|session expired|qr code|scan qr", error, re.I):
        return "not_ready"
    if not all(isinstance(account.get(key), bool) for key in ("running", "connected")):
        return "unknown"
    return "healthy" if account["running"] and account["connected"] and probe["ok"] else "unhealthy"


def probe():
    try:
        result = subprocess.run(
            ["docker", "exec", "-e", "HOME=/root", CONTAINER, "openclaw", "channels", "status", "--probe", "--json"],
            capture_output=True, text=True, timeout=50, check=False,
        )
        if result.returncode:
            return "unknown"
        payload = json.loads(result.stdout)
        return classify(payload) if isinstance(payload, dict) else "unknown"
    except (OSError, subprocess.TimeoutExpired, ValueError, TypeError):
        return "unknown"


def read_last_attempt():
    if not STATE.exists():
        return 0
    try:
        value = json.loads(STATE.read_text()).get("last_attempt")
        if isinstance(value, bool) or not isinstance(value, (int, float)) or value < 0:
            return None
        return value
    except (OSError, ValueError, TypeError):
        return None


def save_attempt(timestamp):
    STATE.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    descriptor, temporary = tempfile.mkstemp(prefix=".member-zalo-", dir=STATE.parent)
    try:
        with os.fdopen(descriptor, "w") as stream:
            json.dump({"last_attempt": timestamp}, stream)
        os.replace(temporary, STATE)
    finally:
        Path(temporary).unlink(missing_ok=True)


def main():
    global CONTAINER, STATE, LOGIN_LOCK
    parser = argparse.ArgumentParser()
    parser.add_argument("--member", required=True)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z][a-z0-9_-]{0,63}", args.member):
        parser.error("invalid member")
    CONTAINER = f"user-{args.member}"
    STATE = Path(f"/root/Automation/watchdog/shared_self_healing/state/member_{args.member}_zalo_recovery.json")
    LOGIN_LOCK = Path(f"/root/Apps/member_vps/docker-users/data/{args.member}/root/.openclaw/locks/telegram-zalo-owner-login")
    if LOGIN_LOCK.exists():
        print("zalo_recovery=skipped reason=login_in_progress")
        return 0
    initial = probe()
    print(f"zalo_probe={initial}")
    if initial == "healthy":
        return 0
    if initial != "unhealthy":
        print("zalo_recovery=skipped reason=unconfirmed_or_not_linked")
        return 1
    time.sleep(CONFIRM_SECONDS)
    confirmed = probe()
    print(f"zalo_confirmation={confirmed}")
    if confirmed == "healthy":
        return 0
    if confirmed != "unhealthy" or LOGIN_LOCK.exists():
        print("zalo_recovery=skipped reason=unconfirmed_or_login_in_progress")
        return 1
    last_attempt = read_last_attempt()
    if last_attempt is None or time.time() - last_attempt < COOLDOWN_SECONDS:
        print("zalo_recovery=skipped reason=cooldown_or_invalid_state")
        return 1
    if args.dry_run:
        print("zalo_recovery=would_restart_gateway")
        return 1
    save_attempt(time.time())
    try:
        restart = subprocess.run(["docker", "exec", CONTAINER, "supervisorctl", "restart", "openclaw-gateway"],
                                 capture_output=True, text=True, timeout=45, check=False)
    except (OSError, subprocess.TimeoutExpired):
        print("zalo_recovery=restart_failed")
        return 1
    if restart.returncode:
        print("zalo_recovery=restart_failed")
        return 1
    time.sleep(CONFIRM_SECONDS)
    result = probe()
    print(f"zalo_recovery=restart_completed post_probe={result}")
    return 0 if result == "healthy" else 1


if __name__ == "__main__":
    raise SystemExit(main())
