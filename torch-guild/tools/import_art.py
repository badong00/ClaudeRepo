"""8방향 도트 영웅 그림을 이 게임의 그림 형식으로 바꿔 local_art/ 에 넣는다.

사용: python3 tools/import_art.py <도트 게임 폴더>      (Pillow 필요: pip install pillow)

- 원본은 읽기만 한다. 결과는 local_art/ 에만 쓰고, 이 폴더는 .gitignore 에 있어 공개 저장소로 올라가지 않는다.
- data/art.csv 의 발 위치에 맞춰 모든 동작을 한 장으로 모은다. 왼쪽을 볼 때는 게임이 뒤집어 그린다.
- 이름(id)이 같은 영웅과 괴물(owlbear, skeleton_archer, turret)은 자동으로 이 그림을 쓴다.
"""
import csv, json, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "local_art"


def frames(folder: Path) -> list[Path]:
    return sorted((p for p in folder.glob("*.png") if p.stem.isdigit()), key=lambda p: int(p.stem)) if folder.is_dir() else []


def find(base: Path, anim: str) -> list[Path]:
    """영웅마다 폴더 모양이 조금 다르다(파이터는 fighter_fight, fighter_run 으로 나뉘어 있다)."""
    if anim == "idle":
        for p in (base / "idle_east.png", base / "idle" / "east.png", base / "idle" / "idle_east.png"):
            if p.exists():
                return [p]
        return frames(base / "idle_east")[:1]
    for r in [base] + [base.with_name(base.name + s) for s in ("_fight", "_run", "_death")]:
        tries = [r / f"{anim}_east", r / anim / "east"]
        if r.name.endswith("_" + anim):
            tries.append(r / "east")
        for d in tries:
            if got := frames(d):
                return got
    return []


def num(row: dict, key: str, default: int = 0) -> int:
    v = (row.get(key) or "").strip()
    return int(float(v)) if v else default


def convert(src: Path, row: dict) -> str:
    base = src / row["dir"].replace("res://", "").strip("/")
    pose = (num(row, "pose_foot_x"), num(row, "pose_foot_y"))
    feet = {"idle": pose, "attack": pose,
            "run": (num(row, "run_foot_x", pose[0]), num(row, "run_foot_y", pose[1])),
            "death": (num(row, "death_foot_x", pose[0]), num(row, "death_foot_y", pose[1]))}
    ims = {a: [Image.open(p).convert("RGBA") for p in find(base, a)] for a in feet}
    if not ims["idle"]:
        ims["idle"] = ims["attack"][:1]
    if not ims["idle"]:
        return "그림을 찾지 못함"
    missing = [a for a in feet if not ims[a]]
    for a in missing:
        ims[a], feet[a] = ims["idle"], feet["idle"]
    # 발을 원점으로 놓았을 때 모든 장이 들어가는 크기
    left = max(f[0] for f in feet.values())
    up = max(f[1] for f in feet.values())
    w = left + max(i.width - feet[a][0] for a in ims for i in ims[a])
    h = up + max(i.height - feet[a][1] for a in ims for i in ims[a])
    size = num(row, "portrait_size", 32)
    sheet = Image.new("RGBA", (max(w * max(len(v) for v in ims.values()), size), h * 4 + size))
    anims = {}
    fps = {"idle": 4, "run": num(row, "run_fps", 10), "attack": num(row, "attack_fps", 10), "death": 10}
    for r, a in enumerate(("idle", "run", "attack", "death")):
        for i, im in enumerate(ims[a]):
            sheet.paste(im, (i * w + left - feet[a][0], r * h + up - feet[a][1]))
        anims[a] = {"row": r, "n": len(ims[a]), "fps": fps[a]}
    pf = src / (row.get("portrait_file") or "").replace("res://", "")
    x, y = num(row, "portrait_x"), num(row, "portrait_y")
    face = Image.open(pf).convert("RGBA") if pf.is_file() else ims["idle"][0]
    sheet.paste(face.crop((x, y, x + size, y + size)), (0, h * 4))
    box = sheet.crop((0, 0, w, h)).getbbox()
    sheet.save(OUT / f"{row['id']}.png")
    (OUT / f"{row['id']}.json").write_text(json.dumps({
        "w": w, "h": h, "foot": [left, up], "portrait": [0, h * 4, size], "scale": 2,
        "head": up - box[1], "anims": anims}), "utf-8")
    return "완료" + (f" (없는 동작은 서 있는 그림으로 대신: {', '.join(missing)})" if missing else "")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = Path(sys.argv[1]).expanduser()
    table = src / "data" / "art.csv"
    if not table.exists():
        sys.exit(f"{table} 이 없습니다. 폴더가 맞는지 확인하세요.")
    ours = {p.stem for p in (ROOT / "assets" / "placeholder").glob("*.json")}
    OUT.mkdir(exist_ok=True)
    done = 0
    for row in csv.DictReader(table.open(encoding="utf-8-sig")):
        if row["id"] in ours:
            msg = convert(src, row)
            done += msg.startswith("완료")
            print(f"{row['id']}: {msg}")
    print(f"\n{done}종을 local_art/ 에 넣었습니다. 나머지는 임시 그림을 씁니다.")


if __name__ == "__main__":
    main()
