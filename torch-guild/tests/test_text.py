"""화면에 나오는 글자가 모두 글꼴에 있는지 본다. (fonttools, brotli 필요)"""
import re, sys
from pathlib import Path
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
have = set(TTFont(ROOT / "assets/fonts/hahmlet-body.woff2").getBestCmap()) & set(TTFont(ROOT / "assets/fonts/hahmlet-title.woff2").getBestCmap())
bad = {}
for p in [*ROOT.glob("data/*.json"), *ROOT.glob("core/*.gd"), *ROOT.glob("view/**/*.gd")]:
    for n, line in enumerate(p.read_text("utf-8").splitlines(), 1):
        if p.suffix == ".gd":
            line = "".join(re.findall(r'"(?:[^"\\]|\\.)*"', line))
        for ch in line.replace("\\u2060", ""):
            if ord(ch) > 126 and ord(ch) not in have:
                bad.setdefault(ch, f"{p.relative_to(ROOT)}:{n}")
for ch, at in bad.items():
    print(f"  실패 글꼴에 없는 글자 {ch!r} {at}")
print("RESULT:", "FAIL" if bad else "PASS")
sys.exit(bool(bad))
