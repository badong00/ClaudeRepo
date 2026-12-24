"""Godot 스크립트를 화면 없이 실행한다. 스크립트 오류가 나면 바로 멈춘다.

Godot은 `-s`로 연 스크립트에 오류가 있어도 스스로 끝나지 않으므로, 출력을 보다가 직접 끝낸다.
사용: python3 tools/gd.py tests/test_core.gd [인자...]      (오래 걸리는 시험은 GD_LIMIT=100 처럼 초를 늘린다)
"""
import os, subprocess, sys, threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "godot")


def run(script: str, *args: str, limit: float = 50) -> tuple[int, str]:
    """(종료 코드, 출력). 스크립트 오류는 1, 시간 초과는 124."""
    p = subprocess.Popen([GODOT, "--headless", "--path", str(ROOT), "-s", script, "--", *map(str, args)],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8")
    late = threading.Event()
    timer = threading.Timer(limit, lambda: (late.set(), p.kill()))
    timer.start()
    lines, bad = [], 0
    for line in p.stdout:
        lines.append(line)
        if "SCRIPT ERROR" in line:
            bad += 1
            # 원인 줄까지 읽을 시간을 조금 주고 끝낸다
            threading.Timer(0.5, p.kill).start()
    p.wait()
    timer.cancel()
    return (124 if late.is_set() else 1 if bad else p.returncode), "".join(lines)


if __name__ == "__main__":
    code, out = run(*sys.argv[1:], limit=float(os.environ.get("GD_LIMIT", 50)))
    print(out, end="")
    sys.exit(code)
