"""Draws the note card textures in assets/textures.

Every texture is drawn from scratch: grey on black, and repeats without a
seam. The app tints it and lets it fade out along a soft wave (see
shaders/card_edge.frag), so one file serves light, dark and coloured cards of
any shape.

    python -m venv venv && venv/bin/pip install numpy pillow
    venv/bin/python tool/textures/make_textures.py [sheet.png]
"""
import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W = H = 512
OUT = pathlib.Path(__file__).resolve().parents[2] / 'assets' / 'textures'
Y, X = np.mgrid[0:H, 0:W].astype(float)


def noise(seed, scale, octaves=1, gain=0.5, stretch=(1.0, 1.0), angle=0.0):
    """Smooth noise in 0..1 that wraps around at the edges."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(H)[:, None] * H
    fx = np.fft.fftfreq(W)[None, :] * W
    a = math.radians(angle)
    u = (fx * math.cos(a) + fy * math.sin(a)) * stretch[0]
    v = (-fx * math.sin(a) + fy * math.cos(a)) * stretch[1]
    r = np.sqrt(u * u + v * v)
    out = np.zeros((H, W))
    for o in range(octaves):
        f = scale * 2**o
        band = np.exp(-(((r - f) / (0.45 * f + 0.5)) ** 2))
        n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((H, W))) * band).real
        out += n / n.std() * gain**o
    out = (out - out.mean()) / out.std()
    return 1 / (1 + np.exp(-1.6 * out))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def wrapped(a, b, x=None, y=None):
    """Distance to a point, going around the edges."""
    dx = np.abs((X if x is None else x) - a) % W
    dy = np.abs((Y if y is None else y) - b) % H
    return np.hypot(np.minimum(dx, W - dx), np.minimum(dy, H - dy))


def steep(f):
    """Slope per pixel. A whole step is the seam of a field that counts up."""
    gx = np.roll(f, -1, 1) - f
    gy = np.roll(f, -1, 0) - f
    return np.hypot(gx - np.round(gx / 8) * 8, gy - np.round(gy / 8) * 8)


def lines(field, count, width):
    """Contour lines of a height field, evenly thin wherever it is steep."""
    f = field * count
    g = steep(f) + 1e-4
    d = np.abs(f - np.round(f)) / g
    return 1 - smooth(width, width + 1.0, d)


class Shifted:
    def __init__(self, canvas, dx, dy):
        self.c, self.dx, self.dy = canvas, dx, dy

    def line(self, pts, **k):
        self.c.line([(x + self.dx, y + self.dy) for x, y in pts], **k)

    def ellipse(self, b, **k):
        self.c.ellipse([b[0] + self.dx, b[1] + self.dy, b[2] + self.dx, b[3] + self.dy], **k)


def draw(paint, scale=3, blur=0.0):
    big = Image.new('L', (3 * W * scale, 3 * H * scale))
    c = ImageDraw.Draw(big)
    for ox in range(3):
        for oy in range(3):
            paint(Shifted(c, ox * W * scale, oy * H * scale), scale)
    im = big.crop((W * scale, H * scale, 2 * W * scale, 2 * H * scale))
    im = im.resize((W, H), Image.LANCZOS)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(im, float) / 255


def fractured():
    return lines(noise(4, 7), 9, 0.55) * (0.55 + 0.45 * noise(5, 2)) + 0.05


def lace():
    """Veins: the cracks between irregular cells, wandering, some of them
    branching off into nothing."""
    u = X + 34 * (noise(12, 5, 2, 0.35) - 0.5) + 7 * (noise(14, 22) - 0.5)
    v = Y + 34 * (noise(13, 5, 2, 0.35) - 0.5) + 7 * (noise(15, 22) - 0.5)
    out = np.zeros((H, W))
    for seed, step, width, tone in ((16, 150, 1.25, 1.0), (17, 78, 0.5, 0.62), (18, 44, 0.2, 0.36)):
        rng = np.random.default_rng(seed)
        cells = rng.uniform((0, 0), (W, H), (round(W * H / step**2), 2))
        d = np.sort(np.stack([wrapped(a, b, u, v) for a, b in cells]), axis=0)
        gap = d[1] - d[0]
        far = gap / np.maximum(steep(gap), 0.2)
        # Thicker where three veins meet; the finer ones come and go.
        w = width * (0.6 + 1.0 * (1 - smooth(0, step * 0.3, d[2] - d[0])))
        keep = 1.0 if seed == 16 else smooth(0.40, 0.60, noise(seed + 40, 5))
        out = np.maximum(out, (1 - smooth(w, w + 1.2, far)) * tone * keep)
    return out


def bubbles():
    rng = np.random.default_rng(3)
    nx, ny = 9, 10
    cells = [
        ((i + 0.5 * (j % 2)) * W / nx + rng.uniform(-16, 16), j * H / ny + rng.uniform(-15, 15))
        for j in range(ny)
        for i in range(nx)
    ]
    d = np.sort(np.stack([wrapped(a, b) for a, b in cells]), axis=0)
    return smooth(4, 38, d[0]) * (0.45 + 0.55 * smooth(0.35, 0.8, noise(8, 2)))


def satin():
    return 0.25 + 0.75 * noise(21, 60, 2, 0.6, stretch=(0.35, 1.5), angle=-24)


def haze():
    return 0.12 + 0.88 * smooth(0.05, 1.0, noise(33, 2.2, 6, 0.42) * (0.55 + 0.45 * noise(34, 7, 3))) ** 1.1


def grain():
    p = W / 40
    d = np.hypot((X % p) - p / 2, (Y % p) - p / 2)
    size = 1.0 + 1.5 * noise(41, 2)
    return (1 - smooth(size - 0.6, size + 0.6, d)) * (0.35 + 0.65 * noise(42, 3))


def tide():
    wave = Y / H * 32 + 1.9 * np.sin(X / W * 2 * math.pi + 2 * math.sin(1)) + 5.0 * (noise(51, 2) - 0.5)
    return lines(wave, 1, 0.5) * (0.4 + 0.6 * noise(52, 2))


def stars():
    rng = np.random.default_rng(64)
    pts = []
    for _ in range(4000):
        q = rng.uniform((0, 0), (W, H))
        if all(np.hypot(*(np.abs((q - o + 256) % 512 - 256))) > 34 for o in pts):
            pts.append(q)
    sizes = rng.choice([1.1, 1.5, 2.1, 3.2], size=len(pts), p=[0.4, 0.3, 0.2, 0.1])

    def near(q, a):
        return (q - a + 256) % 512 - 256

    def paint(c, s):
        for i, a in enumerate(pts):
            for j in sorted(range(len(pts)), key=lambda k: np.hypot(*near(pts[k], a)))[1:3]:
                if (i * 7 + j) % 3:
                    c.line([tuple(a * s), tuple((a + near(pts[j], a)) * s)], fill=88, width=s)
        for a, r in zip(pts, sizes * s):
            c.ellipse([a[0] * s - r, a[1] * s - r, a[0] * s + r, a[1] * s + r], fill=255)

    return draw(paint)


def arabesque():
    """Eight-pointed stars and crosses, the pattern of so many old doors."""
    p = W // 8

    def paint(c, s):
        for cy in range(0, H + p, p):
            for cx in range(0, W + p, p):
                for r, w in ((p * 0.5, 1.5), (p * 0.34, 1.0)):
                    for turn in (0, 45):
                        q = [
                            ((cx + r * math.cos(math.radians(turn + 45 + k * 90)) * 1.0) * s, (cy + r * math.sin(math.radians(turn + 45 + k * 90))) * s)
                            for k in range(4)
                        ]
                        c.line(q + q[:1], fill=230, width=round(w * s), joint='curve')
                for k in range(8):
                    a = math.radians(22.5 + k * 45)
                    c.line(
                        [((cx + p * 0.31 * math.cos(a)) * s, (cy + p * 0.31 * math.sin(a)) * s), ((cx + p * 0.13 * math.cos(a)) * s, (cy + p * 0.13 * math.sin(a)) * s)],
                        fill=150,
                        width=s,
                    )

    return draw(paint)


def rain():

    def paint(c, s):
        rng = np.random.default_rng(72)
        for _ in range(480):
            x, y, l = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(10, 46)
            c.line([(x * s, y * s), ((x + l * 0.34) * s, (y + l) * s)], fill=int(rng.uniform(70, 255)), width=max(1, round(rng.uniform(0.7, 1.7) * s)))

    return draw(paint)


def rings():
    f = 4.2 * noise(81, 1.7, 2, 0.35) + 0.12 * noise(82, 14, stretch=(0.4, 1.6))
    return lines(f, 5, 0.6) * (0.35 + 0.65 * noise(83, 5))


def hatch():
    tone = noise(91, 2.4)
    out = np.zeros((H, W))
    for k, (lean, limit) in enumerate(((1, 0.32), (-1, 0.60))):
        along = (X + lean * Y) / 8 + 0.35 * (noise(92 + k, 7) - 0.5)
        d = np.abs(along - np.round(along)) * 8 / math.sqrt(2)
        broken = smooth(0.30, 0.42, noise(94 + k, 20, stretch=(0.4, 1.7), angle=-45 * lean))
        out = np.maximum(out, (1 - smooth(0.4, 1.3, d)) * broken * smooth(limit, limit + 0.06, tone))
    return out * (0.6 + 0.4 * noise(97, 4))


def aurora():
    """Drifts sideways in the app, so it has to wrap around."""
    x = X / W * 2 * math.pi
    ribbon = 0.5 + 0.5 * np.sin(3 * x + 1.4 * np.sin(x + 1) + 2.2 * np.sin(2 * x))
    return (0.25 + 0.75 * ribbon**1.6) * (0.55 + 0.45 * noise(95, 6, 3, stretch=(0.5, 3.0)))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    made = [fractured, lace, bubbles, satin, haze, grain, tide, rings, arabesque, hatch, aurora, rain, stars]
    shown = []
    for make in made:
        im = Image.fromarray((np.clip(make(), 0, 1) * 255).astype('uint8'))
        path = OUT / f'{make.__name__}.webp'
        im.convert('RGB').save(path, quality=62, method=6)
        shown.append(im)
        print(make.__name__, path.stat().st_size // 1024, 'KB')
    if len(sys.argv) > 1:
        sheet = Image.new('L', (7 * 262, 2 * 262), 90)
        for i, a in enumerate(shown):
            two = Image.new('L', (1024, 1024))
            for k in range(4):
                two.paste(a, (k % 2 * 512, k // 2 * 512))
            sheet.paste(two.crop((256, 256, 768, 768)).resize((256, 256), Image.LANCZOS), (i % 7 * 262, i // 7 * 262))
        sheet.save(sys.argv[1])


main()
