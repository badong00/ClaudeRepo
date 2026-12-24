"""작은 도트 렌더러. 관절로 세운 몸을 입체(캡슐, 타원체, 판)로 놓고, 빛을 계산해 몇 단계 색으로 나눠 찍는다.

좌표: x 오른쪽(앞), y 위, z 화면 쪽. 단위는 완성된 그림의 1픽셀.
"""
import math
import numpy as np
from PIL import Image, ImageDraw

W, H = 128, 100
FOOT = (54, 92)
_X, _Y = np.meshgrid(np.arange(W) - FOOT[0] + .0, FOOT[1] - np.arange(H) + .0)
KEY = np.array([.42, .72, .55]); KEY /= np.linalg.norm(KEY)
HALF = KEY + np.array([0, 0, 1.]); HALF /= np.linalg.norm(HALF)
BAYER = np.tile(np.array([[0, .5], [.75, .25]]), (H // 2, W // 2)) - .375
TORCH = np.array([255, 146, 66.])


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def ramp(h, metal=0.):
    """어두운 쪽은 차갑고 푸르게, 밝은 쪽은 따뜻하게 옮겨 가는 7단계 색"""
    c = rgb(h)
    cold, warm = np.array([26, 20, 44.]), np.array([255, 232, 196.])
    ks = [(.16, .62), (.34, .40), (.56, .20), (.80, .06), (1., 0), (1.16, -.14), (1.3, -.34)]
    out = []
    for k, m in ks:
        v = c * k
        v = v * (1 - m) + cold * m if m > 0 else v * (1 + m * (1 + metal)) + warm * -m * (1 + metal)
        out.append(np.clip(v, 0, 255))
    return np.array(out)


class Mat:
    def __init__(s, color, metal=0., glow=False, rough=0.):
        s.ramp, s.metal, s.glow, s.rough = ramp(color, metal), metal, glow, rough
        s.color = rgb(color)


class Scene:
    def __init__(s):
        s.z = np.full((H, W), -1e9)
        s.n = np.zeros((H, W, 3))
        s.m = np.full((H, W), -1, int)
        s.mats = []
        s.over = Image.new("RGBA", (W, H))   # 휘두른 자국, 불꽃처럼 명암 없이 얹는 것
        s.under = Image.new("RGBA", (W, H))

    def _put(s, mask, z, n, mat):
        mask = mask & (z > s.z)
        if mat not in s.mats:
            s.mats.append(mat)
        s.z = np.where(mask, z, s.z)
        s.m = np.where(mask, s.mats.index(mat), s.m)
        s.n = np.where(mask[..., None], n, s.n)

    def cap(s, a, b, ra, rb, mat):
        """두 점을 잇는, 굵기가 변하는 통"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        L = d[0] ** 2 + d[1] ** 2
        t = np.clip(((_X - a[0]) * d[0] + (_Y - a[1]) * d[1]) / L, 0, 1) if L > 1e-6 else np.zeros((H, W))
        r = ra + (rb - ra) * t
        dx, dy = _X - (a[0] + d[0] * t), _Y - (a[1] + d[1] * t)
        q = r * r - dx * dx - dy * dy
        h = np.sqrt(np.maximum(q, 0))
        rr = np.maximum(r, .01)
        s._put(q > 0, a[2] + d[2] * t + h, np.stack([dx / rr, dy / rr, h / rr], -1), mat)

    def ball(s, c, r, mat, rot=0., cut=None):
        """타원체. rot 도만큼 화면에서 돌린다. cut=(각도, 거리)면 그 바깥을 잘라 낸다."""
        rx, ry, rz = (r, r, r) if np.isscalar(r) else r
        a = math.radians(rot)
        dx, dy = _X - c[0], _Y - c[1]
        u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
        q = 1 - (u / rx) ** 2 - (v / ry) ** 2
        w = np.sqrt(np.maximum(q, 0))
        nu, nv, nw = u / rx / rx, v / ry / ry, w / rz
        n = np.stack([nu * math.cos(a) - nv * math.sin(a), nu * math.sin(a) + nv * math.cos(a), nw], -1)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
        mask = q > 0
        if cut:
            k = math.radians(cut[0])
            mask &= dx * math.cos(k) + dy * math.sin(k) < cut[1]
        s._put(mask, c[2] + w * rz, n, mat)

    def plate(s, pts, mat, n=(0, 0, 1), folds=0., bulge=0.):
        """평평한 판. folds는 천 주름 수, bulge는 가운데가 볼록한 정도."""
        pts = np.asarray(pts, float)
        im = Image.new("1", (W, H))
        ImageDraw.Draw(im).polygon([(round(x + FOOT[0]), round(FOOT[1] - y)) for x, y, _ in pts], fill=1)
        mask = np.array(im)
        A = np.c_[pts[:, :2], np.ones(len(pts))]
        k = np.linalg.lstsq(A, pts[:, 2], rcond=None)[0]
        z = k[0] * _X + k[1] * _Y + k[2]
        nn = np.zeros((H, W, 3)) + np.asarray(n, float)
        if folds or bulge:
            cx, hw = pts[:, 0].mean(), max(1, np.ptp(pts[:, 0]) / 2)
            u = (_X - cx) / hw
            nn[..., 0] += np.sin(u * math.pi * folds + _Y * .10) * .75 * (folds > 0) + u * bulge
        nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
        s._put(mask, z, nn, mat)

    def blade(s, a, b, w, mat, tip=.8, dz=0.):
        """가운데 능선이 있는 칼날"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = (b - a)[:2]
        L = max(1e-3, np.hypot(*d))
        px, py = -d[1] / L * w, d[0] / L * w
        t = a + (b - a) * tip
        for q, nx in ((1, .75), (-1, -.55)):
            s.plate([a, t, b, (t[0] + px * q, t[1] + py * q, t[2]), (a[0] + px * q, a[1] + py * q, a[2])], mat,
                    (px / w * nx, py / w * nx + .15, .8))

    def glow(s, x, y, r, color, a=150):
        """빛 번짐"""
        d = np.hypot(_X - x, _Y - y)
        k = np.clip(1 - d / r, 0, 1)
        k = np.floor(k * 5 + BAYER * .9) / 5
        lay = np.zeros((H, W, 4), np.uint8)
        lay[..., :3] = rgb(color)
        lay[..., 3] = np.clip(k * a, 0, 255)
        s.under.alpha_composite(Image.fromarray(lay))

    def arc(s, cx, cy, r0, r1, a0, a1, color="fff3dc", a=235):
        """무기를 휘두른 자국. a0에서 a1로 갈수록 두껍고 진하다."""
        n = 14
        d = ImageDraw.Draw(s.over)
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            p = []
            for t, r in ((t0, r1), (t1, r1), (t1, r1 - (r1 - r0) * t1), (t0, r1 - (r1 - r0) * t0)):
                g = math.radians(a0 + (a1 - a0) * t)
                p.append((FOOT[0] + cx + math.cos(g) * r, FOOT[1] - cy - math.sin(g) * r))
            c = rgb(color).astype(int)
            d.polygon(p, fill=(*c, int(a * t1 ** 1.6)))

    def spark(s, x, y, w, h, color):
        ImageDraw.Draw(s.over).rectangle((FOOT[0] + x, FOOT[1] - y - h + 1, FOOT[0] + x + w - 1, FOOT[1] - y), fill=(*rgb(color).astype(int), 255))

    def render(s, rim=1.):
        n, m = s.n, s.m
        solid = m >= 0
        solid[[0, -1, -2], :] = False
        solid[:, [0, -1]] = False
        lit = np.clip(n @ KEY, 0, 1)
        val = .20 + .78 * lit + BAYER * .10
        val *= np.clip(.72 + _Y / 90, .72, 1.05)          # 발 쪽은 어둡게
        out = np.zeros((H, W, 3))
        spec = np.clip(n @ HALF, 0, 1) ** 26
        for i, mat in enumerate(s.mats):
            k = m == i
            if mat.glow:
                f = np.clip(n[..., 2], 0, 1)[..., None]
                out = np.where(k[..., None], mat.color * (.75 + .25 * f) + 255 * .45 * f ** 3, out)
                continue
            v = val + mat.metal * (spec * .9 - .06)
            idx = np.clip((v * 6.2).astype(int), 0, 6)
            out = np.where(k[..., None], mat.ramp[idx], out)
        # 뒤에서 비치는 횃불
        r = np.clip(-n[..., 0] * 1.0 + n[..., 1] * .25 - .52, 0, 1) * np.clip(1.15 - n[..., 2], 0, 1) * 2.1 * rim
        r = np.floor(np.clip(r, 0, 1) * 3 + .35) / 3
        out = out + (TORCH - out * .3) * (r * .62)[..., None] * solid[..., None]
        # 앞의 것이 뒤에 드리우는 선
        z = np.where(solid, s.z, -1e9)
        edge = np.zeros((H, W), bool)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            o = np.roll(z, (dy, dx), (0, 1))
            edge |= (o - z > 3.2) & solid
        out = np.where(edge[..., None], out * .42 + np.array([10, 7, 16]), out)
        # 바깥 테두리
        ring = np.zeros((H, W), bool)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            ring |= np.roll(solid, (dy, dx), (0, 1))
        ring &= ~solid
        a = np.where(solid | ring, 255, 0)
        out = np.where(ring[..., None], np.array([12, 9, 16.]), out)
        body = Image.fromarray(np.dstack([np.clip(out, 0, 255), a]).astype(np.uint8), "RGBA")
        im = s.under.copy()
        im.alpha_composite(body)
        im.alpha_composite(s.over)
        return im


def ik(a, b, l1, l2, bend):
    """a에서 b까지 두 마디로 잇는 관절 위치. bend 방향으로 꺾인다."""
    a, b, bend = (np.asarray(v, float) for v in (a, b, bend))
    d = b - a
    L = np.linalg.norm(d)
    if L < 1e-6:
        return a + bend * l1, b
    u = d / L
    if L > (l1 + l2) * .999:
        b = a + u * (l1 + l2) * .999
        L = (l1 + l2) * .999
    x = (l1 * l1 - l2 * l2 + L * L) / (2 * L)
    h = math.sqrt(max(0, l1 * l1 - x * x))
    p = bend - u * (bend @ u)
    k = np.linalg.norm(p)
    p = p / k if k > 1e-6 else np.array([0, 0, 1.])
    return a + u * x + p * h, b


def lerp(a, b, t):
    if isinstance(a, tuple):
        return tuple(lerp(x, y, t) for x, y in zip(a, b))
    return a + (b - a) * t


def keyed(keys, f):
    """{장 번호: 자세} 사이를 부드럽게 잇는다."""
    ks = sorted(keys)
    if f <= ks[0]:
        return dict(keys[ks[0]])
    for a, b in zip(ks, ks[1:]):
        if f <= b:
            t = (f - a) / (b - a)
            t = t * t * (3 - 2 * t)
            return {k: lerp(keys[a][k], keys[b][k], t) for k in keys[a]}
    return dict(keys[ks[-1]])
