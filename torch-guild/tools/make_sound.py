"""효과음과 배경 소리를 계산으로 만든다. 녹음이나 남의 음원은 쓰지 않는다.

사용: python3 tools/make_sound.py      필요: numpy, ffmpeg
"""
import subprocess, wave
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"
SR = 32000
R = np.random.default_rng(9)


def T(sec): return np.arange(int(sec * SR)) / SR
def env(t, a, d): return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / d)
def noise(t): return R.uniform(-1, 1, len(t))


def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / np.sqrt(1 + (q / hi) ** 6) * (1 / np.sqrt(1 + (lo / np.maximum(q, 1e-3)) ** 6) if lo else 1)
    return np.fft.irfft(f, len(x))


def sweep(t, a, b, k): return np.sin(2 * np.pi * np.cumsum(b + (a - b) * np.exp(-t / k)) / SR)


def bell(t, f, d, parts=((1, 1), (2.0, .6), (2.76, .5), (3.76, .3), (5.4, .22), (8.9, .1))):
    return sum(k * np.sin(2 * np.pi * f * m * t + m) * np.exp(-t / d * m ** .6) for m, k in parts)


def pluck(t, f, d=1.4):
    return sum(np.sin(2 * np.pi * f * n * t * (1 + .0002 * n * n)) * np.exp(-t * (1 + .55 * n) / d) / n ** 1.25 for n in range(1, 11)) * np.minimum(1, t / .003)


def room(x, wet=.25, d=.5, tail=.5, seed=2):
    """돌방의 울림"""
    n = int(tail * SR); r = np.random.default_rng(seed)
    ir = r.standard_normal(n) * np.exp(-np.arange(n) / SR / d * 4); ir = band(ir, 120, 3200); ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(n)]); m = len(y) + n
    return y + wet * np.fft.irfft(np.fft.rfft(y, m) * np.fft.rfft(ir, m), m)[:len(y)]


def click():
    t = T(.09); return .7 * sweep(t, 300, 130, .012) * env(t, .001, .018) + .35 * band(noise(t), 900, 4200) * env(t, .0005, .006)
def hover():
    t = T(.05); return .3 * band(noise(t), 1200, 3600) * env(t, .004, .008)
def tab():
    t = T(.2); return room(.5 * band(noise(t), 500, 2600) * env(t, .02, .035) + .4 * sweep(t, 170, 90, .02) * env(t, .002, .035), .15, .3, .2)
def paper():
    t = T(.34); return .5 * band(noise(t), 1500, 7000) * (env(t, .03, .06) + .7 * env(np.maximum(0, t - .13), .03, .07) * (t > .13)) * (.6 + .4 * np.sin(t * 190))
def hit():
    t = T(.28); return .9 * sweep(t, 210, 62, .025) * env(t, .001, .06) + .55 * band(noise(t), 300, 2600) * env(t, .001, .022)
def crit():
    t = T(.6); return room(1.1 * sweep(t, 240, 42, .04) * env(t, .001, .13) + .7 * band(noise(t), 200, 3200) * env(t, .001, .04) + .25 * bell(t, 1130, .16), .3, .5, .4)
def clang():
    t = T(.4); return .35 * bell(t, 860, .11, ((1, 1), (1.51, .8), (2.33, .7), (3.9, .5), (5.2, .4))) + .4 * band(noise(t), 1500, 6000) * env(t, .001, .012)
def shot():
    t = T(.22); return .5 * band(noise(t), 700, 5000) * env(t, .006, .035) + .5 * pluck(t, 146, .12)
def cast():
    t = T(.5); return room(.5 * band(noise(t), 300, 2200) * np.sin(np.pi * np.clip(t / .4, 0, 1)) ** 2 + .3 * sweep(t, 180, 520, -.0 or .2) * env(t, .12, .1), .3, .5, .4)
def skill():
    t = T(1.0); return room(.8 * sweep(t, 130, 44, .09) * env(t, .004, .26) + .45 * band(noise(t), 160, 1700) * env(t, .02, .14) + .22 * bell(t, 294, .5), .4, .8, .7)
def heal():
    t = T(.9); return room(sum(.22 * bell(np.maximum(0, t - i * .07), f, .5, ((1, 1), (2, .3), (3, .1))) * (t >= i * .07) for i, f in enumerate((392, 523, 659))), .4, .8, .6)
def shield():
    t = T(.6); return room(.4 * bell(t, 330, .3) + .4 * band(noise(t), 300, 1500) * env(t, .01, .05), .3, .5, .4)
def die():
    t = T(.9); return room(.9 * sweep(t, 120, 38, .08) * env(t, .003, .18) + .6 * band(noise(t), 60, 700) * env(np.maximum(0, t - .16), .004, .11) * (t > .16), .3, .6, .5)
def toll():
    t = T(3.4); return room(.5 * bell(t, 98, 1.5) + .25 * bell(t, 196.7, .9), .4, 1.2, .8)
def coin():
    t = T(.5); return sum(.24 * bell(np.maximum(0, t - i * .055), f, .09, ((1, 1), (2.7, .7), (4.1, .5))) * (t >= i * .055) for i, f in enumerate((2100, 2640, 2350, 2900)))
def stamp():
    t = T(.7); return room(1.1 * sweep(t, 150, 48, .03) * env(t, .001, .1) + .5 * band(noise(t), 100, 900) * env(t, .002, .05), .3, .5, .4)
def door():
    t = T(1.7); g = band(noise(t), 40, 320) * (np.clip(t / .15, 0, 1) * (t < 1.05)) * (.7 + .3 * np.sin(t * 63))
    b = np.maximum(0, t - 1.05); return room(.55 * g + 1.2 * sweep(b, 110, 34, .06) * env(b, .001, .22) * (t > 1.05) + .4 * band(noise(t), 100, 900) * env(b, .001, .06) * (t > 1.05), .35, .9, .6)
def boss():
    t = T(2.2); f = 58 * (1 + .012 * np.sin(2 * np.pi * 5 * t)); saw = 2 * ((np.cumsum(f * np.ones_like(t)) / SR) % 1) - 1; saw2 = 2 * ((np.cumsum(f * 1.498 * np.ones_like(t)) / SR) % 1) - 1
    return room(.55 * band(saw + .6 * saw2, 40, 620) * np.minimum(1, t / .2) * np.exp(-np.maximum(0, t - .9) / .5) + .8 * sweep(t, 90, 36, .1) * env(t, .002, .4), .4, 1, .8)
def win():
    t = T(2.8); y = np.zeros_like(t)
    for i, f in enumerate((147, 220, 294, 370, 440)):
        s = np.maximum(0, t - i * .13); y += .2 * bell(s, f, 1.0) * (t >= i * .13) + .16 * pluck(s, f, 1.6) * (t >= i * .13)
    return room(y + .6 * sweep(t, 110, 49, .05) * env(t, .002, .3), .4, 1, .8)
def lose():
    t = T(3.0); return room(.42 * bell(t, 73.4, 1.4) + .3 * bell(np.maximum(0, t - .55), 69.3, 1.3) * (t > .55) + .4 * band(noise(t), 40, 240) * env(t, .3, .8), .45, 1.2, .8)


def loop(x, n):
    """끝을 앞에 겹쳐 이음매를 없앤다"""
    y = x[:n].copy(); e = x[n:2 * n]; y[:len(e)] += e
    return y


def place(buf, x, at, k=1.):
    i = int(at * SR); e = min(len(buf), i + len(x)); buf[i:e] += k * x[:e - i]


def music_hall():
    """길드: 낮게 깔린 현과 드문 류트, 장작 타는 소리"""
    beat = 60 / 54; n = int(32 * beat * SR); buf = np.zeros(n + SR * 7)
    chords = [(73.4, 110, 146.8, 174.6), (58.3, 116.5, 146.8, 174.6), (65.4, 98, 130.8, 155.6), (55, 110, 138.6, 164.8)] * 2
    t = T(4 * beat + 2.4)
    for c, ch in enumerate(chords):
        pad = sum(np.sin(2 * np.pi * f * (1 + d) * t + R.uniform(0, 6)) / (1 + .5 * i) for i, f in enumerate(ch) for d in (-.0022, .0016, .003))
        place(buf, band(pad, 30, 700) * np.minimum(1, t / 1.6) * np.minimum(1, (t[-1] - t) / 2.2), c * 4 * beat, .034)
    tune = [(0, 293.7), (1.5, 349.2), (2, 440), (3.5, 392), (5, 349.2), (6, 293.7), (8, 261.6), (9.5, 311.1), (10, 392), (12, 277.2), (13.5, 329.6), (14, 440), (16, 293.7), (17, 440), (18, 523.3), (19.5, 466.2), (20, 440), (22, 349.2), (24, 311.1), (25.5, 392), (26, 523.3), (28, 440), (30, 329.6), (31, 277.2)]
    for b, f in tune: place(buf, room(pluck(T(2.4), f, 1.7), .5, 1.2, .9), b * beat + .02, .062)
    for c, ch in enumerate(chords): place(buf, pluck(T(3), ch[0] * 2, 2.2), c * 4 * beat, .075)
    fire = band(noise(buf), 60, 420) * .02
    for _ in range(150): place(fire, band(noise(T(.03)), 1200, 6000) * env(T(.03), .0005, .004), R.uniform(0, len(fire) / SR - .1), R.uniform(.02, .11))
    return loop(buf + fire, n)


def music_battle():
    """전투: 북과 낮은 현의 반복"""
    beat = 60 / 96; n = int(32 * beat * SR); buf = np.zeros(n + SR * 4)
    td = T(.9); drum = room(1.1 * sweep(td, 120, 43, .05) * env(td, .002, .17) + .25 * band(noise(td), 80, 700) * env(td, .001, .04), .35, .7, .5)
    tk = T(.25); tick = .5 * band(noise(tk), 900, 3600) * env(tk, .001, .03) + .4 * sweep(tk, 260, 140, .02) * env(tk, .001, .05)
    for b in range(8):
        for q, k in ((0, 1.), (1.5, .55), (2, .8), (3.25, .45), (3.5, .6)): place(buf, drum, (b * 4 + q) * beat, .34 * k)
        for q in (1, 2.5, 3): place(buf, tick, (b * 4 + q) * beat, .11)
    line = [73.4, 73.4, 87.3, 73.4, 73.4, 98, 87.3, 69.3]
    tb = T(beat * .46)
    for b in range(64):
        f = line[(b // 8) % 8] * (2 if b % 8 in (3, 6) else 1); saw = sum(2 * ((f * d * tb) % 1) - 1 for d in (1, 1.004))
        place(buf, band(saw, 40, 520) * env(tb, .006, .13), b * beat / 2, .07)
    tp = T(8 * beat + 1)
    for c, ch in enumerate(((146.8, 174.6, 220), (116.5, 174.6, 233.1), (130.8, 155.6, 196), (138.6, 164.8, 220))):
        pad = sum(np.sin(2 * np.pi * f * d * tp) for f in ch for d in (.997, 1.002)); place(buf, pad * np.minimum(1, tp / 1.8) * np.minimum(1, (tp[-1] - tp) / 1.4), c * 8 * beat, .022)
    return loop(buf, n)


def save(name, x, music=False):
    x = x / max(1e-6, np.abs(x).max()) * (.72 if music else .86)
    if not music: x[-400:] *= np.linspace(1, 0, 400)
    w = OUT / f"{name}.wav"
    with wave.open(str(w), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(w), "-c:a", "libvorbis", "-q:a", "2.5", str(OUT / f"{name}.ogg")], check=True)
    w.unlink()


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    names = "click hover tab paper hit crit clang shot cast skill heal shield die toll coin stamp door boss win lose".split()
    todo = [(n, globals()[n]()) for n in names] + [("music_hall", music_hall()), ("music_battle", music_battle())]
    with ThreadPoolExecutor() as pool:
        list(pool.map(lambda a: save(a[0], a[1], a[0].startswith("music")), todo))
    print(f"소리 {len(todo)}개, {sum(p.stat().st_size for p in OUT.glob('*.ogg')) // 1024}KB")
