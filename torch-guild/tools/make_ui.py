"""아이콘과 결 무늬를 그리고, 글꼴을 게임에 필요한 글자만 남겨 줄인다.

사용: python3 tools/make_ui.py [글꼴 폴더]     (글꼴 폴더를 주면 글꼴도 다시 만든다: fonttools, brotli 필요)
"""
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui"
N, S = 64, 8            # 완성 크기, 확대해서 그리는 배율
K = N * S / 24          # 아이콘 좌표는 24×24
ICONS = {}


def icon(f):
    ICONS[f.__name__.strip("_")] = f
    return f


class P:
    def __init__(s):
        s.im = Image.new("L", (N * S, N * S)); s.d = ImageDraw.Draw(s.im)

    def poly(s, pts, v=255): s.d.polygon([(x * K, y * K) for x, y in pts], v)
    def line(s, pts, w=1.6, v=255):
        s.d.line([(x * K, y * K) for x, y in pts], v, int(w * K), "curve")
        for x, y in (pts[0], pts[-1]): s.dot(x, y, w / 2, v)
    def dot(s, x, y, r, v=255): s.d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], v)
    def ring(s, x, y, r, w=1.5, v=255): s.dot(x, y, r, v); s.dot(x, y, r - w, 0)
    def box(s, a, b, c, d, v=255, r=0.): s.d.rounded_rectangle([a * K, b * K, c * K, d * K], r * K, v)
    def arc(s, x, y, r, a, b, w=1.6): s.d.arc([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], a, b, 255, int(w * K))


def shield(p, x=12, y=12, k=1., v=255):
    pts = [(-7, -8), (0, -9.4), (7, -8), (7, 0)] + [(7 * math.cos(t), 10 * math.sin(t) ** .8) for t in np.linspace(.08, math.pi - .08, 14)] + [(-7, 0)]
    p.poly([(x + a * k, y + b * k) for a, b in pts], v)


def star(p, x, y, R, r, n=5, v=255, a0=-math.pi / 2):
    p.poly([(x + (R if i % 2 == 0 else r) * math.cos(a0 + i * math.pi / n), y + (R if i % 2 == 0 else r) * math.sin(a0 + i * math.pi / n)) for i in range(2 * n)], v)


def flame(p, x, y, k=1., v=255):
    p.poly([(x + a * k, y + b * k) for a, b in ((0, -9), (3.4, -4.6), (3.2, -2), (5, -3.6), (5.8, .8), (4.6, 4.6), (0, 6.6), (-4.6, 4.6), (-5.8, .6), (-4, -3.6), (-1.6, -5.4))], v)


def sword(p, a, b, w=1.9):
    (x0, y0), (x1, y1) = a, b
    L = math.hypot(x1 - x0, y1 - y0); d = ((x1 - x0) / L, (y1 - y0) / L); n = (-d[1], d[0])
    at = lambda t, q=0: (x0 + d[0] * t + n[0] * q, y0 + d[1] * t + n[1] * q)
    p.poly([at(4.6, -w / 2), at(L - 2.4, -w / 2), at(L), at(L - 2.4, w / 2), at(4.6, w / 2)])
    p.line([at(4.2, -2.8), at(4.2, 2.8)], 1.5); p.line([at(.6), at(4)], 1.6); p.dot(*at(.2), 1.3)


@icon
def inbox(p):
    p.box(2.5, 5, 21.5, 19, 255, 1); p.line([(3.4, 6.4), (12, 13.4), (20.6, 6.4)], 1.5, 0); p.dot(12, 14.6, 2.6, 0); p.dot(12, 14.6, 1.7)
@icon
def squad(p):
    shield(p, 12, 12, 1.05); shield(p, 12, 12, .8, 0); star(p, 12, 11.4, 4.6, 2)
@icon
def tactics(p):
    sword(p, (4, 20), (20, 4)); sword(p, (20, 20), (4, 4))
@icon
def training(p):
    p.ring(12, 12, 9.6, 1.7); p.ring(12, 12, 5.8, 1.6); p.dot(12, 12, 2.2); p.line([(12, 12), (20.6, 3.4)], 1.3)
@icon
def dynamics(p):
    for x, y, k in ((6, 10, .8), (18, 10, .8), (12, 8, 1.1)):
        p.dot(x, y, 4.4 * k, 0); p.dot(x, y, 3.2 * k)
        p.poly([(x + 7.4 * k * math.cos(t), y + 12.4 * k - 7.4 * k * math.sin(t)) for t in np.linspace(0, math.pi, 20)], 0)
        p.poly([(x + 6.2 * k * math.cos(t), y + 12 * k - 6.8 * k * math.sin(t)) for t in np.linspace(0, math.pi, 20)])
@icon
def market(p):
    p.box(4, 3, 17, 21, 255, 1)
    for y in (7, 10.4, 13.8): p.line([(7, y), (14, y)], 1.1, 0)
    p.poly([(21.6, 5), (23, 7.4), (14, 18.4), (11.4, 19.6), (12, 16.6)], 0); p.poly([(21.2, 6), (22.2, 7.6), (13.6, 17.6), (12.2, 18.4), (12.6, 16.8)])
@icon
def delve(p):
    p.poly([(9.8, 11), (14.2, 11), (13.2, 22), (10.8, 22)]); p.box(8.6, 10, 15.4, 12.2); flame(p, 12, 6.4, .78); flame(p, 12.2, 8, .34, 0)
@icon
def league(p):
    p.poly([(6.5, 3), (17.5, 3), (17, 9.6), (14.4, 13), (9.6, 13), (7, 9.6)]); p.arc(6.4, 6.6, 3.6, 70, 290, 1.4); p.arc(17.6, 6.6, 3.6, -110, 110, 1.4)
    p.box(11, 12, 13, 18); p.box(7.4, 17.6, 16.6, 21, 255, .6)
@icon
def guild(p):
    for x in (3, 16): p.box(x, 7, x + 5, 21); [p.box(x + q, 5, x + q + 1.2, 8) for q in (0, 1.9, 3.8)]
    p.box(7, 11, 17, 21); [p.box(8.4 + q, 9.4, 9.8 + q, 12) for q in (0, 2.9, 5.8)]
    p.box(10, 15, 14, 21.4, 0); p.dot(12, 15, 2, 0)
@icon
def chronicle(p):
    p.poly([(2, 5), (6, 4), (11.3, 6), (11.3, 20.6), (6, 18.6), (2, 19.6)]); p.poly([(22, 5), (18, 4), (12.7, 6), (12.7, 20.6), (18, 18.6), (22, 19.6)])
    for y in (8.4, 11.4, 14.4): p.line([(4.4, y - .6), (9, y + .8)], .9, 0); p.line([(19.6, y - .6), (15, y + .8)], .9, 0)
@icon
def coin(p):
    p.dot(12, 12, 9.4); p.ring(12, 12, 7.4, 1, 0); p.dot(12, 12, 6.4); p.poly([(12, 7.4), (15.4, 12), (12, 16.6), (8.6, 12)], 0)
@icon
def fame(p):
    for q in (-1, 1):
        for i in range(6):
            t = math.radians(100 - i * 27); x, y = 12 + q * 8 * math.cos(t - .4), 13 + 8 * math.sin(t - .4)
            a = t + (1.2 if q == 1 else 0); p.poly([(x + dx * (1 if q == 1 else -1), y + dy) for dx, dy in ((-1.8, 1.2), (.2, -2.6), (1.9, -.8), (.8, 1.7))])
    star(p, 12, 11, 4.4, 1.9)
@icon
def day(p):
    p.box(5, 2.6, 19, 5); p.box(5, 19, 19, 21.4); p.poly([(6.6, 5), (17.4, 5), (13, 12), (17.4, 19), (6.6, 19), (11, 12)]); p.poly([(8.6, 6.4), (15.4, 6.4), (13.8, 8.6), (10.2, 8.6)], 0); p.poly([(12, 13.4), (14.4, 17.2), (9.6, 17.2)], 0)
@icon
def melee(p): sword(p, (4, 20), (20.6, 3.4), 2.8)
@icon
def tank(p):
    shield(p, 12, 12, 1.05); p.box(11, 3.6, 13, 21, 0); p.box(5, 9.4, 19, 11.4, 0)
@icon
def ranged(p):
    p.arc(5, 12, 11, -62, 62, 1.9); p.line([(10.2, 2.4), (10.2, 21.6)], .7); p.line([(2, 12), (20, 12)], 1.3); p.poly([(18.4, 9), (23, 12), (18.4, 15)])
@icon
def magic(p): flame(p, 12, 13, 1.25); flame(p, 12.4, 16, .56, 0); p.dot(12.4, 17, 1.6)
@icon
def summon(p):
    p.dot(12, 10, 7.6); p.box(8, 14, 16, 20.4, 255, 1); p.dot(9, 10.6, 2.1, 0); p.dot(15, 10.6, 2.1, 0); p.poly([(12, 12.6), (13.2, 15), (10.8, 15)], 0)
    for x in (10, 12, 14): p.line([(x, 17.4), (x, 20)], .7, 0)
@icon
def control(p):
    p.poly([(1.6, 12), (6, 7.4), (12, 5.4), (18, 7.4), (22.4, 12), (18, 16.6), (12, 18.6), (6, 16.6)]); p.dot(12, 12, 4.8, 0); p.dot(12, 12, 2.8)
@icon
def healer(p): p.box(9.4, 3, 14.6, 21, 255, .8); p.box(3, 9.4, 21, 14.6, 255, .8); p.dot(12, 12, 1.7, 0)
@icon
def support(p):
    p.poly([(4, 9), (15, 5), (15, 17), (4, 13)]); p.box(2.4, 9, 5, 13); p.poly([(6, 13.6), (9, 14.6), (10, 20), (7.4, 20)]); p.arc(14, 11, 5.4, -50, 50, 1.5); p.arc(14, 11, 8.6, -46, 46, 1.5)
@icon
def weapon(p): sword(p, (5, 19), (19.6, 4.4), 2.6)
@icon
def armor(p): p.poly([(5, 4), (9, 3), (12, 6), (15, 3), (19, 4), (22, 9), (18.4, 11), (18, 21), (6, 21), (5.6, 11), (2, 9)]); p.line([(12, 8), (12, 20)], .9, 0)
@icon
def trinket(p): p.arc(12, 8, 6, 140, 40, 1.5); p.poly([(12, 10.6), (16, 15), (12, 21.6), (8, 15)]); p.poly([(12, 13), (13.8, 15.2), (12, 18), (10.2, 15.2)], 0)
@icon
def heart(p): p.dot(8, 8.6, 5); p.dot(16, 8.6, 5); p.poly([(3.6, 11), (20.4, 11), (12, 21)]); p.poly([(8, 9), (16, 9), (12, 13)])
@icon
def skull(p): summon(p)
@icon
def lock(p): p.box(5, 10.4, 19, 21, 255, 1.4); p.arc(12, 10, 5, 180, 360, 2); p.dot(12, 15, 1.7, 0); p.box(11.3, 15, 12.7, 18.4, 0)
@icon
def eye(p): control(p)
@icon
def up(p): p.poly([(12, 5), (20, 17), (4, 17)])
@icon
def down(p): p.poly([(12, 19), (20, 7), (4, 7)])
@icon
def next_(p): p.poly([(8, 4), (18, 12), (8, 20)])
@icon
def back(p): p.poly([(16, 4), (6, 12), (16, 20)])
@icon
def fast(p): p.poly([(3, 5), (12, 12), (3, 19)]); p.poly([(12, 5), (21, 12), (12, 19)])
@icon
def camp(p): flame(p, 12, 9, 1.05); flame(p, 12.4, 11.4, .44, 0); p.line([(4, 21), (20, 16.6)], 2); p.line([(20, 21), (4, 16.6)], 2)
@icon
def sound(p): p.poly([(3, 9), (7, 9), (12, 4.6), (12, 19.4), (7, 15), (3, 15)]); p.arc(12, 12, 5, -50, 50, 1.6); p.arc(12, 12, 9, -48, 48, 1.6)
@icon
def mute(p): p.poly([(3, 9), (7, 9), (12, 4.6), (12, 19.4), (7, 15), (3, 15)]); p.line([(15, 9), (21, 15)], 1.7); p.line([(21, 9), (15, 15)], 1.7)
@icon
def check(p): p.line([(4, 13), (10, 19), (20.4, 5.6)], 2.8)
@icon
def cross(p): p.line([(5, 5), (19, 19)], 2.8); p.line([(19, 5), (5, 19)], 2.8)
@icon
def star_(p): star(p, 12, 12.8, 10.6, 4.4)
@icon
def crown(p): p.poly([(3, 7), (8, 12), (12, 4.6), (16, 12), (21, 7), (19, 19), (5, 19)]); p.box(5, 17, 19, 18.2, 0); [p.dot(x, y, 1.5) for x, y in ((3, 6.4), (12, 4), (21, 6.4))]
@icon
def bolt(p): p.poly([(14, 1.6), (4.6, 13.4), (11, 13.4), (9, 22.4), (19.4, 9.6), (12.8, 9.6)])
@icon
def clock(p): p.ring(12, 12, 9.8, 1.8); p.line([(12, 6.4), (12, 12), (16, 14.4)], 1.6)
@icon
def wolf(p): p.poly([(3, 3), (8, 7), (16, 7), (21, 3), (20.4, 12), (14.6, 18), (12, 22), (9.4, 18), (3.6, 12)]); p.poly([(7, 11), (10, 12.6), (7.6, 13.4)], 0); p.poly([(17, 11), (14, 12.6), (16.4, 13.4)], 0)
@icon
def tower(p): [p.box(x, 3, x + 2.6, 7) for x in (6, 10.7, 15.4)]; p.box(6, 5.6, 18, 9); p.box(7.4, 9, 16.6, 19); p.box(5.4, 19, 18.6, 21.6); p.box(10.8, 11.4, 13.2, 15.4, 0)
@icon
def moon(p): p.dot(12, 12, 9.4); p.dot(16, 9.6, 8, 0)
@icon
def anvil(p): p.poly([(2, 6), (21, 6), (21, 9), (15, 12), (15, 15), (18, 17.6), (18, 20), (6, 20), (6, 17.6), (9, 15), (9, 11.6), (5, 10.4)])
@icon
def raven(p): p.poly([(2.6, 8), (7, 5), (11, 6.4), (15, 11), (22, 15), (16, 16), (20, 20), (12.6, 17.6), (8, 16), (6, 11), (5.6, 9)]); p.dot(7.4, 7.8, .8, 0); p.line([(11, 17), (10, 21)], 1)


def seal():
    """밀랍 인장: 색을 입혀 쓴다"""
    n = 256; y, x = np.mgrid[0:n, 0:n] - n / 2 + .5; r, a = np.hypot(x, y), np.arctan2(y, x)
    edge = 104 + 6 * np.sin(a * 5 + 1) + 5 * np.sin(a * 9 + 2) + 3 * np.sin(a * 14)
    h = np.clip((edge - r) / 16, 0, 1) ** .6 - .42 * (r < 74) * np.clip((74 - r) / 5, 0, 1)
    p = P(); flame(p, 12, 12.5, 1.15); flame(p, 12.4, 15, .5, 0)
    m = np.zeros((n, n)); m[74:182, 74:182] = np.asarray(p.im.resize((108, 108), Image.LANCZOS)) / 255.
    h += .4 * np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))) / 255.
    gy, gx = np.gradient(h * 13); nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
    l = np.clip((-gx * .5 - gy * .65 + .57) * nz, 0, 1); v = 60 + 150 * l + 120 * l ** 14
    al = np.clip((edge - r) / 1.6, 0, 1) * 255
    Image.fromarray(np.dstack([np.clip(v, 0, 255)] * 3 + [al]).astype(np.uint8), "RGBA").save(OUT / "seal.png", optimize=True)


def textures():
    r = np.random.default_rng(4); n = 128
    f = np.fft.fft2(r.standard_normal((n, n))); q = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]); q[0, 0] = 1
    g = np.real(np.fft.ifft2(f / q ** .9)); g = (g - g.min()) / np.ptp(g)
    s = np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * np.exp(-(np.fft.fftfreq(n)[None] * 60) ** 2))); s = (s - s.min()) / np.ptp(s)
    v = np.clip(.5 + (g - .5) * .8 + (s - .5) * .5, 0, 1)
    Image.fromarray(np.dstack([np.full((n, n), 255)] * 3 + [v * 255]).astype(np.uint8), "RGBA").save(OUT / "grain.png", optimize=True)
    n = 128; y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1 + 1 / n
    Image.fromarray(np.dstack([np.full((n, n), 255)] * 3 + [np.clip(1 - np.hypot(x, y), 0, 1) ** 1.8 * 255]).astype(np.uint8), "RGBA").save(OUT / "glow.png", optimize=True)
    # 미닫이 손잡이
    k = Image.new("RGBA", (44 * S, 44 * S)); d = ImageDraw.Draw(k)
    for q, c in ((20, (12, 9, 10)), (17.5, (226, 184, 102)), (14, (86, 40, 15)), (6, (255, 210, 130))):
        d.polygon([(22 * S, (22 - q) * S), ((22 + q) * S, 22 * S), (22 * S, (22 + q) * S), ((22 - q) * S, 22 * S)], c + (255,))
    k.resize((44, 44), Image.LANCZOS).save(OUT / "knob.png", optimize=True)
    # 안개: 좌우로 이어지는 띠
    w, h = 512, 128
    f = np.fft.fft2(r.standard_normal((h, w))); q = np.hypot(np.fft.fftfreq(h)[:, None] * 2.4, np.fft.fftfreq(w)[None] * 4); q[0, 0] = 1
    g = np.real(np.fft.ifft2(f / q ** 1.5)); g = (g - g.min()) / np.ptp(g)
    a = np.clip((g - .38) * 2.1, 0, 1) * np.sin(np.linspace(0, math.pi, h))[:, None] ** 1.3
    Image.fromarray(np.dstack([np.full((h, w), 255)] * 3 + [a * 255]).astype(np.uint8), "RGBA").save(OUT / "fog.png", optimize=True)


def fonts(src):
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont
    from fontTools import subset
    from fontTools.ttLib.tables._g_l_y_f import Glyph
    dst = ROOT / "assets" / "fonts"
    ks = "".join(bytes((a, b)).decode("euc-kr") for a in range(0xB0, 0xC9) for b in range(0xA1, 0xFF))
    more = "".join(map(chr, range(0x20, 0x7F))) + "·…–—‘’“”×÷±°①②③④⑤↑↓→←▲▼◆◇★☆●○■□／～％＋－√＜＞「」『』、。\u2060\u200b"
    for name, wght, text in (("body", 500, more + "".join(map(chr, range(0xAC00, 0xD7A4)))), ("title", 750, more + ks)):
        f = instantiateVariableFont(TTFont(next(Path(src).glob("*Hahmlet*.ttf"))), {"wght": wght})
        o = subset.Options(layout_features=["kern", "tnum", "ccmp", "locl", "mark", "mkmk"], name_IDs=["*"], notdef_outline=True, flavor="woff2")
        s = subset.Subsetter(o); s.populate(text=text); s.subset(f)
        # 낱말 안에서 줄이 바뀌지 않게 하는 글자(U+2060)를 너비 0으로 넣는다
        f.setGlyphOrder(f.getGlyphOrder() + ["wj"]); f["glyf"]["wj"] = Glyph(); f["hmtx"]["wj"] = (0, 0)
        for c in f["cmap"].tables:
            if c.isUnicode(): c.cmap[0x2060] = "wj"
        f.flavor = "woff2"; f.save(dst / f"hahmlet-{name}.woff2")
        print(name, (dst / f"hahmlet-{name}.woff2").stat().st_size // 1024, "KB", "U+2060" if 0x2060 in f.getBestCmap() else "U+2060 없음")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, f in ICONS.items():
        p = P(); f(p)
        a = p.im.resize((N, N), Image.LANCZOS)
        im = Image.new("RGBA", (N, N), (255, 255, 255, 0)); im.putalpha(a); im.save(OUT / f"{name}.png", optimize=True)
    seal(); textures()
    if len(sys.argv) > 1:
        fonts(sys.argv[1])
    print(f"아이콘 {len(ICONS)}개")
