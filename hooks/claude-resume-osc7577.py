#!/usr/bin/env python3
"""Claude Code hook: report `claude --resume <session_id>` to the terminal with OSC 7577.

Terminals that implement the Program Resume Protocol (herdr-core, Rex) set
OSC7577_TOKEN and use the report to bring the session back after the terminal
is lost (e.g. WSL shutting down). SessionStart reports, SessionEnd clears when
the user ended the session. Without OSC7577_TOKEN this hook does nothing.
Spec: https://www.superlogical.com/rex/docs/build/program-resume
"""

import base64
import hashlib
import json
import os
import shutil
import sys
import time

CLEAR_REASONS = {"prompt_input_exit", "logout"}


def b64(text: str) -> str:
    return base64.b64encode(text.encode()).decode()


def build_report(pid: int, now: int, token: str, argv: list[str] | None = None, cwd: str | None = None) -> str:
    pairs = [f"pid={pid}", f"time={now}"]
    if argv is None:
        pairs.append("clear=1")
    else:
        pairs.append("argv=" + ",".join(map(b64, argv)))
        if cwd:
            pairs.append("cwd=" + b64(cwd))
    body = ":".join(pairs)
    mac = hashlib.sha256(f"{body}:{token}".encode()).hexdigest()
    return f"\033]7577;{body}:mac={mac}\033\\"


def find_claude_pid(pid: int) -> int | None:
    """Walk up the parent chain to the claude process (hooks run under a shell)."""
    while pid > 1:
        with open(f"/proc/{pid}/stat") as f:
            stat = f.read()
        if stat[stat.index("(") + 1 : stat.rindex(")")] == "claude":
            return pid
        pid = int(stat[stat.rindex(")") + 2 :].split()[1])
    return None


def pty_of(pid: int) -> str | None:
    """The pty the process draws on; None for `claude -p | ...` and other non-terminal output."""
    path = os.readlink(f"/proc/{pid}/fd/1")
    return path if path.startswith("/dev/pts/") else None


def report_for(hook: dict, pid: int, now: int, token: str, claude: str, cwd: str) -> str | None:
    if hook.get("agent_id"):
        return None
    match hook.get("hook_event_name"):
        case "SessionStart":
            return build_report(pid, now, token, [claude, "--resume", hook["session_id"]], cwd)
        case "SessionEnd" if hook.get("reason") in CLEAR_REASONS:
            return build_report(pid, now, token)
    return None


def main() -> None:
    token = os.environ.get("OSC7577_TOKEN")
    pid = find_claude_pid(os.getppid()) if token else None
    tty = pty_of(pid) if pid else None
    if not tty:
        return
    # The hook's cwd follows `cd` in the Bash tool; the session belongs to claude's own cwd.
    cwd = os.readlink(f"/proc/{pid}/cwd")
    report = report_for(json.load(sys.stdin), pid, int(time.time()), token, shutil.which("claude") or "claude", cwd)
    if report:
        # Hooks have no controlling terminal, so write to the pty claude itself draws on.
        with open(tty, "w") as f:
            f.write(report)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # never disturb the session
