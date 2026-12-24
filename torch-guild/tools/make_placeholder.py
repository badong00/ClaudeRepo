"""임시 도트 그림과 효과음을 만든다. 전부 이 파일이 직접 그린 것이라 권리 문제가 없다.

사용: python3 tools/make_placeholder.py
결과: assets/placeholder/<id>.png + <id>.json  (한 줄에 동작 하나: idle, run, attack, death)
따로 가진 그림도 tools/import_art.py 가 같은 모양으로 바꿔 local_art/ 에 넣는다.
"""
import json, math, random, struct, wave
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "placeholder"
SFX = OUT.parent / "sfx"
W, H = 76, 56
FOOT = (32, 50)
ANIMS = {"idle": (4, 4), "run": (6, 10), "attack": (6, 14), "death": (5, 8)}
INK = (28, 22, 34, 255)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def tone(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (c[3],)


def polar(x, y, deg, r):
    a = math.radians(deg)
    return x + math.cos(a) * r, y - math.sin(a) * r


class Pen:
    def __init__(self):
        self.im = Image.new("RGBA", (W, H))
        self.d = ImageDraw.Draw(self.im)

    def box(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = round(x0), round(y0), round(x1), round(y1)
        if x1 >= x0 and y1 >= y0:
            self.d.rectangle((x0, y0, x1, y1), fill=c)

    def oval(self, x0, y0, x1, y1, c):
        self.d.ellipse((round(x0), round(y0), round(x1), round(y1)), fill=c)

    def poly(self, pts, c):
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=c)

    def line(self, x0, y0, x1, y1, c, w=1):
        self.d.line((round(x0), round(y0), round(x1), round(y1)), fill=c, width=w)

    def ball(self, x0, y0, x1, y1, c):
        """위쪽 오른편에서 빛을 받는 덩어리"""
        self.oval(x0, y0, x1, y1, tone(c, 0.68))
        self.oval(x0 + 1, y0, x1, y1 - 2, c)
        w, h = x1 - x0, y1 - y0
        self.oval(x0 + w * .52, y0 + h * .14, x0 + w * .84, y0 + h * .44, tone(c, 1.22))

    def done(self):
        src = self.im
        a = src.getchannel("A").point(lambda v: 255 if v > 60 else 0)
        ring = Image.new("L", (W, H))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ring.paste(255, (dx, dy), a)
        out = Image.new("RGBA", (W, H))
        out.paste(INK, (0, 0), ring)
        out.alpha_composite(src)
        return out


def pose(anim, i, n):
    """몸의 위아래, 앞뒤, 다리, 팔 각도"""
    p = dict(bob=0, lean=0, l1=0, l2=0, arm=0, thrust=0, anim=anim, i=i)
    if anim == "idle":
        p["bob"] = [0, 0, 1, 1][i]
    elif anim == "run":
        s = math.sin(i / n * math.tau)
        p.update(bob=-abs(round(2 * math.cos(i / n * math.tau))), lean=2, l1=round(5 * s), l2=round(-5 * s), arm=round(14 * s))
    elif anim == "attack":
        p.update(arm=[35, 70, 80, -35, -50, -15][i], lean=[-1, -2, -2, 4, 4, 1][i], thrust=[-1, -3, -3, 6, 5, 1][i],
                 l1=[0, -1, -1, 5, 5, 2][i], l2=[0, -1, -2, -3, -3, -1][i])
    return p


# ---------- 사람 ----------
def weapon(p, kind, x, y, ang, c, ps):
    steel, wood = rgb("d5dce6"), rgb("8a5a35")
    tip = lambda r, da=0: polar(x, y, ang + da, r)
    if kind in ("sword", "great", "dagger", "rapier"):
        r = {"sword": 17, "great": 21, "dagger": 9, "rapier": 18}[kind]
        w = {"sword": 3, "great": 4, "dagger": 2, "rapier": 2}[kind]
        p.line(*tip(3), *tip(r), tone(steel, .75), w)
        p.line(*tip(3, -4), *tip(r), steel, max(1, w - 1))
        p.line(*polar(*tip(3), ang + 90, 3), *polar(*tip(3), ang - 90, 3), c, 2)
    elif kind in ("axe", "hammer"):
        p.line(*tip(-4), *tip(17), wood, 2)
        a, b = polar(*tip(15), ang - 90, 7), polar(*tip(15), ang + 90, 3)
        if kind == "axe":
            p.poly([tip(10), polar(*tip(9), ang - 90, 8), polar(*tip(19), ang - 90, 8), tip(17)], steel)
        else:
            p.line(*a, *b, tone(steel, .8), 7)
    elif kind in ("staff", "totem", "scythe"):
        p.line(*tip(-10), *tip(15), wood, 2)
        hx, hy = tip(17)
        if kind == "scythe":
            p.line(hx, hy, *polar(hx, hy, ang - 100, 10), steel, 3)
        else:
            p.oval(hx - 3, hy - 3, hx + 3, hy + 3, c)
            p.box(hx, hy - 2, hx + 1, hy - 1, tone(c, 1.5))
    elif kind == "bow":
        bend = [0, 3, 5, 0, 0, 0][ps["i"]] if ps["anim"] == "attack" else 0
        p.d.arc((round(x - 5), round(y - 12), round(x + 7), round(y + 12)), -80, 80, fill=wood, width=2)
        p.line(x + 2, y - 11, x - bend, y, rgb("eae3d2"))
        p.line(x + 2, y + 11, x - bend, y, rgb("eae3d2"))
        if bend:
            p.line(x - bend, y, x + 11, y, steel)
    elif kind == "gun":
        p.line(x - 5, y + 1, x + 3, y, wood, 4)
        p.line(x, y - 1, x + 18, y - 1, tone(steel, .55), 3)
        if ps["anim"] == "attack" and ps["i"] == 3:
            p.poly([(x + 19, y - 5), (x + 27, y - 1), (x + 19, y + 3)], rgb("ffd45e"))
    elif kind == "lute":
        p.line(x - 2, y + 2, x + 10, y - 8, wood, 2)
        p.ball(x - 8, y - 2, x + 2, y + 8, rgb("c98a4b"))
    elif kind == "orb":
        k = 2 if ps["anim"] == "attack" and ps["i"] >= 3 else 0
        p.ball(x - 1 - k, y - 9 - k, x + 7 + k, y - 1 + k, c)
    elif kind == "fist":
        p.box(x - 2, y - 2, x + 2, y + 2, c)
    elif kind == "wrench":
        p.line(*tip(-2), *tip(11), tone(steel, .7), 3)
        p.line(*polar(*tip(12), ang + 60, 4), *polar(*tip(12), ang - 60, 4), steel, 3)


def head(p, kind, x, y, skin, hair, c):
    if kind == "long":
        p.box(x - 8, y - 3, x - 3, y + 11, tone(hair, .8))
    p.ball(x - 7, y - 7, x + 7, y + 7, skin)
    if kind not in ("helm", "hood", "skull"):
        p.d.pieslice((round(x - 8), round(y - 8), round(x + 7), round(y + 6)), 165, 350, fill=hair)
        p.box(x - 8, y - 2, x - 5, y + 3, hair)
    if kind == "helm":
        p.ball(x - 8, y - 8, x + 7, y + 6, c)
        p.box(x, y - 1, x + 7, y + 1, INK)
        p.box(x - 3, y - 10, x + 1, y - 8, tone(c, 1.35))
    elif kind == "horn":
        p.poly([(x - 6, y - 6), (x - 11, y - 11), (x - 9, y - 3)], rgb("e9dcc0"))
        p.poly([(x + 4, y - 7), (x + 9, y - 12), (x + 7, y - 4)], rgb("e9dcc0"))
    elif kind == "hood":
        p.ball(x - 9, y - 9, x + 7, y + 7, c)
        p.oval(x - 2, y - 4, x + 7, y + 6, tone(skin, .75))
    elif kind == "hat":
        p.oval(x - 11, y - 6, x + 11, y - 1, tone(c, .8))
        p.poly([(x - 7, y - 4), (x - 8, y - 17), (x + 1, y - 12), (x + 7, y - 4)], c)
        p.box(x - 7, y - 5, x + 7, y - 4, rgb("e3b84f"))
    elif kind == "feather":
        p.oval(x - 10, y - 7, x + 10, y - 2, c)
        p.ball(x - 6, y - 11, x + 6, y - 3, c)
        p.line(x - 4, y - 8, x - 12, y - 14, rgb("f0e6d8"), 2)
    elif kind == "antler":
        for s in (-1, 1):
            p.line(x + 3 * s, y - 7, x + 7 * s, y - 14, rgb("b98d5e"), 2)
            p.line(x + 5 * s, y - 11, x + 10 * s, y - 12, rgb("b98d5e"), 1)
    elif kind == "crown":
        p.poly([(x - 7, y - 5), (x - 8, y - 12), (x - 3, y - 8), (x, y - 13), (x + 3, y - 8), (x + 7, y - 12), (x + 7, y - 5)], rgb("e8bf4c"))
    elif kind == "band":
        p.box(x - 7, y - 4, x + 7, y - 2, c)
        p.line(x - 7, y - 3, x - 12, y + 1, c, 2)
    elif kind == "goggle":
        p.box(x - 7, y - 5, x + 7, y - 3, rgb("5b4636"))
        p.oval(x, y - 7, x + 6, y - 1, rgb("8fe3ea"))
    elif kind == "gem":
        p.box(x + 1, y - 6, x + 3, y - 4, tone(c, 1.5))
    if kind == "skull":
        p.oval(x, y - 3, x + 4, y + 1, INK)
        p.box(x + 1, y - 2, x + 2, y - 1, c)
        p.box(x - 1, y + 5, x + 6, y + 5, INK)
    elif kind != "helm":
        p.box(x + 3, y, x + 4, y + 2, INK)
    if kind == "beard" or kind == "horn":
        p.poly([(x - 4, y + 3), (x + 8, y + 3), (x + 5, y + 10), (x, y + 11)], hair)


def human(s, anim, i, n):
    q = pose(anim, i, n)
    p = Pen()
    fx, fy = FOOT
    skin, hair, c, sub = (rgb(s[k]) for k in ("skin", "hair", "main", "sub"))
    broad = s.get("broad", 0)
    x, y = fx + q["lean"], fy - 9 + q["bob"]
    if s.get("cape"):
        sway = q["l1"] // 2
        p.poly([(x - 5, y - 14), (x + 2, y - 14), (x - 4 - sway, y + 6), (x - 12 - sway, y + 5)], rgb(s["cape"]))
    if s.get("robe"):
        p.poly([(x - 6, y - 3), (x + 6, y - 3), (fx + 8 + q["l1"] // 2, fy), (fx - 8 + q["l2"] // 2, fy)], tone(c, .8))
        p.poly([(x, y - 3), (x + 6, y - 3), (fx + 8 + q["l1"] // 2, fy), (fx + 1, fy)], c)
    else:
        for dx, l, k in ((-3, q["l2"], .6), (3, q["l1"], .85)):
            lift = 2 if anim == "run" and l > 2 else 0
            p.line(x + dx, y - 1, fx + dx + l, fy - 2 - lift, tone(sub, k), 5)
            p.box(fx + dx + l - 2, fy - 2 - lift, fx + dx + l + 4, fy - lift, tone(rgb("6b4a35"), k + .1))
    p.box(x - 7 - broad, y - 13, x + 6 + broad, y, tone(c, .74))
    p.box(x - 3, y - 13, x + 6 + broad, y - 1, c)
    p.box(x + 1, y - 12, x + 4, y - 9, tone(c, 1.25))
    p.box(x - 7 - broad, y - 3, x + 6 + broad, y - 1, tone(sub, .9))
    p.box(x + 2, y - 3, x + 4, y - 1, rgb("e3b84f"))
    ranged = s["weapon"] in ("bow", "gun")
    hx, hy = x + 9 + (0 if ranged else q["thrust"]), y - 7
    if s["weapon"] not in ("bow", "gun", "orb", "lute", "fist"):
        hx, hy = polar(x + 5, y - 10, q["arm"] * .8 - 25, 8 + max(0, q["thrust"]) * .6)
    if s.get("shield"):
        p.ball(x - 13, y - 13, x - 1, y + 2, rgb(s["shield"]))
        p.box(x - 8, y - 9, x - 6, y - 3, rgb("e3b84f"))
    head(p, s["head"], x + 1, y - 19, skin, hair, rgb(s.get("hat", s["main"])))
    rest = 62 if s["weapon"] in ("staff", "totem", "scythe") else 50
    weapon(p, s["weapon"], hx, hy, rest + q["arm"], rgb(s.get("glow", "e3b84f")), q)
    p.line(x + 5, y - 10, hx, hy, tone(c, .9), 4)
    p.box(hx - 1, hy - 1, hx + 2, hy + 2, skin)
    if s["weapon"] == "fist":
        p.box(x - 8 - q["thrust"] // 2, y - 8, x - 4 - q["thrust"] // 2, y - 4, skin)
    return p.done()


HERO = {
    "fighter": dict(head="helm", hat="9aa7b8", main="b5483f", sub="59606e", weapon="sword", shield="8f3b35"),
    "barbarian": dict(head="horn", hair="b8552b", main="8a5a3c", sub="5c4030", weapon="axe", broad=2),
    "monk": dict(head="band", hat="d9552f", hair="3a2a24", main="e08a35", sub="7a3f26", weapon="fist", glow="f4c07a"),
    "rogue": dict(head="hood", main="4d5a52", sub="33393a", weapon="dagger", cape="394540"),
    "shadowdancer": dict(head="long", hair="2c2540", main="5b3f86", sub="2e2742", weapon="dagger", glow="b06cf0", cape="3a2a5c"),
    "bladesinger": dict(head="long", hair="e8d9a8", main="3b8f96", sub="2d4f63", weapon="rapier", glow="7fe7f2"),
    "paladin": dict(head="helm", hat="e4d9b8", main="d8cfae", sub="8b7a4a", weapon="hammer", shield="d9b24a", cape="4a6fb0", broad=1),
    "warden": dict(head="helm", hat="6f8f5a", main="5f7f4c", sub="4a4436", weapon="sword", shield="4d6b3c", broad=1),
    "defender": dict(head="beard", hair="c4672e", main="7886a0", sub="4d5669", weapon="hammer", shield="5e6d8c", broad=2),
    "ranger": dict(head="hood", main="4f8a45", sub="6b4f35", weapon="bow", cape="3b6b36"),
    "deadeye": dict(head="feather", hat="6b4a35", hair="4a3426", main="9b6b42", sub="3f3a44", weapon="gun"),
    "wizard": dict(head="hat", hat="3f62b5", hair="d9dce6", main="4a70c8", sub="2f4684", weapon="staff", glow="8fd8ff", robe=1),
    "sorcerer": dict(head="long", hair="c23b2c", main="a83246", sub="6b2233", weapon="orb", glow="ff8a3c", robe=1),
    "warlock": dict(head="hood", main="4a2f63", sub="35224a", weapon="orb", glow="7df06a", robe=1),
    "necromancer": dict(head="hood", hat="2f3a40", main="37474d", sub="222c33", weapon="scythe", robe=1, skin="d5dcc8"),
    "artificer": dict(head="goggle", hair="a5672f", main="c08a3e", sub="5a4a3c", weapon="wrench"),
    "cleric": dict(head="long", hair="d9a94e", main="f0ead8", sub="c9a24a", weapon="staff", glow="ffe27a", robe=1),
    "shaman": dict(head="antler", hair="4a3a2e", main="3f8f7a", sub="5a4632", weapon="totem", glow="6ff0c0"),
    "bard": dict(head="feather", hat="c24a7a", hair="d98a3a", main="c9527f", sub="4a3f66", weapon="lute"),
    "druid": dict(head="antler", hair="6b8a3a", main="6f9a4a", sub="5a4632", weapon="staff", glow="b6f05a", robe=1),
    "psion": dict(head="gem", hair="9a86c8", main="8a6fd0", sub="54468a", weapon="orb", glow="f08ae0", robe=1),
    "goblin": dict(head="band", hat="8a3f35", skin="7fae4a", hair="7fae4a", main="8a6a42", sub="54432f", weapon="dagger"),
    "goblin_archer": dict(head="hood", skin="7fae4a", main="7a4a3a", sub="54432f", weapon="bow"),
    "skeleton": dict(head="skull", skin="e6e0cc", main="8d8674", sub="6d6858", weapon="sword", hat="ff5a4a"),
    "skeleton_archer": dict(head="skull", skin="e6e0cc", main="6b7a72", sub="6d6858", weapon="bow", hat="6af0c0"),
    "drowned_king": dict(head="crown", skin="6fa7a8", hair="2f5a5c", main="2f6a78", sub="24434f", weapon="great", cape="1f4a5c", broad=2),
    "archmage_shade": dict(head="hat", hat="4a2f7a", skin="b9a5e8", hair="d8ccff", main="5a3f96", sub="35245c", weapon="staff", glow="ff6af0", robe=1, cape="35245c"),
}


# ---------- 괴물 ----------
def slime(p, q, c):
    x, y = FOOT[0] + q["lean"] * 2, FOOT[1]
    sq = {"idle": q["bob"] * 2, "run": -q["bob"] * 2, "attack": [2, 5, 5, -4, -3, 0][q["i"] % 6]}.get(q["anim"], 0)
    up = -q["bob"] * 3 if q["anim"] == "run" else (4 if sq < 0 else 0)
    p.ball(x - 13 - sq / 2, y - 18 + sq - up, x + 13 + sq / 2, y - up, c)
    for dx in (2, 8):
        p.box(x + dx, y - 11 + sq - up, x + dx + 1, y - 8 + sq - up, INK)
    p.box(x + 4, y - 5 - up, x + 7, y - 5 - up, INK)


def spider(p, q, c):
    x, y = FOOT[0] + q["thrust"], FOOT[1]
    for k in range(4):
        for s in (-1, 1):
            j = q["l1"] * (1 if k % 2 else -1) * .5
            kx, ky = x + s * (8 + k * 3), y - 16 + k * 2
            p.line(x + s * 3, y - 9, kx, ky, tone(c, .6), 2)
            p.line(kx, ky, kx + s * 3 + j, y, tone(c, .6), 1)
    p.ball(x - 16, y - 20 + q["bob"], x + 1, y - 5 + q["bob"], c)
    p.ball(x - 2, y - 15 + q["bob"], x + 9, y - 5 + q["bob"], tone(c, 1.15))
    for dx, dy in ((4, -12), (7, -11), (5, -9)):
        p.box(x + dx, y + dy + q["bob"], x + dx + 1, y + dy + 1 + q["bob"], rgb("ff5a4a"))


def bat(p, q, c):
    x, y = FOOT[0] + q["thrust"], FOOT[1] - 22 + q["bob"] * 2
    f = [-8, -2, 6, 0][q["i"] % 4]
    for s in (-1, 1):
        p.poly([(x + 3 * s, y), (x + 13 * s, y + f - 5), (x + 20 * s, y + f + 4), (x + 12 * s, y + 5), (x + 4 * s, y + 6)], tone(c, .7))
    p.poly([(x - 5, y - 4), (x - 5, y - 12), (x, y - 6)], c)
    p.poly([(x + 5, y - 4), (x + 5, y - 12), (x, y - 6)], c)
    p.ball(x - 7, y - 7, x + 7, y + 7, c)
    p.box(x + 1, y - 2, x + 2, y, rgb("ffd45e"))
    p.box(x + 5, y - 2, x + 6, y, rgb("ffd45e"))
    p.box(x + 3, y + 3, x + 3, y + 5, rgb("ffffff"))


def wraith(p, q, c):
    x, y = FOOT[0] + q["thrust"], FOOT[1] - 4 + q["bob"] * 2
    w = [0, 2, 0, -2][q["i"] % 4]
    p.poly([(x - 10, y - 24), (x + 9, y - 24), (x + 12 + w, y), (x + 5, y - 5), (x + 1 + w, y + 1), (x - 4, y - 5), (x - 11 + w, y)], tone(c, .7))
    p.ball(x - 10, y - 36, x + 10, y - 16, c)
    p.oval(x - 2, y - 32, x + 9, y - 19, rgb("1a1626"))
    p.box(x + 1, y - 27, x + 2, y - 25, rgb("8ff5ff"))
    p.box(x + 6, y - 27, x + 7, y - 25, rgb("8ff5ff"))
    p.line(x + 6, y - 14, x + 15 + q["thrust"], y - 16, c, 3)


def golem(p, q, c, glow="ffc24a"):
    x, y = FOOT[0] + q["lean"], FOOT[1]
    g = rgb(glow)
    for dx, l in ((-7, q["l2"]), (5, q["l1"])):
        p.box(x + dx - 3 + l, y - 9, x + dx + 4 + l, y, tone(c, .65))
    p.ball(x - 15, y - 32 + q["bob"], x + 14, y - 6 + q["bob"], c)
    p.box(x - 5, y - 41 + q["bob"], x + 8, y - 29 + q["bob"], tone(c, 1.1))
    p.box(x + 1, y - 36 + q["bob"], x + 3, y - 34 + q["bob"], g)
    p.box(x + 6, y - 36 + q["bob"], x + 8, y - 34 + q["bob"], g)
    p.line(x - 4, y - 25, x + 2, y - 18, g, 1)
    p.line(x + 2, y - 18, x - 1, y - 12, g, 1)
    ax, ay = polar(x + 11, y - 25, q["arm"] - 55, 15)
    p.line(x + 11, y - 25, ax, ay, tone(c, .85), 7)
    p.ball(ax - 5, ay - 5, ax + 6, ay + 6, tone(c, 1.1))
    p.line(x - 14, y - 24, x - 17, y - 10, tone(c, .6), 6)


def turret(p, q, c):
    x, y = FOOT
    r = [0, 0, 0, -4, -3, -1][q["i"] % 6] if q["anim"] == "attack" else 0
    for dx in (-10, 0, 10):
        p.line(x, y - 12, x + dx, y, rgb("6b5a48"), 3)
    p.line(x + r, y - 20, x + 19 + r, y - 22, rgb("5a5f6e"), 7)
    p.ball(x - 11 + r, y - 29, x + 7 + r, y - 11, c)
    p.oval(x - 4 + r, y - 23, x + 2 + r, y - 17, rgb("8ff5ff"))
    if r == -4:
        p.poly([(x + 17, y - 27), (x + 28, y - 22), (x + 17, y - 17)], rgb("ffd45e"))


def owlbear(p, q, c):
    x, y = FOOT[0] + q["lean"], FOOT[1]
    for dx, l in ((-8, q["l2"]), (5, q["l1"])):
        p.box(x + dx - 3 + l, y - 8, x + dx + 4 + l, y, tone(c, .6))
    p.ball(x - 15, y - 31 + q["bob"], x + 12, y - 4, c)
    p.oval(x - 2, y - 23 + q["bob"], x + 11, y - 6, tone(c, 1.35))
    hy = y - 34 + q["bob"]
    p.poly([(x - 7, hy - 4), (x - 9, hy - 13), (x, hy - 7)], tone(c, .8))
    p.poly([(x + 6, hy - 6), (x + 11, hy - 13), (x + 12, hy - 3)], tone(c, .8))
    p.ball(x - 9, hy - 9, x + 13, hy + 9, tone(c, 1.1))
    for dx in (1, 8):
        p.oval(x + dx - 3, hy - 4, x + dx + 3, hy + 2, rgb("ffd45e"))
        p.box(x + dx, hy - 2, x + dx + 1, hy, INK)
    p.poly([(x + 3, hy + 2), (x + 8, hy + 2), (x + 6, hy + 8)], rgb("e0a040"))
    ax, ay = polar(x + 9, y - 23, q["arm"] - 50, 14)
    p.line(x + 9, y - 23, ax, ay, tone(c, .8), 7)
    for k in (-3, 0, 3):
        p.line(ax + k, ay, ax + k + 2, ay + 5, rgb("f4efe0"), 1)


def wyrm(p, q, c):
    x, y = FOOT[0] + q["thrust"], FOOT[1]
    pts = [(x - 20, y - 4), (x - 10, y - 8), (x + 2, y - 5), (x + 6, y - 14), (x - 2, y - 24), (x + 3, y - 35 + q["bob"])]
    for (a, b), (d, e) in zip(pts, pts[1:]):
        p.line(a, b, d, e, tone(c, .75), 10)
    for a, b in pts:
        p.ball(a - 6, b - 6, a + 6, b + 5, c)
    for a, b in pts[1:5]:
        p.poly([(a - 7, b - 3), (a - 11, b - 8), (a - 3, b - 6)], rgb("eafcff"))
    hx, hy = pts[-1]
    jaw = 4 if q["anim"] == "attack" and q["i"] in (3, 4) else 0
    p.poly([(hx - 5, hy - 6), (hx - 13, hy - 13), (hx - 2, hy - 9)], rgb("eafcff"))
    p.ball(hx - 7, hy - 8, hx + 8, hy + 6, tone(c, 1.1))
    p.poly([(hx + 4, hy - 4), (hx + 17, hy), (hx + 5, hy + 2)], tone(c, 1.15))
    p.poly([(hx + 3, hy + 3), (hx + 15, hy + 3 + jaw), (hx + 3, hy + 6 + jaw)], tone(c, .8))
    p.box(hx + 3, hy - 4, hx + 4, hy - 2, rgb("ff5a4a"))


BEAST = {"slime": (slime, "63b86a"), "spider": (spider, "6a4a66"), "bat": (bat, "7a5a8c"), "wraith": (wraith, "8a9ac0"),
         "golem": (golem, "8d8a80"), "turret": (turret, "8a96a8"), "owlbear": (owlbear, "8a6242"),
         "forge_golem": (lambda p, q, c: golem(p, q, c, "ff7a2a"), "6b4a44"), "frost_wyrm": (wyrm, "7fb8d8")}


def fall(im, i, n):
    """쓰러짐: 뒤로 눕히면서 점점 어둡게"""
    t = i / (n - 1)
    r = im.rotate(82 * t, resample=Image.NEAREST, center=(FOOT[0] - 4, FOOT[1] - 3))
    k = 1 - .35 * t
    return Image.merge("RGBA", [ch.point(lambda v: int(v * k)) for ch in r.split()[:3]] + [r.getchannel("A")])


def sheet(name, draw):
    cols = max(n for n, _ in ANIMS.values())
    im = Image.new("RGBA", (W * cols, H * len(ANIMS)))
    for row, (anim, (n, _)) in enumerate(ANIMS.items()):
        for i in range(n):
            f = fall(draw("idle", 0, 4), i, n) if anim == "death" else draw(anim, i, n)
            im.paste(f, (i * W, row * H))
    im.save(OUT / f"{name}.png")
    top = im.crop((0, 0, W, H)).getbbox()[1]
    (OUT / f"{name}.json").write_text(json.dumps({
        "w": W, "h": H, "foot": FOOT, "portrait": [FOOT[0] - 16, 10, 32], "scale": 3, "head": FOOT[1] - top,
        "anims": {a: {"row": r, "n": n, "fps": f} for r, (a, (n, f)) in enumerate(ANIMS.items())}}), "utf-8")


# ---------- 소리 ----------
def tone_wav(name, sec, fn, vol=.35):
    rate = 22050
    n = int(sec * rate)
    data = b"".join(struct.pack("<h", int(max(-1, min(1, fn(i / rate, i / n))) * vol * 32767)) for i in range(n))
    with wave.open(str(SFX / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(data)


def sounds():
    rnd = random.Random(5)
    sq = lambda f, t: 1 if (f * t) % 1 < .5 else -1
    seq = lambda notes: lambda t, u: sq(notes[min(len(notes) - 1, int(u * len(notes)))], t) * (1 - u) * .6
    tone_wav("click", .05, lambda t, u: sq(700, t) * (1 - u) * .5, .2)
    tone_wav("hit", .12, lambda t, u: (rnd.uniform(-1, 1) * .7 + sq(160 - 90 * u, t) * .4) * (1 - u) ** 2, .3)
    tone_wav("shot", .1, lambda t, u: sq(900 - 600 * u, t) * (1 - u) * .5, .18)
    tone_wav("skill", .3, lambda t, u: sq(330 + 500 * u, t) * (1 - u) * .5, .25)
    tone_wav("heal", .3, seq([523, 659, 784]), .22)
    tone_wav("die", .4, lambda t, u: sq(260 - 200 * u, t) * (1 - u) * .6, .3)
    tone_wav("coin", .22, seq([988, 1319]), .25)
    tone_wav("win", .8, seq([523, 659, 784, 1047, 1047]), .3)
    tone_wav("lose", .8, seq([392, 349, 311, 262, 262]), .3)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    SFX.mkdir(parents=True, exist_ok=True)
    for name, spec in HERO.items():
        spec = {"skin": "f0c49a", "hair": "5a3a28", **spec}
        sheet(name, lambda a, i, n, s=spec: human(s, a, i, n))
    for name, (fn, col) in BEAST.items():
        def draw(a, i, n, fn=fn, col=col):
            p = Pen()
            fn(p, {**pose(a, i, n)}, rgb(col))
            return p.done()
        sheet(name, draw)
    sounds()
    print(f"그림 {len(HERO) + len(BEAST)}종, 소리 {len(list(SFX.glob('*.wav')))}개")
