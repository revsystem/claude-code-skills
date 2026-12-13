import hashlib
import importlib.util
import subprocess
from pathlib import Path

spec = importlib.util.spec_from_file_location("hook", Path(__file__).resolve().parent.parent / "hooks" / "claude-resume-osc7577.py")
hook = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hook)

TOKEN = "dummy-token-replace-me"


def test_clear_report_matches_spec_example():
    expected_mac = hashlib.sha256(b"pid=74877:time=1795543200:clear=1:dummy-token-replace-me").hexdigest()
    assert expected_mac.startswith("c30603369f98")
    assert hook.build_report(74877, 1795543200, TOKEN) == f"\033]7577;pid=74877:time=1795543200:clear=1:mac={expected_mac}\033\\"


def test_resume_report_encodes_argv_and_cwd():
    report = hook.build_report(1, 2, TOKEN, ["claude", "--resume", "abc"], "/home/u/work")
    body = "pid=1:time=2:argv=Y2xhdWRl,LS1yZXN1bWU=,YWJj:cwd=L2hvbWUvdS93b3Jr"
    mac = hashlib.sha256(f"{body}:{TOKEN}".encode()).hexdigest()
    assert report == f"\033]7577;{body}:mac={mac}\033\\"


def test_report_for_session_start_uses_given_cwd():
    report = hook.report_for({"hook_event_name": "SessionStart", "session_id": "abc"}, 1, 2, TOKEN, "claude", "/home/u/work")
    assert report == hook.build_report(1, 2, TOKEN, ["claude", "--resume", "abc"], "/home/u/work")


def test_report_for_skips_subagents_and_unended_sessions():
    start = {"hook_event_name": "SessionStart", "session_id": "abc", "agent_id": "x"}
    assert hook.report_for(start, 1, 2, TOKEN, "claude", "/") is None
    assert hook.report_for({"hook_event_name": "SessionEnd", "reason": "other"}, 1, 2, TOKEN, "claude", "/") is None
    assert hook.report_for({"hook_event_name": "SessionEnd", "reason": "prompt_input_exit"}, 1, 2, TOKEN, "claude", "/") == hook.build_report(1, 2, TOKEN)


def test_pty_of_ignores_piped_output():
    proc = subprocess.Popen(["sleep", "5"], stdout=subprocess.PIPE)
    try:
        assert hook.pty_of(proc.pid) is None
    finally:
        proc.kill()


if __name__ == "__main__":
    import sys

    results = []
    for name, fn in [(n, f) for n, f in list(globals().items()) if n.startswith("test_") and callable(f)]:
        try:
            fn()
            print(f"  PASS: {name}")
            results.append(True)
        except Exception as e:
            print(f"  FAIL: {name}: {e!r}")
            results.append(False)
    print(f"\nResults: {results.count(True)} passed, {results.count(False)} failed")
    sys.exit(0 if all(results) else 1)
