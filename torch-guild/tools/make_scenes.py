"""배경 그림을 만든다. 640×360으로 그리고 게임에서 두 배로 키운다.

사용: python3 tools/make_scenes.py      결과: assets/scenes/<이름>.png
전투 배경은 지역 5곳, 메뉴 배경은 길드 회관과 바깥 풍경. 빛나는 자리(횃불, 창)는 lights.json 에 적어 게임이 일렁이게 한다.
"""
import json, math, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "scenes"
W, H, HZ = 640, 360, 158
Y, X = np.mgrid[0:H, 0:W].astype(float)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
BAY = np.tile(BAYER, (H // 4, W // 4))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def noise(seed, sx, sy, w=W, h=H, oct=4):
    r = np.random.default_rng(seed)
    out, amp, tot = np.zeros((h, w)), 1., 0.
    for o in range(oct):
        gx, gy = max(2, int(w / sx * 2 ** o) + 2), max(2, int(h / sy * 2 ** o) + 2)
        g = r.random((gy, gx))
        yy, xx = np.linspace(0, gy - 1.001, h), np.linspace(0, gx - 1.001, w)
        y0, x0 = yy.astype(int), xx.astype(int)
        fy, fx = (yy - y0)[:, None], (xx - x0)[None, :]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        v = (g[y0][:, x0] * (1 - fx) + g[y0][:, x0 + 1] * fx) * (1 - fy) + (g[y0 + 1][:, x0] * (1 - fx) + g[y0 + 1][:, x0 + 1] * fx) * fy
        out += v * amp
        tot += amp
        amp *= .5
    return out / tot


class Pic:
    def __init__(s, wall, floor, seed):
        s.a = np.zeros((H, W, 3))          # 색
        s.e = np.zeros((H, W, 3))          # 스스로 내는 빛
        s.seed, s.lights = seed, []
        s.r = np.random.default_rng(seed)
        s.wall, s.floor = rgb(wall), rgb(floor)

    def fill(s, mask, col, k=1.):
        col = rgb(col) if isinstance(col, str) else col
        k = np.asarray(k, float)
        v = col * (k[..., None] if k.ndim else k)
        s.a = np.where(mask[..., None], v, s.a)

    def stones(s, y0, y1, bw, bh, var=.16, gap=.45, seed=0):
        """벽돌 벽: 돌마다 밝기가 다르고 윗면이 밝다"""
        row = ((Y - y0) // bh).astype(int)
        r = np.random.default_rng(s.seed + seed)
        rows = int((y1 - y0) / bh) + 2
        off = r.uniform(0, bw, rows)
        x = X + off[np.clip(row, 0, rows - 1)]
        c = (x // bw).astype(int)
        tb = r.uniform(1 - var, 1 + var, (rows, W // bw + 4))
        k = tb[np.clip(row, 0, rows - 1), np.clip(c, 0, W // bw + 3)]
        ix, iy = x % bw, (Y - y0) % bh
        k = k * np.where((ix < 1) | (iy < 1), gap, 1.)
        k = k * np.where((iy >= 1) & (iy < 2.2) & (ix >= 1), 1.28, 1.) * np.where((iy > bh - 2) & (ix >= 1), .8, 1.)
        k = k * (.72 + .56 * noise(s.seed + seed + 7, 26, 18))
        s.fill((Y >= y0) & (Y < y1), s.wall, k)

    def ground(s, kind="slab"):
        """원근이 있는 바닥"""
        m = Y >= HZ
        d = 1 / np.maximum(1, Y - HZ + 26)                    # 먼 정도
        u, v = (X - W / 2) * d * 90, d * 2600
        if kind == "slab":
            row = np.floor(v / 5.6)
            uu = u + (row % 2) * 17 + np.sin(row * 12.9) * 6
            c = np.floor(uu / 34)
            h = np.modf(np.abs(np.sin(row * 127.1 + c * 311.7) * 43758.5))[0]
            iu, iv = uu % 34, v % 5.6
            k = .8 + .34 * h
            k = np.where((iu < .9) | (iv < .3), .5, k) * np.where((iv > 5.1), 1.14, 1.)
            k *= .74 + .5 * noise(s.seed + 3, 60, 16)
        else:
            n = noise(s.seed + 3, 90, 14, oct=5)
            k = .62 + .75 * n + .12 * np.sin(v * 1.7 + n * 9)
        k = k * np.clip(.62 + (Y - HZ) / 260, .5, 1.1)
        s.fill(m, s.floor, k)

    def pillar(s, x, w, y0=-1, y1=HZ + 9, col=None, k0=1.):
        col = s.wall if col is None else rgb(col)
        t = (X - x) / w
        m = (t >= 0) & (t < 1) & (Y >= y0) & (Y < y1)
        shade = (.55 + .75 * np.sin(np.clip(t * 1.15 + .12, 0, 1) * math.pi)) * (.8 + .4 * noise(s.seed + int(x), 9, 40))
        shade = shade * np.where((Y.astype(int) % 38) < 1, .55, 1)
        s.fill(m, col, shade * k0)
        for yy, hh, ex in ((y1 - 9, 9, 5), (y0, 10, 4)):
            b = (X >= x - ex) & (X < x + w + ex) & (Y >= yy) & (Y < yy + hh)
            s.fill(b, col, np.where(Y < yy + 2, 1.35, .82) * shade.clip(.6, 1.2) * k0)
        s.a *= 1 - (.42 * np.exp(-((X - x - w - 5) / 9) ** 2) * ((X > x + w) & (Y < y1)))[..., None]

    def arch(s, x, w, top, col="07060a", bottom=HZ):
        r = w / 2
        cx = x + r
        d = np.hypot(X - cx, np.minimum(0, Y - (top + r)))
        m = (d < r) & (Y < bottom)
        ring = (d >= r) & (d < r + 7) & (Y < bottom)
        ang = np.arctan2(Y - top - r, X - cx)
        s.fill(ring, s.wall, np.where(Y < top + r, 1.15 + .25 * np.sign(np.sin(ang * 14)), 1.1 + .2 * np.sign(np.sin(Y * .5))) * (.8 + .4 * noise(s.seed + 9, 8, 8)))
        s.fill(m, col)
        return m

    def light(s, x, y, r, col, k=1., flick=True, kind="torch"):
        c = rgb(col) / 255
        d = np.hypot(X - x, (Y - y) * 1.05)
        g = k * np.exp(-(d / r) ** 1.35)
        s.e += g[..., None] * c
        if flick:
            s.lights.append([int(x * 2), int(y * 2), int(r * 2), col, kind])

    def torch(s, x, y, col="ff9a42", r=88, k=1.35):
        for q in range(9):
            s.fill((abs(X - x) < 1.6 - q * .06) & (abs(Y - y - 5 - q) < 1), "3a2c22", 1.1)
        s.fill((abs(X - x) < 4) & (abs(Y - y - 3) < 1.5), "5a5048")
        s.light(x, y - 4, r, col, k)

    def fog(s, col, k=.5, y=HZ, spread=46):
        n = noise(s.seed + 21, 170, 22)
        g = np.exp(-((Y - y) / spread) ** 2) * (.35 + .9 * n) * k
        s.a = s.a * (1 - g[..., None]) + rgb(col) * g[..., None]

    def done(s, name, amb=.34, tint="8a90b0", vign=.62, levels=22):
        t = rgb(tint) / 255
        out = s.a * (amb * t + s.e)
        v = 1 - vign * np.clip(np.hypot((X - W / 2) / (W * .62), (Y - H * .48) / (H * .72)) - .35, 0, 1) ** 1.4
        out = out * v[..., None]
        out = 255 * (1 - np.exp(-out / 200))
        step = 255 / levels / 2.2
        out = np.floor(out / step + .5 + BAY[..., None] * .9) * step
        Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).quantize(160, dither=Image.Dither.NONE).save(OUT / f"{name}.png", optimize=True)
        return name, s.lights


def blob(cx, cy, rx, ry, seed, rough=.3):
    a = np.arctan2(Y - cy, X - cx)
    r = np.random.default_rng(seed)
    k = 1 + sum(rough / q * np.sin(a * q + r.uniform(0, 6.3)) for q in range(2, 9))
    return np.hypot((X - cx) / rx, (Y - cy) / ry) < k


def root(s, x0, y0, x1, y1, w0, w1, col, seed, k=1.):
    r = np.random.default_rng(seed)
    mx, my = (x0 + x1) / 2 + r.uniform(-30, 30), (y0 + y1) / 2 + r.uniform(-12, 12)
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 1.2) + 4
    for t in np.linspace(0, 1, n):
        x = (1 - t) ** 2 * x0 + 2 * t * (1 - t) * mx + t * t * x1
        y = (1 - t) ** 2 * y0 + 2 * t * (1 - t) * my + t * t * y1
        w = w0 + (w1 - w0) * t
        a0, a1, b0, b1 = int(max(0, y - w - 1)), int(min(H, y + w + 2)), int(max(0, x - w - 1)), int(min(W, x + w + 2))
        if a0 >= a1 or b0 >= b1:
            continue
        yy, xx = Y[a0:a1, b0:b1], X[a0:a1, b0:b1]
        d = ((xx - x) ** 2 + (yy - y) ** 2) / max(.4, w * w)
        sh = (1.25 - .55 * ((yy - y) / max(1, w) * .5 + .5) - .3 * d) * k * (.85 + .3 * math.sin(t * 60))
        s.a[a0:a1, b0:b1] = np.where((d < 1)[..., None], rgb(col) * sh[..., None], s.a[a0:a1, b0:b1])


def forest():
    s = Pic("4a5442", "5a5844", 11)
    n = noise(5, 50, 60)
    s.fill(Y < HZ, "2c3a34", .4 + .9 * n)
    m = s.arch(262, 116, 38, "1c3038")
    s.fill(m, "3b5c62", .5 + .8 * noise(8, 60, 30) * np.clip((Y - 30) / 90, .3, 1.4))
    for q in range(7):
        x = 270 + q * 17
        s.fill(m & (abs(X - x - 3 * np.sin(Y / 17 + q)) < 1.6 + (q % 3)), "13201f")
    for i, (x, w) in enumerate(((-20, 74), (92, 46), (178, 58), (402, 54), (500, 40), (574, 86))):
        c = X - x - 7 * np.sin(Y / 31 + i)
        k = (.45 + .85 * np.sin(np.clip(c / w, 0, 1) * math.pi)) * (.6 + .8 * noise(30 + i, 5, 60))
        s.fill((c > 0) & (c < w) & (Y < HZ + 7), "57493a", k)
    s.ground("dirt")
    for i in range(20):
        x = s.r.uniform(0, W)
        root(s, x, s.r.uniform(-20, 20), x + s.r.uniform(-60, 60), s.r.uniform(60, 190), s.r.uniform(2, 5), .8, "4a3d30", 60 + i)
    for i, (a, b, c, d) in enumerate(((0, 178, 170, 204), (640, 172, 455, 196), (110, 164, 300, 176), (560, 330, 640, 300), (-10, 330, 120, 352))):
        root(s, a, b, c, d, 8, 2, "5a4a39", 90 + i)
    for i in range(420):
        x, y = s.r.uniform(0, W), HZ + s.r.uniform(0, 1) ** 1.3 * (H - HZ)
        z = 1 + (y - HZ) / 60
        s.fill((abs(X - x) < z * .8) & (Y < y) & (Y > y - z * s.r.uniform(1, 3)), "6f7f4a" if i % 3 else "4d6040", s.r.uniform(.6, 1.2))
    for x, y in ((70, 176), (84, 181), (214, 168), (450, 170), (462, 174), (604, 186), (590, 180), (36, 300), (610, 322)):
        s.fill(blob(x, y, 6, 3.4, int(x)), "6fd0c0", 1.4); s.fill((abs(X - x) < 1.4) & (Y > y) & (Y < y + 8), "a8b8a0")
        s.light(x, y, 26, "5fe8d0", .55)
    s.fog("6f8f88", .5)
    s.light(320, 92, 120, "7fc0c8", .9)
    s.torch(166, 104); s.torch(478, 104)
    return s.done("forest", .5, "7f9a96")


def crypt():
    s = Pic("5f6a70", "56626a", 22)
    s.stones(0, HZ, 34, 15)
    for x in (46, 512):
        s.arch(x, 82, 52, "0b0f14")
        for q in range(4):
            s.fill((abs(X - x - 16 - q * 17) < 1.2) & (Y > 60) & (Y < HZ), "3a4650")
    m = s.arch(262, 116, 26, "05080b")
    s.fill(m & (Y > 128), "39454c", (.6 + ((Y - 128) // 6 % 2) * .3))
    for x in (300, 340):                       # 문 안의 석관
        s.fill((X > 286) & (X < 354) & (Y > 112) & (Y < 134), "6a7880", .75)
    s.fill((X > 282) & (X < 358) & (Y > 108) & (Y < 114), "8f9ca2", .8)
    s.light(320, 104, 60, "58e0d8", .95, True, "soul")
    s.ground()
    for x in (196, 408, -8, 612):
        s.pillar(x, 34)
    for x, y in ((130, 128), (470, 128)):          # 벽감의 해골
        for q in range(3):
            s.fill(blob(x + q * 13, y + 22, 5.4, 5, 3 + q, .06), "b0a88e", 1); s.fill((abs(abs(X - x - q * 13) - 2) < 1.2) & (abs(Y - y - 22) < 1.4), "12100f")
    water = (Y > HZ + 12) & (noise(41, 150, 16) > .5)
    s.fill(water, "2f5a68", .7 + .6 * (noise(42, 60, 5) > .55))
    for i in range(16):
        x, y = s.r.uniform(20, 620), s.r.uniform(HZ + 16, H - 8)
        s.fill(blob(x, y, s.r.uniform(3, 9), 2.4, i, .4), "6f7a7e", s.r.uniform(.6, 1.1))
    s.fog("5f9aa0", .55, HZ + 14, 40)
    s.torch(222, 92, "ffa650", 72); s.torch(434, 92, "ffa650", 72)
    return s.done("crypt", .54, "7894a8")


def mine():
    s = Pic("66543f", "5f4e3c", 33)
    n = noise(6, 44, 40, oct=5)
    s.fill(Y < HZ, s.wall, .35 + 1.05 * n)
    s.fill((noise(7, 24, 20) > .62) & (Y < HZ), "3a2f26", .5 + n)
    m = blob(320, 112, 74, 62, 12, .08) & (Y < HZ)
    s.fill(m, "0a0706")
    s.ground("dirt")
    for q in range(11):                        # 선로
        y = HZ + 2 + q * q * 1.75
        w = 22 + (y - HZ) * .62
        s.fill((abs(X - 320) < w + 7 + q * .6) & (abs(Y - y) < 1.2 + q * .24), "4a3626", 1.05)
    for d in (-1, 1):
        s.fill((abs(X - 320 - d * (22 + (Y - HZ) * .62)) < 1.2 + (Y - HZ) / 90) & (Y >= HZ), "9a8f86", .9)
    for x in (38, 214, 412, 588):              # 갱목
        for a, b, c, dd in ((x - 6, 10, 13, HZ + 4),):
            s.fill((X > a) & (X < a + c) & (Y > b) & (Y < dd), "6f5236", (.6 + .7 * np.sin(np.clip((X - a) / c, 0, 1) * 3.1)) * (.75 + .5 * noise(int(x), 4, 50)))
    for y0, h in ((12, 14),):
        s.fill((Y > y0) & (Y < y0 + h), "6a4e34", (1.2 - .6 * (Y - y0) / h) * (.75 + .5 * noise(77, 60, 4)))
        s.fill((abs(Y - y0 - h) < 2), "120c08")
    for i in range(34):                        # 광맥
        x, y = s.r.uniform(0, W), s.r.uniform(34, HZ - 14)
        if m[int(y), int(x)]:
            continue
        s.fill(blob(x, y, s.r.uniform(1.6, 4), s.r.uniform(1.4, 3), i, .4), "f0a040", 1.2)
        s.light(x, y, 13, "ff9a3a", .5, False)
    for x, y, r_ in ((92, 176, 30), (548, 172, 34), (610, 184, 24), (30, 190, 26)):
        for q in range(7):
            s.fill(blob(x + s.r.uniform(-r_, r_), y - s.r.uniform(-4, 10), s.r.uniform(7, 14), s.r.uniform(5, 9), int(x) + q, .25), "75624c", s.r.uniform(.6, 1.15))
    s.fill((X > 456) & (X < 506) & (Y > 142) & (Y < 166), "5a5450", .7 + .4 * ((X // 8) % 2)); s.fill((X > 452) & (X < 510) & (Y > 138) & (Y < 143), "8a817a")
    for x in (468, 494):
        s.fill(np.hypot(X - x, Y - 169) < 6, "2c2826")
    s.torch(120, 88, "ff9238", 96, 1.5); s.torch(500, 88, "ff9238", 96, 1.5)
    s.fog("6a5038", .3)
    return s.done("mine", .5, "a898a0")


def fort():
    s = Pic("6a7688", "8590a4", 44)
    s.fill(Y < HZ, "2a3a58", .6 + .9 * noise(4, 200, 40) * (Y / HZ) + .25)
    s.light(504, 34, 70, "c8dcff", .6, False)
    s.fill(np.hypot(X - 504, Y - 34) < 11, "dfe8f8", 1.5)
    peak = 92 - 40 * np.abs(np.sin(X / 71)) - 18 * np.abs(np.sin(X / 23 + 1))
    s.fill((Y > peak) & (Y < HZ), "4a5c7a", .55 + .8 * noise(48, 34, 26) + .35 * (Y < peak + 9))
    s.wall = rgb("68758a")
    keep = s.a.copy()
    s.stones(64, HZ, 30, 13)
    gap = (Y < 80) & ((X // 26) % 2 == 0)
    s.a = np.where(gap[..., None], keep, s.a)
    s.arch(276, 88, 70, "0a0e16")
    for q in range(6):
        s.fill((abs(X - 288 - q * 13) < 1.5) & (Y > 74) & (Y < 132), "3c4658")
    s.ground()
    for x in (120, 470):
        s.pillar(x, 44, 24)
        s.fill((X > x + 11) & (X < x + 33) & (Y > 52) & (Y < 112 + 6 * np.abs((X - x - 22) / 11)), "5a2a30", .7 + .5 * np.sin((X - x) / 3.4) ** 2)
    for i in range(58):                        # 고드름
        x = s.r.uniform(0, W); L = s.r.uniform(5, 26)
        y0 = 80 if 0 < 1 else 0
        s.fill((abs(X - x) < 2.4 * (1 - (Y - y0) / L)) & (Y >= y0) & (Y < y0 + L), "bcd8ee", 1.1)
    snow = noise(45, 110, 12) > .5
    s.fill((Y > HZ + 2) & snow, "c4d2e6", .7 + .45 * noise(46, 40, 6))
    for x, y in ((66, 170), (590, 172), (236, 166)):   # 얼어 선 파수병
        s.fill((abs(X - x) < 6) & (Y > y - 34) & (Y < y), "7f94ac", .8 + .5 * ((X - x) < -1)); s.fill(np.hypot(X - x, (Y - y + 39)) < 5, "8fa6be")
        s.fill((abs(X - x - 9) < 1) & (Y > y - 62) & (Y < y), "9ab0c4")
    s.fog("a8c0dc", .42)
    s.torch(222, 100, "8fc8ff", 84, 1.0); s.torch(418, 100, "8fc8ff", 84, 1.0)
    s.light(320, 120, 60, "78a8ff", .5)
    return s.done("fort", .52, "9ab0d8")


def tower():
    s = Pic("574b6c", "554a68", 55)
    s.stones(0, HZ, 28, 17)
    m = (np.hypot(X - 320, (Y - 66) * 1.0) < 58) & (Y < HZ)
    s.fill(np.hypot(X - 320, Y - 66) < 66, s.wall, 1.3 * (.8 + .4 * noise(3, 9, 9)))
    s.fill(m, "2a1f4a", .5 + 1.1 * noise(9, 60, 40))
    for i in range(70):
        x, y = s.r.uniform(262, 378), s.r.uniform(8, 124)
        if m[int(y), int(x)]:
            s.a[int(y), int(x)] = rgb("e8dcff") * s.r.uniform(.5, 1.3)
    for a in range(8):
        t = a / 8 * math.pi
        s.fill(m & (np.abs((X - 320) * math.sin(t) - (Y - 66) * math.cos(t)) < 1.1), "191228")
    s.fill(m & (abs(np.hypot(X - 320, Y - 66) - 30) < 1.4), "191228")
    for x, w in ((40, 92), (506, 92)):          # 책장
        s.fill((X > x) & (X < x + w) & (Y > 44) & (Y < HZ + 4), "33261f", 1)
        for q in range(4):
            y0 = 50 + q * 28
            cx = x + 5
            while cx < x + w - 8:
                bw, bh = s.r.integers(3, 7), s.r.integers(14, 22)
                if s.r.random() > .16:
                    s.fill((X >= cx) & (X < cx + bw) & (Y > y0 + 23 - bh) & (Y < y0 + 23), ["6a3038", "3a4a68", "5a5a3a", "6a5434", "4a3560"][s.r.integers(5)], .8 + .4 * ((X - cx) < 1.2))
                cx += bw + 1
            s.fill((X > x + 2) & (X < x + w - 2) & (Y > y0 + 23) & (Y < y0 + 26), "6a4e38")
    s.ground()
    d = np.hypot((X - 320) / 2.5, Y - 262)
    for r_ in (62, 54, 30):
        s.fill((abs(d - r_) < 1.1) & (Y > HZ), "d088ff", 1.2)
    ang = np.arctan2(Y - 262, (X - 320) / 2.5)
    s.fill((d > 32) & (d < 53) & (np.sin(ang * 12) > .93) & (Y > HZ), "d088ff", 1.0)
    s.light(320, 262, 90, "a050ff", .55, True, "soul")
    for x in (176, 432, -14, 620):
        s.pillar(x, 32)
    for i, (x, y) in enumerate(((232, 44), (404, 34), (246, 96), (398, 100))):
        s.fill(blob(x, y, 9, 6, i, .3), "7a6c94", 1.1)
    s.light(320, 66, 92, "9a88e8", .8)
    s.torch(152, 96, "ffb070", 84, 1.2); s.torch(486, 96, "ffb070", 84, 1.2)
    s.fog("5f5480", .42)
    return s.done("tower", .58, "9a98b0")


def hall():
    """길드 회관: 왼쪽에 벽난로, 가운데에 긴 탁자, 오른쪽에 창"""
    s = Pic("5a4c44", "4f3c2e", 66)
    s.stones(0, 214, 36, 17)
    global HZ
    s.fill(Y >= 214, "5a4230", (.55 + .5 * noise(2, 200, 6)) * np.where(((X - 320) / np.maximum(1, Y - 176) * 40) % 26 < 1, .5, 1) * np.clip((Y - 160) / 130, .5, 1.1))
    for x in range(-10, 660, 128):
        s.fill((X > x) & (X < x + 17) & (Y < 216), "4a3424", .6 + .8 * np.sin(np.clip((X - x) / 17, 0, 1) * 3.1))
    s.fill(Y < 20, "46301f", 1.2 - Y / 40); s.fill(abs(Y - 21) < 2, "0c0806")
    s.fill((X > 40) & (X < 196) & (Y > 92) & (Y < 236), "6a5e58", .8 + .5 * noise(12, 20, 12)); s.fill((X > 28) & (X < 208) & (Y > 84) & (Y < 95), "8a7a6c", 1.1)
    m = (np.hypot((X - 118) / 52, np.minimum(0, Y - 172) / 48) < 1) & (Y < 230)
    s.fill(m, "0c0705")
    s.fill(m & (Y > 204 - 22 * np.abs(np.sin(X / 7)) * np.exp(-((X - 118) / 34) ** 2)), "ffb040", 1.6)
    for x, c in ((284, "6a2a28"), (412, "2f4458"), (540, "6a5a2c")):       # 깃발
        tail = 142 + 12 * np.abs((X - x) / 26)
        s.fill((abs(X - x) < 26) & (Y > 36) & (Y < tail), c, (.65 + .5 * np.sin((X - x) / 5) ** 2) * (1.1 - Y / 400)); s.fill((abs(X - x) < 30) & (abs(Y - 35) < 2), "8a7444")
        s.fill((abs(X - x) + abs(Y - 84) * .8 < 14) & (abs(X - x) + abs(Y - 84) * .8 > 10), "c0a060")
    s.fill((X > 250) & (X < 600) & (Y > 236) & (Y < 246), "7a5636", 1.1 - (Y - 236) / 30); s.fill((X > 250) & (X < 600) & (Y >= 246) & (Y < 252), "3a2616")
    for x in (272, 576):
        s.fill((abs(X - x) < 6) & (Y >= 252) & (Y < 318), "6a4a30", .8)
    for x in (330, 430, 520):
        s.fill((abs(X - x) < 2) & (Y > 222) & (Y < 236), "d8ceb0"); s.light(x, 219, 34, "ffb050", .8)
    s.light(118, 200, 170, "ff8a3a", 1.9, True, "fire")
    return s.done("hall", .3, "8a86a0", .75)


def gate():
    """첫 화면: 산속 문과 다리"""
    s = Pic("4a4654", "3e3a42", 77)
    n = noise(3, 220, 50, oct=5)
    s.fill(Y < H, "39405c", .5 + .8 * (Y / H) + .75 * np.clip(n - .48, 0, 1))
    s.light(498, 52, 90, "b8c8f0", .55, False); s.fill(np.hypot(X - 498, Y - 52) < 13, "d8def0", 1.5)
    for q in range(120):
        x, y = s.r.integers(0, W), s.r.integers(0, 130)
        s.a[y, x] = rgb("c8d0e8") * s.r.uniform(.4, 1.2)
    s.light(320, 130, 170, "ff8a4a", .5, False)
    for q, (c, amp, y0, sd) in enumerate((("2a2d42", 60, 170, 1), ("20222f", 74, 212, 2), ("171720", 60, 262, 3))):
        r = np.random.default_rng(sd)
        ridge = y0 - amp * (np.abs(np.sin(X / 97 + r.uniform(0, 6))) * .7 + np.abs(np.sin(X / 37 + r.uniform(0, 6))) * .3 + noise(sd, 60, 400)[0][None, :] * .4)
        s.fill(Y > ridge, c, 1 + .5 * np.clip(1 - (Y - ridge) / 26, 0, 1))
    s.fill((X > 236) & (X < 404) & (Y > 92 + 5 * ((X // 12) % 2)) & (Y < 300), "3f3b48", .8 + .5 * noise(15, 14, 9))
    for x in (214, 392):
        s.fill((X > x) & (X < x + 34) & (Y > 60 + 6 * ((X // 8) % 2)) & (Y < 306), "4b4654", (.55 + .7 * np.sin((X - x) / 34 * 3.1).clip(0, 1)) * (.8 + .4 * noise(int(x), 9, 9)))
        s.fill((abs(X - x - 17) < 2.4) & (Y > 104) & (Y < 122), "ffb050", 1.5); s.light(x + 17, 112, 26, "ff9a40", .9)
    m = s.arch(278, 84, 168, "150d0b", 300)
    s.fill(m, "ff9a48", .15 + .55 * np.exp(-((X - 320) / 26) ** 2) * (Y - 160) / 140)
    s.light(320, 250, 74, "ff8a3a", 1.5, True, "fire")
    path = np.abs(X - 320 - 26 * np.sin((Y - 296) / 40)) < 26 + (Y - 296) * 1.5
    s.fill((Y > 296), "1c191e", .8 + .4 * noise(17, 60, 8)); s.fill((Y > 296) & path, "4a4038", (.6 + .7 * noise(18, 30, 6)))
    for x in (238, 402):
        s.torch(x, 262, "ff9a42", 60, 1.3)
    s.fog("4a4a68", .5, 250, 60)
    return s.done("gate", .72, "8a90b8", .7)


def run(name):
    return globals()[name]()


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or ["forest", "crypt", "mine", "fort", "tower", "hall", "gate"]
    f = OUT / "lights.json"
    all_ = json.loads(f.read_text()) if f.exists() else {}
    with ProcessPoolExecutor() as pool:
        for name, lights in pool.map(run, names):
            all_[name] = lights
    f.write_text(json.dumps(all_), "utf-8")
    print("배경", ", ".join(names))
