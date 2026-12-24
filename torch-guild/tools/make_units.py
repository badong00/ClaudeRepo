"""영웅과 괴물 도트를 만든다. 전부 이 파일이 그린 것이라 권리 문제가 없다.

사용: python3 tools/make_units.py [id ...]
결과: assets/units/<id>.png + <id>.json  (한 줄에 동작 하나)
따로 가진 도트 그림은 tools/import_art.py 가 같은 모양으로 바꿔 local_art/ 에 넣는다.
"""
import json, math, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image
from sprite3d import FOOT, H, W, Mat, Scene, ik, keyed

OUT = Path(__file__).resolve().parent.parent / "assets" / "units"
ANIMS = {"idle": (6, 6), "run": (8, 12), "attack": (9, 12), "skill": (9, 11), "hurt": (2, 8), "death": (9, 11)}
STEEL, IRON, GOLD, WOOD, LEATHER = "a9b0bd", "6c717d", "b8924a", "6e4a30", "5b3f2e"
_mats = {}


def M(c, metal=0., glow=False):
    k = (c, metal, glow)
    if k not in _mats:
        _mats[k] = Mat(c, metal, glow)
    return _mats[k]


def V(*a):
    return np.array(a, float)


# ---------- 자세 ----------
def base(**kw):
    p = dict(hip=(0., 0.), lean=4., yaw=38., nod=0., rh=(5., -10., 5.), lh=(8., -8., -3.), wa=62., rf=(-7., 0.), lf=(6., 0.), sway=0., glow=0.)
    p.update(kw)
    return p


STANCE = {
    "blade": base(rh=(6., -11.5, 5.), wa=24.),
    "heavy": base(rh=(4., -12., 4.), lh=(8., -9., 1.), wa=26., rf=(-8., 0.), lf=(7., 0.), lean=7.),
    "dual": base(rh=(7., -8., 5.), lh=(9., -7., -4.), wa=20., lean=14., hip=(0., -3.), rf=(-9., 0.), lf=(7., 0.)),
    "thrust": base(rh=(6., -6., 4.), lh=(-3., -6., -5.), wa=18., yaw=20., rf=(-8., 0.), lf=(7., 0.)),
    "bow": base(rh=(1., -5., 5.), lh=(14., -3., -2.), wa=0., yaw=62., lean=0.),
    "gun": base(rh=(3., -6., 5.), lh=(12., -5., -1.), wa=-8., yaw=50., lean=4.),
    "staff": base(rh=(8., -7., 5.), lh=(5., -10., -4.), wa=84., lean=2.),
    "orb": base(rh=(8., -8., 4.), lh=(9., -4., -3.), wa=60.),
    "fist": base(rh=(5., -3., 5.), lh=(10., -1., -3.), wa=0., lean=10., hip=(0., -3.), rf=(-9., 0.), lf=(7., 0.)),
    "lute": base(rh=(5., -9., 6.), lh=(11., -3., 0.), wa=32., yaw=58.),
}


def mix(p, **kw):
    q = dict(p)
    q.update(kw)
    return q


def attack(kind, f):
    s = STANCE[kind]
    if kind in ("blade", "heavy"):
        big = kind == "heavy"
        far = (-7., 9., 5.) if big else (-6., 5., 6.)
        keys = {0: s, 2: mix(s, hip=(-3., -2.), lean=-9., yaw=62., rh=far, wa=148., lh=(6., -6., -4.), lf=(5., 1.)),
                4: mix(s, hip=(-4., -2.), lean=-13., yaw=68., rh=far, wa=158., lh=(6., -5., -4.), lf=(7., 2.)),
                5: mix(s, hip=(7., -5.), lean=24., yaw=12., rh=(13., -5., 3.), wa=-8., lh=(-2., -9., -5.), rf=(-11., 0.), lf=(14., 0.)),
                6: mix(s, hip=(7., -6.), lean=28., yaw=8., rh=(9., -13., 2.), wa=-46., lh=(-3., -9., -5.), rf=(-11., 0.), lf=(14., 0.)),
                8: mix(s, hip=(2., -1.), lean=10.)}
        if big:
            for k in keys:
                keys[k] = mix(keys[k], lh=tuple(np.add(keys[k]["rh"], (1.5, 3., -3.)).tolist()))
        return keyed(keys, f)
    if kind in ("dual", "thrust", "fist"):
        reach = 17. if kind == "thrust" else 14.
        return keyed({0: s, 3: mix(s, hip=(-4., -4.), lean=-4., yaw=66., rh=(-8., -5., 6.), wa=8., rf=(-10., 0.), lf=(4., 1.)),
                      4: mix(s, hip=(-4., -4.), lean=-6., yaw=70., rh=(-9., -4., 6.), wa=6.),
                      5: mix(s, hip=(10., -6.), lean=20., yaw=-8., rh=(reach, -2., 1.), lh=(-6., -5., -5.), wa=0., rf=(-10., 0.), lf=(17., 0.)),
                      6: mix(s, hip=(10., -6.), lean=20., yaw=-8., rh=(reach - 1, -2., 1.), lh=(-6., -5., -5.), wa=0., rf=(-10., 0.), lf=(17., 0.)), 8: s}, f)
    if kind == "bow":
        return keyed({0: s, 4: mix(s, rh=(-7., -1., 4.), lh=(15., -1., -2.), lean=-3.), 5: mix(s, rh=(-9., 0., 5.), lh=(16., -1., -2.), lean=-5.), 8: s}, f)
    if kind == "gun":
        return keyed({0: s, 3: mix(s, rh=(4., -2., 5.), lh=(13., -1., -1.), wa=0.), 4: mix(s, rh=(4., -2., 5.), lh=(13., -1., -1.), wa=0.),
                      5: mix(s, hip=(-3., 0.), lean=-7., rh=(1., 0., 5.), lh=(10., 2., -1.), wa=14.), 8: s}, f)
    if kind == "lute":
        return keyed({0: s, 2: mix(s, rh=(4., -6., 6.), nod=-8.), 4: mix(s, rh=(4., -5., 6.), nod=-10., lean=-4.), 5: mix(s, rh=(6., -13., 6.), nod=8., lean=6., glow=1.), 8: s}, f)
    return keyed({0: s, 3: mix(s, hip=(-3., -1.), lean=-8., yaw=60., rh=(2., 3., 5.), lh=(6., 1., -3.), wa=100., glow=.7),
                  4: mix(s, hip=(-3., -1.), lean=-9., yaw=62., rh=(1., 4., 5.), lh=(6., 2., -3.), wa=104., glow=1.),
                  5: mix(s, hip=(5., -3.), lean=14., yaw=16., rh=(13., -1., 3.), lh=(12., -2., -3.), wa=42., glow=1., lf=(11., 0.)),
                  6: mix(s, hip=(5., -3.), lean=13., yaw=16., rh=(13., -2., 3.), lh=(12., -3., -3.), wa=46., glow=.5, lf=(11., 0.)), 8: s}, f)


def skill(kind, f):
    s = STANCE[kind]
    up = dict(blade=(5., 13., 3.), heavy=(4., 12., 2.)).get(kind, (6., 11., 4.))
    high = mix(s, hip=(0., 1.), lean=-7., yaw=46., rh=up, lh=(8., 4., -5.), wa=92., glow=1., nod=-12.)
    if kind in ("bow", "gun"):
        high = mix(s, rh=(-6., 3., 4.), lh=(12., 8., -2.), wa=34., glow=1., lean=-10.)
    low = mix(attack(kind, 5), glow=1.)
    return keyed({0: s, 2: mix(high, glow=.6), 5: high, 6: low, 8: s}, f)


def pose(kind, anim, i, n):
    s = STANCE[kind]
    if anim == "idle":
        b = math.sin(i / n * math.tau)
        return mix(s, hip=(s["hip"][0], s["hip"][1] - .5 + .5 * b), rh=tuple(np.add(s["rh"], (0, .9 * b, 0)).tolist()),
                   lh=tuple(np.add(s["lh"], (0, .7 * b, 0)).tolist()), sway=b * 1.5, nod=b * 1.5, wa=s["wa"] + b * 1.5)
    if anim == "run":
        a = i / n * math.tau
        foot = lambda q: (13. * math.cos(q), max(0., math.sin(q)) * 8)
        arm = math.cos(a)
        two = kind in ("heavy", "bow", "gun", "lute", "staff")
        rh = s["rh"] if two else (2. - 7 * arm, -9. + 1.5 * abs(arm), 5.)
        return mix(s, hip=(0., -2.5 + 2 * abs(math.sin(a))), lean=17., yaw=30 + 14 * arm, rf=foot(a), lf=foot(a + math.pi), rh=rh,
                   lh=s["lh"] if two else (3. + 7 * arm, -8. + 1.5 * abs(arm), -4.), sway=6 + 2 * math.sin(2 * a), wa=s["wa"] - (14 if two else 30))
    if anim == "attack":
        return attack(kind, i)
    if anim == "skill":
        return skill(kind, i)
    if anim == "hurt":
        return mix(s, hip=(-4. + i, -3.), lean=-17. + 6 * i, nod=-18., rh=(1., -5., 7.), lh=(3., -3., -8.), sway=-4., lf=(8., 2. - i))
    down = dict(yaw=52., wa=8., glow=0.)
    return keyed({0: mix(s, hip=(-3., -3.), lean=-16., nod=-18., rh=(0., -4., 7.), lh=(3., -3., -8.)),
                  2: mix(s, hip=(1., -13.), lean=10., nod=14., rh=(6., -13., 6.), lh=(6., -12., -4.), rf=(-10., 0.), lf=(-3., 0.), wa=20.),
                  4: mix(s, hip=(3., -18.), lean=42., nod=20., rh=(10., -12., 6.), lh=(10., -12., -4.), rf=(-15., 1.), lf=(-9., 1.), **{**down, "wa": 0.}),
                  6: mix(s, hip=(3., -23.), lean=80., nod=6., rh=(12., 3., 7.), lh=(12., -3., -5.), rf=(-23., 1.), lf=(-19., 1.), **down),
                  8: mix(s, hip=(3., -24.), lean=86., nod=0., rh=(9., 6., 8.), lh=(11., -3., -5.), rf=(-24., 1.), lf=(-20., 1.), **down)}, i)


# ---------- 사람 몸 ----------
def human(spec, anim, i, n):
    s = Scene()
    k = spec.get("size", 1.)
    kind = spec["style"]
    p = pose(kind, anim, i, n)
    bulk = spec.get("bulk", 1.)
    skin, main, sub, trim = M(spec["skin"]), M(spec["main"], spec.get("metal", 0)), M(spec["sub"]), M(spec.get("trim", GOLD), .5)
    arm_m = M(spec.get("arm", spec["main"]), spec.get("metal", 0) if "arm" not in spec else .7)
    boot = M(spec.get("boot", LEATHER), .6 if spec.get("greaves") else 0)
    yaw, lean = math.radians(p["yaw"]), math.radians(p["lean"])
    fwd, right = V(math.cos(yaw), 0, math.sin(yaw)), V(-math.sin(yaw), 0, math.cos(yaw))
    up = V(math.sin(lean), math.cos(lean), 0)
    out = V(math.cos(lean), -math.sin(lean), 0)
    leg, tor = 13.4 * k, 16.5 * k
    hip = V(p["hip"][0] * k, 26.5 * k + p["hip"][1] * k, 0)
    chest = hip + up * tor
    sw, hw = 6.6 * k * bulk, 3.4 * k * bulk
    sh = {"r": chest + right * sw - up * 1.5 * k, "l": chest - right * sw - up * 1.5 * k}
    # 다리
    for side, q in (("l", -1), ("r", 1)):
        a = hip + right * hw * q
        fx, fy = p[side + "f"]
        ankle = V(fx * k + p["hip"][0] * k * .25, 2.6 * k + fy * k, a[2] + q * .8)
        knee, ankle = ik(a, ankle, leg, leg, V(1, .1, .15 * q))
        if not spec.get("robe"):
            s.cap(a, knee, 4.1 * k * bulk, 3.2 * k, sub)
            s.cap(knee, ankle, 3.1 * k, 2.4 * k, boot)
            if spec.get("greaves"):
                s.ball(knee + V(.8, 0, 1.4), 3.0 * k, boot)
        s.cap(ankle + V(-1, -.8, 0) * k, ankle + V(4.2, -1.3, .6) * k, 2.1 * k, 1.5 * k, boot)
    # 망토
    if "cape" in spec:
        c = M(spec["cape"])
        sway = p["sway"] * k
        lo = max(3., (hip[1] - 20 * k) if anim != "death" else 1.)
        a, b = sh["r"] - out * 3, sh["l"] - out * 2
        if anim == "death" and i >= 4:
            s.plate([a + up * 2, b + up * 2, (hip[0] - 12 * k, hip[1] + 6, -6), (hip[0] - 20 * k, 1, 4), (hip[0] - 6, 1, 4)], c, (-.2, .7, .5), folds=3)
        else:
            s.plate([a + up * 3 - V(0, 0, 4), b + up * 3 - V(0, 0, 4), (hip[0] + 1 - sway, lo + 5, -7), (hip[0] - 8 * k - sway, lo, -7), (hip[0] - 15 * k - sway * 1.6, lo + 3, -7)],
                    c, (-.35, .15, .8), folds=3)
    # 몸통
    waist = hip + up * 5 * k
    s.cap(hip, waist, 5.2 * k * bulk, 4.8 * k * bulk, sub)
    s.cap(waist, chest - up * 4.5 * k, 5.0 * k * bulk, 6.6 * k * bulk, main)
    s.ball(chest - up * 5 * k + fwd * .8, (7.4 * k * bulk, 6.4 * k, 5.6 * k), main, rot=-p["lean"])
    if spec.get("plate"):
        s.ball(chest - up * 5.5 * k + fwd * 3.2, (5.6 * k * bulk, 5.4 * k, 4.4 * k), M(spec["plate"], .9), rot=-p["lean"])
        s.cap(waist + fwd * 3 - right * 3, waist + fwd * 3 + right * 3, 2.6 * k, 2.6 * k, M(spec["plate"], .9))
    s.cap(chest - up * 1.2 * k - right * sw * .7, chest - up * 1.2 * k + right * sw * .7, 3.0 * k, 3.0 * k, main)
    # 허리띠와 늘어뜨린 천
    s.cap(hip + up * 2.6 * k - right * 4.6 * k * bulk, hip + up * 2.6 * k + right * 4.6 * k * bulk, 2.7 * k, 2.7 * k, M(LEATHER))
    s.ball(hip + up * 2.6 * k + fwd * 4.9 * k * bulk + V(0, 0, 2.5), 1.6 * k, trim)
    if spec.get("robe"):
        lo = 1.5
        fx = [p["rf"][0] * k + p["hip"][0] * k * .25, p["lf"][0] * k + p["hip"][0] * k * .25]
        x0, x1 = min(fx) - 5 * k, max(fx) + 5.5 * k
        c = M(spec.get("skirt", spec["main"]))
        if anim == "death" and i >= 5:
            s.cap(hip, (hip[0] - 20 * k, 5, 0), 5.6 * k, 5.5 * k, c)
        else:
            s.plate([hip + V(-5.4 * k, 3, 3), hip + V(5.6 * k, 3, 3), (x1, lo + 1, 4), ((x0 + x1) / 2, lo - .5, 5), (x0 - p["sway"] * .5, lo + 1, 4)], c, (0, .12, .9), folds=3, bulge=.7)
            s.cap((x0, lo + 1.2, 4.6), (x1, lo + 1.2, 4.6), 1.1, 1.1, trim)
    elif spec.get("tabard"):
        c = M(spec["tabard"])
        s.plate([hip + V(-2.6 * k, 2, 6), hip + V(4.8 * k, 2, 6), hip + V(5.6 * k + p["lf"][0] * .25, -12 * k, 6), hip + V(-2.2 * k + p["rf"][0] * .25, -13 * k, 6)], c, (.1, .1, .9), folds=2)
    if spec.get("fur"):
        for t in np.linspace(-1, 1, 7):
            s.ball(chest + right * sw * 1.05 * t + up * (1.6 - abs(t)) * k, (3.2 * k, 2.6 * k, 3.2 * k), M(spec["fur"]))
    # 머리
    neck = chest + up * 1.5 * k
    nod = lean * .35 + math.radians(p["nod"])
    hup = V(math.sin(nod), math.cos(nod), 0)
    hfd = V(math.cos(nod), -math.sin(nod), .55)
    hd = neck + hup * 7.6 * k + hfd * 1.2 * k
    s.cap(chest, hd - hup * 3 * k, 2.6 * k, 2.4 * k, skin)
    head(s, spec, hd, hup, hfd, k, math.degrees(-nod))
    # 팔
    hands = {}
    for side, q in (("l", -1), ("r", 1)):
        f, u, z = p[side + "h"]
        t = sh[side] + V(math.cos(lean * .5), -math.sin(lean * .5), .35) * f * k + V(math.sin(lean * .5), math.cos(lean * .5), 0) * u * k + V(0, 0, z * .5)
        if anim == "death" and i >= 5:
            t[1] = max(2.2, min(t[1], 4))
        elbow, hand = ik(sh[side], t, 8.4 * k, 8.2 * k, V(-.5, -1, .5 * q))
        hands[side] = hand
        s.cap(sh[side], elbow, 3.2 * k * bulk, 2.6 * k, M(spec["main"]) if not spec.get("bare") else skin)
        s.cap(elbow, hand, 2.6 * k, 2.1 * k, arm_m if not spec.get("bare") else (M(LEATHER) if spec.get("bracer") else skin))
        s.ball(hand, 2.2 * k, M(spec.get("glove", spec["skin"])))
        if spec.get("pauldron"):
            z = spec["pauldron"]
            pm = M(spec.get("plate", STEEL), .9)
            s.ball(sh[side] + up * 1.4 * k + V(0, 0, 1.5 * q), (4.3 * z * k, 3.7 * z * k, 4.3 * z * k), pm, rot=-p["lean"] - 12 * q)
            s.ball(sh[side] - up * 1.0 * k + V(0, 0, 1.2 * q), (3.7 * z * k, 2.4 * z * k, 3.8 * z * k), trim)
    # 방패와 무기
    if "shield" in spec:
        shield(s, spec, hands["l"] + fwd * 1.5, k, anim == "death" and i >= 5, p)
    weapon(s, spec, p, hands, k, anim, i)
    return s.render(spec.get("rim", 1.))


def head(s, spec, c, up, fd, k, rot):
    kind, skin, hair = spec["head"], M(spec["skin"]), M(spec.get("hair", "3a2a22"))
    side = V(-fd[1], 0, 1) * .3
    face = kind not in ("great", "visor", "skull", "hood", "mask")
    R = 5.0 * k
    if kind != "skull":
        s.ball(c, (R * .94, R * 1.12, R), skin, rot)
        s.ball(c + fd * 3.0 * k - up * 2.8 * k, (2.5 * k, 2.2 * k, 2.6 * k), skin)
    if face or kind in ("hood",):
        s.ball(c + fd * 4.7 * k - up * .6 * k, 1.15 * k, skin)                       # 코
        for dz, dx in ((2.2, 0), (-1.8, 1.4)):                                       # 눈
            e = c + fd * (3.4 * k) + up * .8 * k + V(dx - .8, 0, 3.6 + dz)
            s.ball(e, (1.15, .95, .6), M("16121c"))
    if face:
        s.ball(c - fd * 1.3 * k + up * 1.6 * k, (R * 1.05, R * 1.02, R * 1.08), hair, rot, cut=(-28 - (-rot), 2.2 * k))
    if spec.get("beard"):
        s.ball(c + fd * 2.4 * k - up * 4.6 * k, (3.5 * k, spec["beard"] * k, 3.3 * k), hair, rot)
    if spec.get("long"):
        s.cap(c - fd * 3.2 * k + up * 1 * k, c - fd * 4.6 * k - up * spec["long"] * k, 3.6 * k, 2.2 * k, hair)
    m = M(spec.get("hat", STEEL), spec.get("hatmetal", .9))
    cloth = M(spec.get("hat", spec["main"]))
    trim = M(spec.get("trim", GOLD), .5)
    if kind == "great":           # 통투구
        s.cap(c - up * 3.4 * k, c + up * 2.6 * k, 5.6 * k, 5.4 * k, m)
        s.ball(c + up * 3.4 * k, (5.2 * k, 3.4 * k, 5.2 * k), m, rot)
        s.cap(c + fd * 2.2 * k + up * 1.0 * k + V(-1.5, 0, 4.2), c + fd * 5.4 * k + up * 1.0 * k + V(0, 0, 3), .75, .75, M("0c0a10"))
        s.cap(c + fd * 4.9 * k + up * 4 * k + V(0, 0, 2.6), c + fd * 4.9 * k - up * 5 * k + V(0, 0, 2.6), .7, .7, trim)
    elif kind == "visor":         # 얼굴 가리개가 뾰족한 투구
        s.ball(c + up * .8 * k, (5.6 * k, 6.2 * k, 5.6 * k), m, rot)
        s.cap(c + fd * 2.6 * k - up * 1.4 * k, c + fd * 7.0 * k - up * 2.2 * k, 4.0 * k, .9 * k, m)
        s.cap(c + fd * 3 * k + up * 1.3 * k + V(0, 0, 3.8), c + fd * 5.6 * k + up * 1.0 * k + V(0, 0, 3), .7, .7, M("0c0a10"))
        s.cap(c + up * 6 * k - fd * 2 * k, c + up * 7.4 * k - fd * 8 * k, 1.5 * k, 2.6 * k, M(spec.get("plume", "7a2f2a")))
    elif kind == "horn":
        s.ball(c + up * 1.9 * k - fd * .4 * k, (5.7 * k, 4.9 * k, 5.8 * k), m, rot, cut=(-90 + rot, 1.2 * k))
        for q in (-1, 1):
            a = c + up * 3.6 * k + V(-1.5 * q, 0, 4.6 * q)
            b = a + V(-3.4 * q - 1, 3.4, 3 * q) * k
            s.cap(a, b, 1.9 * k, 1.5 * k, M("b7a98a"))
            s.cap(b, b + V(-.4 * q + 1, 5.0, 0) * k, 1.5 * k, .4 * k, M("b7a98a"))
    elif kind in ("hood", "mask"):
        s.ball(c - fd * .9 * k + up * .9 * k, (6.3 * k, 6.7 * k, 6.4 * k), cloth, rot, cut=(rot + 6, 3.3 * k))
        s.cap(c - fd * 3.4 * k + up * 4 * k, c - fd * 7.4 * k + up * 4.6 * k, 3.6 * k, 1.0 * k, cloth)
        s.ball(c - up * 5.8 * k - fd * .5 * k, (6.4 * k, 3.3 * k, 6.2 * k), cloth)
        if kind == "mask":
            s.ball(c + fd * 2.4 * k - up * 1.4 * k, (3.4 * k, 4.4 * k, 4.0 * k), M(spec.get("face", "201a26")), rot)
            e = M(spec.get("eye", "d8d2c0"), glow=True)
            s.ball(c + fd * 4.3 * k + up * 1.0 * k + V(-1.6, 0, 6), (1.0, .8, .6), e)
            s.ball(c + fd * 5.3 * k + up * 1.0 * k + V(0, 0, 6), (.8, .8, .6), e)
    elif kind == "brim":          # 챙 넓은 모자
        s.ball(c + up * 3.6 * k, (10.5 * k, 2.3 * k, 8 * k), cloth, rot + 6)
        if spec.get("tall"):
            a, b = c + up * 4 * k, c + up * 12 * k - fd * 2.5 * k
            s.cap(a, b, 5.2 * k, 2.5 * k, cloth)
            s.cap(b, b - fd * 6 * k + up * 1.5 * k, 2.4 * k, .8 * k, cloth)
        else:
            s.ball(c + up * 5.4 * k, (5.3 * k, 4.0 * k, 5.2 * k), cloth, rot)
        s.cap(c + up * 4.6 * k - fd * 4.6 * k + V(0, 0, 3), c + up * 4.4 * k + fd * 4.6 * k + V(0, 0, 3), 1.3, 1.3, trim)
        if "feather" in spec:
            s.cap(c + up * 6 * k - fd * 3 * k + V(0, 0, 5), c + up * 9 * k - fd * 11 * k + V(0, 0, 5), 1.7, .5, M(spec["feather"]))
    elif kind == "antler":
        s.ball(c - fd * .9 * k + up * 1.6 * k, (6.0 * k, 5.6 * k, 6.1 * k), cloth, rot, cut=(rot - 8, 2.6 * k))
        for q in (-1, 1):
            a = c + up * 5.4 * k + V(-1.2 * q, 0, 3 * q)
            b = a + V(-3.2 * q - 1.5, 5.4, 2 * q) * k
            d = b + V(1.4 - q, 5.6, 0) * k
            for u, v, r in ((a, b, 1.3), (b, d, 1.0), (b, b + V(-3.6, 1.8, 0) * k, .8), ((b + d) / 2, (b + d) / 2 + V(3.4, 1.6, 0) * k, .7)):
                s.cap(u, v, r, r * .7, M("9a8466"))
    elif kind == "crown":
        s.cap(c + up * 4.2 * k - fd * 4.2 * k, c + up * 4.2 * k + fd * 4.2 * k, 2.3 * k, 2.3 * k, trim)
        for t in (-1, -.35, .35, 1):
            a = c + up * 5.4 * k + fd * 4.6 * t * k + V(0, 0, 3.4)
            s.cap(a, a + up * (4.2 - abs(t)) * k, 1.2, .4, trim)
    elif kind == "circlet":
        s.cap(c + up * 2.6 * k - fd * 4.2 * k + V(0, 0, 3), c + up * 2.4 * k + fd * 4.4 * k + V(0, 0, 3), .9, .9, trim)
        s.ball(c + up * 2.6 * k + fd * 4.4 * k + V(-.6, 0, 5.2), 1.5, M(spec.get("glow", "9a6ad0"), glow=True))
    elif kind == "band":
        s.cap(c + up * 2.4 * k - fd * 4.4 * k + V(0, 0, 2.6), c + up * 2.2 * k + fd * 4.4 * k + V(0, 0, 2.6), 1.4, 1.4, cloth)
        s.cap(c + up * 2.2 * k - fd * 4.6 * k, c - up * 2.5 * k - fd * 9.5 * k, 1.3, .7, cloth)
    elif kind == "goggle":
        s.cap(c + up * 2.6 * k - fd * 4.6 * k + V(0, 0, 2.4), c + up * 2.4 * k + fd * 4 * k + V(0, 0, 2.4), 1.3, 1.3, M(LEATHER))
        s.ball(c + up * 2.4 * k + fd * 3.6 * k + V(-1, 0, 5), (2.3, 2.1, 1.2), trim)
        s.ball(c + up * 2.4 * k + fd * 3.6 * k + V(-1, 0, 5.8), (1.5, 1.4, .9), M("6fb7c4", glow=True))
    if kind == "skull":
        b = M(spec["skin"])
        s.ball(c + up * 1.2 * k, (5.2 * k, 5.0 * k, 5 * k), b, rot)
        s.ball(c + fd * 2.4 * k - up * 3.4 * k, (3.0 * k, 2.3 * k, 3 * k), b, rot)
        for dz, dx in ((0, 0), (-1, 2.9)):
            e = c + fd * 2.4 * k + up * .8 * k + V(dx - .6, 0, 5 + dz)
            s.ball(e, (1.6, 1.7, .8), M("0c0a10"))
            s.ball(e + V(.2, -.1, 1), (.75, .75, .5), M(spec.get("eye", "d8644a"), glow=True))
        s.cap(c + fd * 2 * k - up * 3.6 * k + V(0, 0, 3.6), c + fd * 4.6 * k - up * 3.4 * k + V(0, 0, 2.6), .5, .5, M("0c0a10"))
        if "hat" in spec:
            s.ball(c + up * 2.4 * k - fd * .4 * k, (5.9 * k, 4.9 * k, 5.8 * k), m, rot, cut=(-90 + rot, .6 * k))


def shield(s, spec, c, k, flat, p):
    m, t = M(spec["shield"], .35), M(spec.get("trim", GOLD), .7)
    kind = spec.get("shape", "kite")
    if flat:
        s.ball((c[0] + 3, 3, 2), (9 * k, 2.6, 5), m)
        return
    c = c + V(1.5, 0, 0)
    if kind == "round":
        s.ball(c, (6.4 * k, 9.4 * k, 2.4), t)
        s.ball(c + V(.2, 0, .9), (5.2 * k, 8.0 * k, 2.4), m)
        s.ball(c + V(.4, 0, 2.2), 2.3 * k, t)
    else:
        h = 1.35 if kind == "tower" else 1.
        for r, z, mm in ((1., 0, t), (.80, .8, m)):
            s.plate([c + V(-5.6 * r, 8.6 * r * h, z) * k, c + V(0, 9.6 * r * h, z) * k, c + V(5.8 * r, 8.6 * r * h, z) * k, c + V(5.4 * r, -2 * r * h, z) * k,
                     c + V(.2, (-12.5 if h == 1 else -10) * r * h, z) * k, c + V(-5.2 * r, -2 * r * h, z) * k], mm, (.1, .1, .9), bulge=.8)
        s.plate([c + V(-.9, 6.6 * h, 2) * k, c + V(1, 6.6 * h, 2) * k, c + V(1, -7 * h, 2) * k, c + V(-.9, -7 * h, 2) * k], t)
        s.plate([c + V(-4, 2.6, 2) * k, c + V(4.2, 2.6, 2) * k, c + V(4.2, .8, 2) * k, c + V(-4, .8, 2) * k], t)


def weapon(s, spec, p, hands, k, anim, i):
    kind, style = spec["weapon"], spec["style"]
    steel, wood, trim = M(spec.get("blade", "b9c1cf"), 1.), M(WOOD), M(spec.get("trim", GOLD), .7)
    glow = spec.get("glow")
    a = math.radians(p["wa"])
    d, nrm = V(math.cos(a), math.sin(a), .12), V(-math.sin(a), math.cos(a), 0)
    h = hands["r"] + V(0, 0, 2.4)
    dead = anim == "death" and i >= 5
    if dead:
        h = V(h[0] + 3, 1.6, 9)
        d, nrm = V(1, .03, 0), V(0, 1, 0)
    at = lambda r, q=0.: h + d * r * k + nrm * q * k
    lit = p["glow"]
    size = spec.get("wsize", 1.)
    if kind in ("sword", "great", "rapier", "dagger"):
        L, w = dict(sword=(25, 1.9), great=(35, 2.8), rapier=(27, 1.1), dagger=(12, 1.6))[kind]
        s.blade(at(3), at(L * size), w * k * size, M(glow, glow=True) if glow and lit > .8 else steel, .84)
        s.cap(at(-4), at(3), 1.0 * k, 1.0 * k, M(LEATHER))
        s.cap(at(3, -3.4 * size), at(3, 3.4 * size), 1.1 * k, 1.1 * k, trim)
        s.ball(at(-4.6), 1.4 * k, trim)
        if style == "dual":
            hl = hands["l"] + V(0, 0, 1)
            q = V(math.cos(a + .35), math.sin(a + .35), 0)
            if not dead:
                s.blade(hl + q * 2, hl + q * L * k, w * k, steel, .8)
    elif kind in ("axe", "hammer", "mace"):
        s.cap(at(-9), at(21), 1.15 * k, 1.15 * k, wood)
        s.cap(at(-3), at(2), 1.35 * k, 1.35 * k, M(LEATHER))
        if kind == "axe":
            for q in ((-1, 1) if spec.get("double") else (-1,)):
                s.plate([at(14, q * .8), at(10.5, q * 9), at(16.5, q * 10.8), at(23, q * 8.4), at(20, q * .8)], steel, (-nrm[0] * q * .3 + .2, .35, .8), bulge=.6)
            s.cap(at(13.5), at(21), 1.7 * k, 1.7 * k, M(IRON, .8))
        elif kind == "hammer":
            s.cap(at(19, -5), at(19, 5), 3.9 * k, 3.9 * k, M(IRON, .9))
            s.cap(at(19, -5.8), at(19, -7), 3.6 * k, 2.9 * k, trim)
            s.cap(at(19, 5.8), at(19, 7), 3.6 * k, 2.9 * k, trim)
        else:
            s.ball(at(20), 3.6 * k, M(IRON, .9))
            for q in range(0, 360, 60):
                g = math.radians(q)
                s.cap(at(20), h + d * 20 * k + (d * math.cos(g) + nrm * math.sin(g)) * 5.4 * k + V(0, 0, 1), 1.2, .5, trim)
    elif kind in ("staff", "totem", "scythe", "spear"):
        s.cap(at(-20 if not dead else -12), at(21), 1.1 * k, 1.1 * k, wood)
        c = at(24)
        if kind == "scythe":
            pts = [at(20, 0), at(24, -6), at(24, -14), at(18.5, -21), at(20.6, -13), at(20.4, -6), at(17, 0)]
            s.plate(pts, steel, (.2, .5, .7))
            s.ball(at(21), 2 * k, trim)
        elif kind == "spear":
            s.blade(at(20), at(32), 2.2 * k, steel, .4)
        else:
            if glow and (lit > .3 or anim == "idle"):
                s.glow(c[0], c[1], 9 + 9 * lit, glow, 70 + int(110 * lit))
            if kind == "totem":
                s.ball(at(22), (3.4 * k, 4 * k, 3 * k), M("cbbf9f"))
                s.ball(at(22.6, 0) + V(1, 0, 3), (1.1, 1.1, .6), M(glow, glow=True))
                for q in (-1, 1):
                    s.cap(at(20, 1.5 * q), at(16, 5.5 * q), .9, .4, M("8c4a3a"))
            else:
                for q in (-1, 1):
                    s.cap(at(20), at(23.6, 4.2 * q), 1.0, .9, trim)
                    s.cap(at(23.6, 4.2 * q), at(28, 2.6 * q), .9, .4, trim)
                s.ball(c + V(0, 0, 1), (2.8 + .5 * lit) * k, M(glow, glow=True))
    elif kind == "bow":
        b = hands["l"] + V(0, 0, 1.5)
        if dead:
            b = V(h[0], 2, 9)
            s.cap(b - V(10, 0, 0), b + V(10, 0, 0), 1.1, 1.1, wood)
            return
        tilt = math.radians(p["wa"])
        ax = V(math.cos(tilt), math.sin(tilt), 0)
        ay = V(-math.sin(tilt), math.cos(tilt), 0)
        drawn = anim in ("attack", "skill") and i in (2, 3, 4, 5) and not (anim == "attack" and i == 5)
        prev = None
        for t in np.linspace(-1, 1, 9):
            q = b + ay * 17 * t * k + ax * (2.5 - 6.5 * t * t - (2 if drawn else 0) * t * t) * k
            if prev is not None:
                s.cap(prev, q, 1.5 - abs(t) * .5, 1.4 - abs(t) * .5, wood)
            prev = q
        tips = [b + ay * 17 * q * k + ax * (-4 - (2 if drawn else 0)) * k for q in (-1, 1)]
        mid = hands["r"] + V(1, 0, 2) if drawn else (tips[0] + tips[1]) / 2
        for q in tips:
            s.cap(q, mid, .5, .5, M("cfc8b6"))
        if drawn:
            s.cap(mid, mid + (b - mid) * 1.35 + V(0, 0, 1), .6, .6, M("a08a64"))
            e = mid + (b - mid) * 1.5
            s.blade(e, e + ax * 4, 1.5, M(glow, glow=True) if glow and lit else steel, .3)
        s.cap(b - ay * 2.4, b + ay * 2.4, 1.8, 1.8, M(LEATHER))
    elif kind == "gun":
        s.cap(at(-9, -2.5), at(0), 2.4 * k, 1.9 * k, wood)
        s.cap(at(0), at(12), 1.9 * k, 1.5 * k, wood)
        s.cap(at(2, 1.1), at(29, 1.1), 1.25 * k, 1.05 * k, M("5d6470", 1.))
        s.cap(at(9, 1), at(11, 1), 1.8 * k, 1.8 * k, trim)
        if anim == "attack" and i == 5:
            c = at(33, 1)
            s.glow(c[0], c[1], 17, "ffb050", 220)
            for q, r in ((0, 13), (.5, 8), (-.5, 8), (1.2, 5), (-1.2, 5)):
                s.cap(at(30, 1), at(30, 1) + V(math.cos(a + q), math.sin(a + q), 0) * r, 1.8, .3, M("ffd27a", glow=True))
    elif kind == "orb":
        if not dead:
            for hd, r in ((hands["r"], 1.), (hands["l"], .8 if lit else 0)):
                if not r:
                    continue
                c = hd + V(3.0, 3.4, 3) * k
                s.glow(c[0], c[1], (8 + 10 * lit) * r, glow, 90 + int(120 * lit))
                s.ball(c, (2.6 + 1.6 * lit) * r * k, M(glow, glow=True))
        if spec.get("book"):
            c = hands["l"] + V(1, 1, 2)
            s.plate([c + V(-5, -3, 0), c + V(4, -4.4, 0), c + V(5, 2.4, 0), c + V(-4, 4, 0)], M(spec["book"]), (0, .5, .8))
            s.plate([c + V(-4, -1.8, 1), c + V(3.4, -3, 1), c + V(4, 2, 1), c + V(-3.2, 3.2, 1)], M("cfc3a2"), (0, .6, .7))
    elif kind == "fist":
        for q in ("r", "l"):
            s.ball(hands[q] + V(.6, 0, 1), 2.8 * k, M(spec["wrap"]))
            if lit or (anim == "attack" and i == 5 and q == "r"):
                s.glow(hands[q][0] + 2, hands[q][1], 11, glow, 170)
    elif kind == "lute":
        b = hands["r"] + V(1, -1, 1)
        s.cap(b, hands["l"] + V(3, 3, 2), 1.2, 1.0, wood)
        s.ball(b + V(-2.4, -1.4, 1), (6.8 * k, 5.4 * k, 3), M("8c5a32"), 32)
        s.ball(b + V(-1.4, -.8, 3.6), (1.9, 1.7, .6), M("1a1216"))
        if lit > .4:
            s.glow(b[0], b[1], 18, glow, 130)
    elif kind == "wrench":
        s.cap(at(-3), at(14), 1.4 * k, 1.4 * k, M(IRON, .9))
        for q in (-1, 1):
            s.cap(at(14), at(17.5, 3.6 * q), 1.8 * k, 1.6 * k, M(IRON, .9))
            s.cap(at(17.5, 3.6 * q), at(21, 2.8 * q), 1.6 * k, 1.1 * k, M(IRON, .9))
        if lit:
            c = at(20)
            s.glow(c[0], c[1], 12, glow, int(150 * lit))
    # 휘두른 자국
    if anim in ("attack", "skill") and style in ("blade", "heavy") and i in ((5, 6) if anim == "attack" else (6, 7)):
        first = i in (5, 6) and not (anim == "attack" and i == 6) and not (anim == "skill" and i == 7)
        L = dict(sword=25, great=35, rapier=27, axe=25, hammer=24, mace=25, scythe=30, spear=31).get(kind, 24) * k * size
        c = hands["r"] - V(5, 0, 0)
        s.arc(c[0], c[1], L * .45, L + 7, 128 if first else 40, p["wa"] - 4, glow if anim == "skill" and glow else "fff1d6", 235 if first else 110)
    if anim == "attack" and style in ("thrust", "dual") and i == 5:
        e = at(27 if kind == "rapier" else 13)
        s.cap(e - V(30, -.6, 0), e + V(3, 0, 0), .2, .8, M("fff1d6", glow=True))


HERO = {
    "fighter": dict(style="blade", weapon="sword", head="visor", main="5a5f6c", sub="3b3a44", plate="8f97a6", arm="848c9b", tabard="7a2e2a", shield="702a27", pauldron=1., greaves=1, boot="777e8c", cape="4a1f20", plume="8a2f28"),
    "barbarian": dict(style="heavy", weapon="axe", double=1, blade="848b96", head="horn", hat="6a5a4a", hatmetal=.4, hair="6b3a22", beard=4.6, long=6, main="7a5540", sub="4a3628", bare=1, bracer=1, fur="54463a", bulk=1.2, size=1.05, skin="b98463"),
    "monk": dict(style="fist", weapon="fist", head="band", hat="8a3a26", hair="1d1819", main="8c5a2c", sub="4a3022", skin="b98a64", wrap="cbbd9c", glow="ffbf62", tabard="6a3a22", bare=1, bracer=1),
    "rogue": dict(style="dual", weapon="dagger", head="mask", hat="2f3634", main="3b423e", sub="26292b", boot="2f2925", cape="272e2c", face="1a1d1e", eye="cfd8c4", glove="2a2523"),
    "shadowdancer": dict(style="dual", weapon="dagger", head="mask", hat="2b2340", main="3b2f58", sub="221c31", cape="1f1930", face="15111f", eye="c08cff", glove="1f1a2a", trim="8a7ab0", blade="a99fd0"),
    "bladesinger": dict(style="thrust", weapon="rapier", head="circlet", hair="cdbd92", long=9, main="2f5f68", sub="223c46", cape="1f4048", glow="8fe6f0", trim="c0b27a", plate="6c8f98", skin="dcb693"),
    "paladin": dict(style="blade", weapon="hammer", head="great", hat="b9ae90", main="8f8468", sub="4d4636", plate="c0b594", arm="aea386", tabard="d2c7a6", shield="cbbf9b", shape="tower", pauldron=1.2, greaves=1, boot="9a8f74", cape="2f4468", trim="b88f3c", bulk=1.08, glow="ffe08a"),
    "warden": dict(style="blade", weapon="mace", head="great", hat="5f6b58", main="46513e", sub="33352c", plate="6f7d64", arm="66735c", shield="3c4c34", shape="tower", pauldron=1.25, greaves=1, boot="58604f", bulk=1.12, trim="8f8250", fur="3f3a30"),
    "defender": dict(style="blade", weapon="hammer", head="horn", hat="7a8294", hair="8a4524", beard=7.5, main="4d566a", sub="333949", plate="7a8498", arm="727b90", shield="46546e", shape="round", pauldron=1.3, greaves=1, boot="5d6578", bulk=1.32, size=.84, trim="b8924a"),
    "ranger": dict(style="bow", weapon="bow", head="hood", hat="35492f", main="3f5236", sub="4a3828", cape="2b3c27", arm="5b3f2e", skin="cda27c", glow="c8f08a", glove="4a3527"),
    "deadeye": dict(style="gun", weapon="gun", head="brim", hat="3a2c24", hair="241b18", main="5b4030", sub="2e2a2e", cape="33261f", trim="9a7a44", feather="7a2f28", long=5, beard=1.6, skin="c39a78"),
    "wizard": dict(style="staff", weapon="staff", head="brim", tall=1, hat="2b3f6c", hair="b7b9c2", beard=8, main="2f4576", sub="232f4e", robe=1, glow="8fd0ff", cape="223258", long=5, skin="cfa98a"),
    "sorcerer": dict(style="orb", weapon="orb", head="circlet", hair="7a2a1c", long=10, main="6e2430", sub="3f1a22", robe=1, glow="ff8a3a", cape="4a1720", trim="c08a3c", skin="dcb08c"),
    "warlock": dict(style="orb", weapon="orb", head="mask", hat="2c2038", main="33253f", sub="201829", robe=1, glow="8fe06a", eye="8fe06a", book="4a1f2a", cape="221930", trim="6d7a4a", glove="6f6a58"),
    "necromancer": dict(style="staff", weapon="scythe", head="hood", hat="23272b", main="2b3034", sub="1a1d21", robe=1, skin="b9bda6", cape="1b1f23", glow="8ff0c0", trim="8f8a74", blade="98a09c"),
    "artificer": dict(style="blade", weapon="wrench", head="goggle", hair="6b4226", beard=3.6, main="7a5a34", sub="3f3630", plate="8a6a3c", arm="5b3f2e", pauldron=.9, glow="ffd070", trim="c09a50", skin="cf9f78", tabard="54402c"),
    "cleric": dict(style="staff", weapon="staff", head="hood", hat="cfc4a6", main="d2c8ac", sub="8f8464", robe=1, cape="a7996f", glow="ffe39a", trim="b88f3c", skin="d9b08c", tabard="b88f3c"),
    "shaman": dict(style="staff", weapon="totem", head="antler", hat="4a3f34", hair="2a211d", main="2f5f54", sub="4a3b2c", fur="6a5a46", glow="7af0c8", skin="a97a5a", tabard="6a4a30", long=6, bare=1, bracer=1),
    "bard": dict(style="lute", weapon="lute", head="brim", hat="5a2338", hair="6a3a22", main="6a2a42", sub="33283f", cape="47203a", feather="cfc3a6", glow="ffd890", trim="c0a050", skin="d6ab86", long=4),
    "druid": dict(style="staff", weapon="staff", head="antler", hat="46562f", hair="5a4a2c", beard=6, main="4a5a30", sub="3a3022", robe=1, glow="b8f070", cape="35421f", trim="7a6a3c", skin="b98f6c"),
    "psion": dict(style="orb", weapon="orb", head="circlet", hair="8f86a8", long=7, main="4f4478", sub="332c50", robe=1, glow="e79af0", cape="3a3260", trim="a99ac8", skin="cdb0a8"),
}
FOE = {
    "goblin": dict(style="dual", weapon="dagger", head="mask", hat="4a352a", main="5a4632", sub="3a2e24", skin="6d7f42", face="6d7f42", eye="ffcf5a", size=.74, bulk=1.05, bare=1, glove="6d7f42", blade="8f8a80"),
    "goblin_archer": dict(style="bow", weapon="bow", head="mask", hat="3a2f2c", main="4a3a30", sub="33291f", skin="6d7f42", face="6d7f42", eye="ffcf5a", size=.74, bare=1, glove="6d7f42", cape="33281f"),
    "skeleton": dict(style="blade", weapon="sword", head="skull", hat="5a5650", hatmetal=.5, skin="b8ae92", main="4a443c", sub="8f866e", arm="b8ae92", glove="b8ae92", boot="9a9076", bulk=.82, shield="4a3a30", shape="round", blade="8a8578", trim="6a6250", tabard="3f302c"),
    "skeleton_archer": dict(style="bow", weapon="bow", head="skull", skin="b8ae92", main="3f4642", sub="8f866e", arm="b8ae92", glove="b8ae92", boot="9a9076", bulk=.82, eye="7af0c8", cape="2b302e"),
    "drowned_king": dict(style="heavy", weapon="great", head="crown", hair="24413f", beard=9, long=11, skin="6f9490", main="2c4a52", sub="1f3339", plate="4a6a70", arm="3f5d63", pauldron=1.35, greaves=1, boot="35525a", cape="17303a", trim="a8924e", blade="7fa3a8", glow="7fe0ea", bulk=1.2, size=1.12, robe=1),
    "archmage_shade": dict(style="staff", weapon="staff", head="mask", hat="2c2146", main="372a58", sub="211a36", robe=1, cape="1c1530", face="0f0b1a", eye="ff7af0", glow="ff6ae8", trim="8f7ac0", glove="a99ad8", size=1.12),
}


# ---------- 괴물 ----------
def wob(anim, i, n):
    """몸 전체의 앞뒤, 위아래, 힘"""
    a = i / n * math.tau
    if anim == "idle":
        return 0, math.sin(a), 0
    if anim == "run":
        return 2 * math.sin(a), abs(math.sin(a)) * 3, 0
    if anim in ("attack", "skill"):
        t = [0, -3, -6, -8, -9, 12, 11, 6, 2][i]
        return t, [0, 0, -1, -2, -2, 2, 1, 0, 0][i], [0, .2, .5, .8, 1, 1, .6, .2, 0][i]
    if anim == "hurt":
        return -5 + 2 * i, 0, 0
    return 0, 0, 0


def slime(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    k = 1 - i / (n - 1) * .82 if anim == "death" else 1
    sq = y * .9 if anim in ("idle", "run") else (-3 * f if x < 0 else 3)
    m, core, bone = M("35513f"), M("b8f07a", glow=True), M("b9ae90")
    w, h = 17 + (1 - k) * 12 - sq * .5, (14 + sq) * k + 1.5
    s.ball((x, h * .82, 0), (w, h, 12), m)
    s.ball((x - 9, h * .35, 4), (8, 5 * k + 1, 8), m)
    s.ball((x + 11, h * .3, 5), (7, 4.5 * k + 1, 8), m)
    if k > .4:                                # 삼킨 사람의 뼈가 비친다
        c = V(x + 6, h * 1.0, 12)
        s.ball(c, (6, 5.4, 3), bone)
        s.cap(c + V(1, -5, 1), c + V(4, -5.4, 1), 2.4, 1.8, bone)
        for dx in (-.6, 3.8):
            s.ball(c + V(dx, .2, 3), (1.7, 1.9, .8), M("0c100d"))
            s.ball(c + V(dx + .3, .2, 4), (.8, .9, .5), core)
        for q in range(3):
            s.cap((x - 12 + q * 3.4, h * .5, 11), (x - 9 + q * 3.4, h * 1.05, 10.5), .8, .6, bone)
        s.ball((x - 5, h * 1.5, 9), (2.6, 1.4, 1), M("7f9f80"))
    for q, (dx, dy) in enumerate(((-6, .7), (-11, 1.), (2, .4))):
        s.ball((x + dx, h * dy, 11), 1.6, M("22382b"))


def spider(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    dead = anim == "death"
    t = i / (n - 1) if dead else 0
    m, leg = M("3f3340"), M("2c2430")
    by = 14 * (1 - t) + 6 * t + y * .6
    for side in (1, -1):
        for q in range(4):
            ph = math.sin(i / n * math.tau + q * 1.6 + side) * (4 if anim == "run" else .6)
            a = V(x - 3 + q * 3, by, 4 * side)
            foot = V(x - 20 + q * 14 + ph + (6 if f and q == 3 else 0), max(0, ph * .6) + (9 * f if q == 3 and x < 0 else 0) + .8, 13 * side)
            knee = V((a[0] + foot[0]) / 2 + (q - 1.5) * 2, by + 13 - 6 * t, 9 * side)
            if dead:
                foot = lerpv(foot, V(x + (q - 1.5) * 4, by + 10, 6 * side), t)
            s.cap(a, knee, 1.9, 1.5, leg)
            s.cap(knee, foot, 1.5, .5, leg)
    s.ball((x - 13, by + 4, 0), (13, 11, 11), m, 14)
    for q in range(4):
        s.ball((x - 18 + q * 4, by + 10 - abs(q - 1.5), 8), (1.6, 2.2, 1), M("8a3f3a"))
    s.ball((x + 4, by + 1, 2), (8, 6.6, 7), M("4a3c4a"))
    for dx, dy in ((8, 4), (10.4, 2), (7, 1), (9.6, -.6)):
        s.ball((x + dx, by + dy, 9), 1.1, M("ff5a3c", glow=not dead))
    for q in (-1, 1):
        s.cap((x + 10, by - 3, 4 * q), (x + 14 + 2 * f, by - 9, 4 * q), 1.9, .5, M("b8a888"))


def lerpv(a, b, t):
    return a + (b - a) * t


def bat(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    t = i / (n - 1) if anim == "death" else 0
    a = i / n * math.tau
    cy = 34 * (1 - t) + 5 * t + 3 * math.sin(a) * (1 - t)
    flap = math.sin(a * (1 if anim == "idle" else 2)) * (1 - t)
    w, m = M("4a3a44"), M("5c4a50")
    for side in (1, -1):
        sh = V(x - 1, cy + 4, 3 * side)
        el = sh + V(-9 * side - 3, 8 + 7 * flap - 10 * t, 4 * side)
        tip = el + V(-15 * side - 2, -5 + 9 * flap - 2 * t, 0)
        s.plate([sh, el, tip, el + V(-6 * side, -13 + 3 * flap, 0), sh + V(-7 * side, -12 + 2 * flap, 0), sh + V(-1, -7, 0)], w, (.2 * side, .4, .7), folds=2)
        s.cap(sh, el, 1.6, 1.2, m)
        s.cap(el, tip, 1.2, .5, m)
    s.ball((x, cy, 2), (6.6, 8.4, 6), m, -12)
    h = V(x + 5, cy + 8, 3)
    s.ball(h, (5.4, 5, 5), m)
    for q in (-1, 1):
        s.cap(h + V(-1 + q * -1.5, 3, 2 * q), h + V(-3 - q * 2, 11, 3 * q), 2, .5, m)
    s.ball(h + V(4.4, -1, 1), (2.6, 2, 2.4), M("7a5f5c"))
    s.ball(h + V(2.6, 1.4, 5), 1.1, M("ffb63c", glow=t < .8))
    for dx in (3.2, 5.4):
        s.cap(h + V(dx, -2, 3), h + V(dx + .3, -5.5 - f, 3), .8, .3, M("e8e0cc"))


def wraith(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    t = i / (n - 1) if anim == "death" else 0
    c, dk = M("5a6680"), M("0e0d18")
    by = 12 + 2.5 * y - 10 * t
    sway = math.sin(i / n * math.tau) * 2.5
    k = 1 - .55 * t
    s.glow(x, by + 26 * k, 26 * k, "7fd0ff", int(70 * (1 - t)))
    pts = [(x - 9, by + 38 * k, -2), (x + 8, by + 38 * k, -2), (x + 13, by + 14 * k, 0), (x + 9 - sway, by - 4, 0), (x + 5, by + 5, 0), (x - sway, by - 9, 0), (x - 5, by + 4, 0), (x - 11 - sway * 1.4, by - 7, 0), (x - 13, by + 12 * k, 0)]
    s.plate(pts, c, (0, .1, .9), folds=4, bulge=.9)
    h = V(x + 2, by + 44 * k, 3)
    s.ball(h - V(2, -1, 0), (9.4, 10.5, 9), c, 0)
    s.cap(h + V(-6, 5, 0), h + V(-15, 4, 0), 5, 1, c)
    s.ball(h + V(3, -1, 4), (5.6, 7.2, 6), dk)
    for dx in (1.6, 6):
        s.ball(h + V(dx, .6, 11), (1.4, 1.1, .6), M("9fe8ff", glow=t < .9))
    for q in (1, -1):
        a = V(x + 2, by + 32 * k, 6 * q)
        b = a + V(14 + f * 6, -4 + 9 * f - 14 * t, 3 * q)
        s.cap(a, b, 5, 3.4, c)
        for g in (-1, 0, 1):
            s.cap(b, b + V(6 + f * 2, g * 2.6 - 1, 1), 1.2, .4, M("b8c4d8"))


def golem(s, anim, i, n, col="6d6a64", hot=None, big=1.):
    x, y, f = wob(anim, i, n)
    t = i / (n - 1) if anim == "death" else 0
    m, lt = M(col), M(hot or "d8a040", glow=t < .7)
    dk = M("%02x%02x%02x" % tuple(int(int(col[j:j + 2], 16) * .72) for j in (0, 2, 4)))
    drop = 17 * t
    a = i / n * math.tau
    st = math.sin(a) * 6 if anim == "run" else 0
    for q, dx in ((-1, -7 + st), (1, 8 - st)):
        s.ball((x * .4 + dx, 5, 4 * -q), (6.4, 5.6, 6), dk)
        s.ball((x * .4 + dx * .9, 13 - drop * .4, 4 * -q), (5.6, 6.6, 6), m)
    cy = 32 + y - drop
    s.ball((x * .6, cy - 8, 0), (11, 8, 9), dk)
    s.ball((x * .8, cy + 3, 0), (17, 13.5, 12), m, -6 + 20 * t)
    s.ball((x * .8 - 6, cy + 11, 4), (8, 6, 7), m, 20)
    s.ball((x * .8 + 9, cy + 9, 3), (7.4, 6, 7), m, -16)
    for p0, p1 in (((-3, 7), (2, 1)), ((2, 1), (-1, -5)), ((2, 1), (8, 3)), ((-1, -5), (4, -9))):
        s.cap((x * .8 + p0[0], cy + p0[1], 13), (x * .8 + p1[0], cy + p1[1], 13), 1.15 if hot else .8, .9, lt)
    h = V(x + 6 + 3 * t, cy + 18 - 5 * t, 6)
    s.ball(h, (7, 6.4, 6.6), m, -8)
    s.ball(h + V(1.6, 2.6, 2), (6.4, 2.6, 6), dk, -6)
    for dx in (1.4, 5.6):
        s.ball(h + V(dx, -.6, 6.6), (1.4, 1.1, .8), lt)
    for q in (1, -1):
        sh = V(x * .8 - 13 * q * .55 + 2, cy + 7, 11 * q)
        s.ball(sh, (8, 7.4, 7.4), m, 10 * q)
        if q == 1:
            up = [(-4, -20), (-8, -14), (-14, 2), (-15, 14), (-14, 17), (15, -18), (15, -20), (8, -20), (0, -20)][i] if anim in ("attack", "skill") else (3 + st * .8, -21 + y)
        else:
            up = (10 - st * .8, -20 + y)
        hand = sh + V(up[0], up[1] + drop * .4, 2 * q)
        hand[1] = max(6, hand[1])
        el, hand = ik(sh, hand, 11, 11, V(-1, -.2, .4 * q))
        s.cap(sh, el, 5, 4.4, dk)
        s.cap(el, hand, 5.2, 6.4, m)
        s.ball(hand, (7.4, 7, 7), m)
        s.cap(hand + V(3, 3, 4), hand + V(6, 1, 4), 1.4, 1.4, dk)
    if hot:
        s.glow(x, cy, 30, hot, int(80 * (1 - t)))


def ballista(s, anim, i, n):
    t = i / (n - 1) if anim == "death" else 0
    wood, iron, lt = M("5f4a38"), M("646a74", .9), M("7fe0f0", glow=t < .6)
    rec = [0, -1, -2, -3, -3, -7, -5, -2, 0][i] if anim in ("attack", "skill") else 0
    if anim == "hurt":
        rec = -3
    cy = 25 - 13 * t
    for dx, z in ((-15, 5), (13, 6), (-3, -8)):
        s.cap((0, cy - 3, 0), (dx, 1.6, z), 2.8, 2.2, wood)
        s.ball((dx, 1.8, z), 2.6, iron)
    s.ball((0, cy - 1, 0), (6.4, 5, 6), iron)
    a = -.05 - .5 * t
    d, u = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0)
    c = V(rec, cy + 6, 2)
    s.cap(c - d * 19, c + d * 24, 3.4, 2.8, wood)
    s.cap(c - d * 10 + V(0, 0, 3), c + d * 24 + V(0, 0, 3), 1.2, 1.2, iron)
    load = anim in ("attack", "skill") and i < 5 or anim in ("idle", "run")
    pull = -13 if load else 10
    for q in (1, -1):
        e = c + d * 12 + u * 15 * q - d * (6 if load else 1) + V(0, 0, 8 * q)
        s.cap(c + d * 20, c + d * 19 + u * 9 * q, 2.6, 2, iron)
        s.cap(c + d * 19 + u * 9 * q, e, 2, 1, iron)
        s.cap(e, c + d * pull + V(0, 0, 4), .5, .5, M("cfc8b6"))
    if load:
        s.cap(c + d * pull + V(0, 0, 5), c + d * 27 + V(0, 0, 5), 1, 1, M("a08a64"))
        s.blade(c + d * 27 + V(0, 0, 5), c + d * 34 + V(0, 0, 5), 2.4, M("b9c1cf", 1.), .3)
    s.ball(c - d * 6 + V(0, 3, 4), (4.4, 4.4, 3), iron)
    s.ball(c - d * 6 + V(0, 3, 6.4), (2.6, 2.6, 2), lt)
    if anim == "attack" and i == 5:
        s.cap(c + d * 26, c + d * 48, 1.6, .2, M("fff1d6", glow=True))


def owlbear(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    t = i / (n - 1) if anim == "death" else 0
    m, dk, lt = M("5c4433"), M("44322a"), M("8f7354")
    a = i / n * math.tau
    st = math.sin(a) * 8 if anim == "run" else 0
    drop = 20 * t
    for q, dx in ((-1, -9 + st), (1, 7 - st)):
        kn = V(x * .4 + dx + 2, 13 - drop * .35, -5 * q)
        s.cap((x * .5 + dx * .7, 21 - drop * .8, -4 * q), kn, 7.4, 5.4, dk if q < 0 else m)
        s.cap(kn, (x * .4 + dx, 4, -5 * q), 5, 4, dk if q < 0 else m)
        for g in (-1, 0, 1):
            s.cap((x * .4 + dx + 3, 2.4, -5 * q + g * 2), (x * .4 + dx + 8, 1, -5 * q + g * 2 + 1), 1.4, .4, M("cfc3a6"))
    cy = 33 + y - drop
    s.ball((x * .6 - 3, cy - 6, 0), (14.5, 12, 11.5), m)
    s.ball((x * .8, cy + 5, 0), (16, 12.5, 12), m, -18)
    s.ball((x * .8 + 5, cy - 2, 5), (9.4, 13, 9), lt, -8)
    for q in range(14):                      # 가슴 깃털: 아래로 처진 짧은 결
        p0 = V(x * .8 - 1 + (q * 5 % 14), cy + 7 - q * 1.35, 12.6)
        s.cap(p0, p0 + V(-.8, -3.4, .4), 1.2, .3, M("6d5540") if q % 3 else M("a78a68"))
    for q in range(6):                       # 등 털
        s.cap((x * .8 - 6 - q * 2, cy + 15 - q * 4.6, 2), (x * .8 - 14 - q * 1.4, cy + 14 - q * 5.6, 0), 3, .6, dk)
    h = V(x + 8 + 4 * t, cy + 19 - 6 * t, 5)
    s.ball(h, (10, 9.4, 9.4), m, -8)
    for q in (1, -1):
        s.cap(h + V(-3 - 3 * q, 6, 5 * q), h + V(-7 - 4 * q, 15, 6 * q), 3, .5, dk)
    for dx, z in ((1.4, 8.4), (8, 6)):
        s.ball(h + V(dx, 1.4, z - 3), (4.4, 4.6, 3), lt)
        s.ball(h + V(dx + .4, 1.4, z), (2.3, 2.5, 1), M("ffbe3c", glow=t < .7))
        s.ball(h + V(dx + .9, 1.4, z + 1), (1, 1.5, .6), M("120c0c"))
    open_ = 3 * f
    s.cap(h + V(6, -1.6, 7), h + V(11.5, -6, 7), 2.7, .7, M("b88a3c"))
    if open_:
        s.cap(h + V(5, -5, 6), h + V(9.5, -8 - open_, 6), 1.8, .5, M("8a6228"))
    for q in (1, -1):
        sh = V(x * .8 + 2 - 5 * q, cy + 8, 9 * q)
        if anim in ("attack", "skill"):
            up = [(6, -15), (0, -8), (-8, 6), (-9, 15), (-8, 18), (17, -6), (14, -15), (10, -16), (7, -16)][i]
            up = up if q == 1 else (up[0] + 3, up[1] - 3)
        else:
            up = (8 + st * q * .7, -17 + y)
        el, hand = ik(sh, sh + V(up[0], up[1] + drop * .35, 2 * q), 12, 12, V(-1, -.4, .4 * q))
        hand[1] = max(4, hand[1])
        s.cap(sh, el, 6.4, 5.2, m if q == 1 else dk)
        s.cap(el, hand, 5.4, 4.4, m if q == 1 else dk)
        for g in (-1, 0, 1):
            s.cap(hand + V(2, g * 2.2, 2), hand + V(8, g * 3 - 3, 3), 1.4, .3, M("d8ccb0"))
    if anim in ("attack", "skill") and i in (5, 6):
        for g in (-4, 0, 4):
            s.arc(x + 2, cy + 8 + g, 24, 27.5, 100 if i == 5 else 20, -48, "fff1d6", 230 if i == 5 else 90)


def wyrm(s, anim, i, n):
    x, y, f = wob(anim, i, n)
    t = i / (n - 1) if anim == "death" else 0
    a = i / n * math.tau
    m, belly, spine = M("4f7f98"), M("a9c4cc"), M("d8ecf2")
    x *= .8
    sw = math.sin(a) * 2
    pts = [V(-40, 5, -4), V(-26, 7 + sw * .4, 4), V(-10, 7, 7), V(4, 8, 4), V(9, 17 - 8 * t, 0), V(2 + x * .3 + sw * .4, 30 - 20 * t, -2), V(x * .7 + sw, 44 - 34 * t, 0), V(9 + x + sw + 9 * t, 55 - 47 * t + y, 3)]
    rs = [2, 5.4, 8.2, 9, 8.8, 8, 7, 6]
    path, rad = [], []
    for q in range(len(pts) - 1):
        for u in np.linspace(0, 1, 5, endpoint=False):
            path.append(lerpv(pts[q], pts[q + 1], u)); rad.append(rs[q] + (rs[q + 1] - rs[q]) * u)
    path.append(pts[-1]); rad.append(rs[-1])
    for q in range(len(path) - 1):
        s.cap(path[q], path[q + 1], rad[q], rad[q + 1], m)
        d = path[q + 1] - path[q]
        nn = V(-d[1], d[0], 0) / max(1e-3, np.hypot(d[0], d[1]))
        if q > 14:
            s.ball(path[q] - nn * rad[q] * .55 + V(0, 0, 4), (rad[q] * .5, rad[q] * .42, 4), belly, math.degrees(math.atan2(d[1], d[0])))
        if q % 2 == 0 and q > 3:
            s.cap(path[q] + nn * rad[q] * .8, path[q] + nn * (rad[q] + 6) - d * .8, 2, .4, spine)
    h = path[-1] + V(4, 1, 2)
    s.ball(h, (8.4, 6.6, 7), m, -8)
    s.cap(h + V(4, 1, 1), h + V(16, -1 + f, 1), 4.6, 2.6, m)
    s.cap(h + V(3, -4 - 2 * f, 0), h + V(13, -6 - 5 * f, 0), 3, 1.6, m)
    for q in range(4):
        s.cap(h + V(6 + q * 2.8, -1.6, 4), h + V(6.4 + q * 2.8, -4.4, 4), .9, .3, spine)
    for q in (1, -1):
        s.cap(h + V(-3, 4, 4 * q), h + V(-15, 11 + 2 * q, 5 * q), 2.6, .5, spine)
    s.ball(h + V(4, 2.8, 7), (1.9, 1.4, .8), M("9ff4ff", glow=t < .7))
    if f > .7 and x > 0:
        s.glow(h[0] + 22, h[1] - 4, 20, "bff4ff", 190)
        for q in range(5):
            s.cap(h + V(15, -3, 5), h + V(30 + q * 2, -10 + q * 4, 5), 1.4, .3, M("e4fbff", glow=True))
    elif f > .3:
        s.glow(h[0] + 14, h[1] - 3, 12, "bff4ff", int(150 * f))


BEAST = {"slime": slime, "spider": spider, "bat": bat, "wraith": wraith, "golem": golem, "turret": ballista, "owlbear": owlbear,
         "forge_golem": lambda s, a, i, n: golem(s, a, i, n, "4a3a38", "ff7a2a"), "frost_wyrm": wyrm}


def draw(id_, anim, i, n):
    if id_ in BEAST:
        s = Scene()
        if id_ == "owlbear" and anim == "death":       # 옆으로 무너진다
            BEAST[id_](s, "hurt" if i < 3 else "idle", 0, 6)
            t = min(1., i / 6) ** 1.6
            im = s.render().rotate(84 * t, Image.NEAREST, center=(FOOT[0] - 8, FOOT[1] - 9 - 7 * t), translate=(int(12 * t), int(12 * t)))
            return im
        BEAST[id_](s, anim, i, n)
        return s.render()
    spec = {"skin": "d0a47e", **(HERO.get(id_) or FOE[id_])}
    return human(spec, anim, i, n)


def sheet(id_):
    cols = max(n for n, _ in ANIMS.values())
    im = Image.new("RGBA", (W * cols, H * len(ANIMS)))
    for row, (anim, (n, _)) in enumerate(ANIMS.items()):
        for i in range(n):
            im.paste(draw(id_, anim, i, n), (i * W, row * H))
    im.save(OUT / f"{id_}.png", optimize=True)
    x0, y0, x1, _ = im.crop((0, 0, W, H)).getbbox()
    if id_ in BEAST:
        side = min(H, max(x1 - x0, FOOT[1] - y0))
        port = [max(0, (x0 + x1 - side) // 2), max(0, FOOT[1] - side), side]
    else:
        k = (HERO.get(id_) or FOE[id_]).get("size", 1.)
        port = [int(FOOT[0] - 14 * k), int(FOOT[1] - 64 * k), int(36 * k)]
    (OUT / f"{id_}.json").write_text(json.dumps({
        "w": W, "h": H, "foot": FOOT, "portrait": port, "scale": 2, "head": FOOT[1] - y0,
        "anims": {a: {"row": r, "n": n, "fps": f} for r, (a, (n, f)) in enumerate(ANIMS.items())}}), "utf-8")
    return id_


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ids = sys.argv[1:] or [*HERO, *FOE, *BEAST]
    with ProcessPoolExecutor() as pool:
        for _ in pool.map(sheet, ids):
            pass
    print(f"그림 {len(ids)}종 완성: {OUT}")
