"""변환 도구 시험: 그림 폴더를 흉내 내어 임시로 만들어 돌려 본다. 진짜 그림으로 한 시험은 아니다."""
import json, sys, tempfile
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import import_art as t

COLS = "id,dir,attack_frames,attack_fps,run_frames,run_fps,death_frames,pose_foot_x,pose_foot_y,run_foot_x,run_foot_y,death_foot_x,death_foot_y,shot,portrait_file,portrait_x,portrait_y,portrait_size,notes"


def dot(path: Path, size: int, foot: tuple, color: str) -> None:
    """발 위치에 막대 하나를 그린 그림. 합친 뒤 막대가 한곳에 모이면 정렬이 맞다."""
    path.parent.mkdir(parents=True, exist_ok=True)
    im = Image.new("RGBA", (size, size))
    im.paste(color, (foot[0] - 2, foot[1] - 20, foot[0] + 2, foot[1]))
    im.save(path)


with tempfile.TemporaryDirectory() as tmp:
    src, t.OUT = Path(tmp) / "sq", Path(tmp) / "out"
    t.OUT.mkdir()
    art = src / "art"
    dot(art / "ranger/idle_east.png", 104, (52, 78), "green")
    dot(art / "ranger/idle_south.png", 104, (52, 78), "blue")
    for i in range(9):
        dot(art / f"ranger/attack_east/{i}.png", 104, (52, 78), "green")
    for i in range(6):
        dot(art / f"ranger/run_east/{i}.png", 84, (40, 66), "green")
    for i in range(13):
        dot(art / f"ranger/death_east/{i}.png", 84, (40, 66), "green")
    dot(art / "fighter/idle/east.png", 84, (38, 64), "red")
    for i in range(9):
        dot(art / f"fighter_fight/attack_east/{i}.png", 84, (38, 64), "red")
        dot(art / f"fighter_run/east/{i}.png", 84, (40, 66), "red")
    rows = {"ranger": "ranger,res://art/ranger/,9,18,6,14,13,52,78,40,66,40,66,arrow,res://art/ranger/idle_south.png,36,58,32,",
            "fighter": "fighter,res://art/fighter/,9,12,6,12,9,38,64,40,66,40,66,,res://art/fighter/idle/south.png,20,30,32,"}
    for id_, line in rows.items():
        msg = t.convert(src, dict(zip(COLS.split(","), line.split(","))))
        info = json.loads((t.OUT / f"{id_}.json").read_text())
        im = Image.open(t.OUT / f"{id_}.png")
        for a in info["anims"].values():
            for i in range(a["n"]):
                x, y = i * info["w"], a["row"] * info["h"]
                box = im.crop((x, y, x + info["w"], y + info["h"])).getbbox()
                assert box[3] == info["foot"][1] and box[0] + 2 == info["foot"][0], (id_, a, i, box, info["foot"])
        print("  통과", id_, msg, {k: v["n"] for k, v in info["anims"].items()})
    assert json.loads((t.OUT / "ranger.json").read_text())["anims"]["death"]["n"] == 13
print("RESULT: PASS")
