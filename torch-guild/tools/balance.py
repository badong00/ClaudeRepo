"""자동 플레이를 여러 시드로 동시에 돌려 균형을 요약한다.

사용: python3 tools/balance.py [시드 수] [년수] [첫 시드]
"""
import json, os, sys
from concurrent.futures import ThreadPoolExecutor

from gd import run as gd


def run(seed: int, years: int) -> dict:
    code, text = gd("tests/bot.gd", seed, years)
    row = next((json.loads(l[4:]) for l in text.splitlines() if l.startswith("BOT ")), {"seed": seed, "years": [], "crash": True})
    row["script_errors"] = [" ".join(text[text.index("SCRIPT ERROR"):].split())[:300]] if "SCRIPT ERROR" in text else []
    if code == 124:
        row["script_errors"].append("시간 초과")
    return row


def main() -> None:
    seeds = int(sys.argv[1]) if len(sys.argv) > 1 else 8
    years = int(sys.argv[2]) if len(sys.argv) > 2 else 6
    first = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        rows = list(pool.map(lambda s: run(s, years), range(first, first + seeds)))
    for r in rows:
        print(f"시드 {r['seed']}:", " | ".join(r["years"]), "해산" if r.get("over") else "", "중단!" if r.get("crash") else "", *r["script_errors"])
    total = lambda k: sum(r.get(k, 0) for r in rows)
    pct = lambda a, b: f"{100 * total(a) / max(1, total(b)):.0f}%"
    print(f"\n탐험 {total('delves')}회: 성공 {pct('clear', 'delves')}, 전멸 {pct('wipe', 'delves')}")
    print(f"리그 {total('match')}경기: 승률 {pct('win', 'match')}")
    print(f"사망 {total('dead')}명, 해산 {sum(bool(r.get('over')) for r in rows)}/{len(rows)}, 하루 넘기기 거부 {total('errors')}")


if __name__ == "__main__":
    main()
