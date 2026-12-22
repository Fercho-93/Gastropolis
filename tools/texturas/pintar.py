#!/usr/bin/env python3
"""Pinta las texturas del aspecto de cuadro del juego (se repiten sin costuras).

  python3 tools/texturas/pintar.py     (necesita numpy y Pillow)

- pinceladas.png: trazos casi blancos, unos cálidos y otros fríos; multiplican el color de
  cada cosa (ver PaintLook).
- adoquines.png y losas.png: el empedrado de la calle y la acera.
- manchas.png: manchas grandes (R) y pequeñas (G) para variar el verde del prado.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../../game/scenes/world3d/texturas")
N = 512
rng = np.random.default_rng(7)


def noise(freq, octaves=3, n=N):
    """Ruido suave que se repite: suma de ondas de frecuencia entera."""
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    out = np.zeros((n, n))
    for o in range(octaves):
        f = freq * 2 ** o
        for _ in range(14):
            a, b = rng.integers(-f, f + 1, 2)
            out += np.cos(a * x + b * y + rng.uniform(0, 2 * np.pi)) / 2 ** o
    out -= out.min()
    return out / out.max()


def dab(canvas, cx, cy, angle, length, width, color, strength):
    """Un trazo con sus cerdas: más cargado al empezar y deshilachado al final."""
    r = int(length / 2 + width) + 2
    v, u = np.mgrid[-r:r + 1, -r:r + 1]
    along = (u * np.cos(angle) + v * np.sin(angle)) / (length / 2)
    across = (-u * np.sin(angle) + v * np.cos(angle)) / (width / 2)
    across = across + 0.35 * along ** 2 * rng.uniform(-1, 1)
    mask = np.clip((1 - np.abs(across) ** 3) * 3, 0, 1) * np.clip((1 - np.abs(along) ** 4) * 3, 0, 1)
    bristles = 0.72 + 0.28 * np.sin(across * rng.uniform(7, 12) + rng.uniform(0, 6))
    mask = mask * bristles * (0.8 - 0.2 * along) * strength
    ys, xs = (np.arange(-r, r + 1) + int(cy)) % N, (np.arange(-r, r + 1) + int(cx)) % N
    area = canvas[np.ix_(ys, xs)]
    canvas[np.ix_(ys, xs)] = area * (1 - mask[..., None]) + np.array(color) * mask[..., None]


def strokes(canvas, count, length, width, pick, strength=0.75):
    flow = noise(1, 2)
    for _ in range(count):
        cx, cy = rng.uniform(0, N, 2)
        angle = flow[int(cy), int(cx)] * np.pi * 1.6 + rng.normal(0, 0.25)
        dab(canvas, cx, cy, angle, rng.uniform(*length), rng.uniform(*width), pick(int(cx), int(cy)), strength)


def save(name, img):
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)


def brush():
    img = np.full((N, N, 3), 0.93)
    def pick(_x, _y):
        v = np.clip(rng.normal(0.93, 0.045), 0.8, 1.0)
        warm = rng.normal(0, 0.018)
        return [v + warm, v, v - warm * 1.4]
    strokes(img, 2600, (45, 110), (10, 22), pick)
    save("pinceladas.png", img)


def stones(name, side, joint, palette):
    """Piedras irregulares: celdas de Voronói sobre una rejilla movida, con canto y musgo."""
    pts = np.array([[(i + 0.5 + (0.5 if j % 2 else 0) + rng.uniform(-0.2, 0.2)) / side, (j + 0.5 + rng.uniform(-0.2, 0.2)) / side]
                    for j in range(side) for i in range(side)]) % 1.0
    y, x = np.mgrid[0:N, 0:N] / N
    d1, d2, who = np.full((N, N), 9.0), np.full((N, N), 9.0), np.zeros((N, N), int)
    for k, (px, py) in enumerate(pts):
        dx, dy = np.abs(x - px), np.abs(y - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, k, who)
        d1 = np.where(near, d, d1)
    edge = (d2 - d1) * side + (noise(12, 2) - 0.5) * 0.12
    tone = np.array(palette)[rng.integers(0, len(palette), len(pts))] * rng.uniform(0.92, 1.06, (len(pts), 1))
    base = tone[who]
    img = base.copy()
    strokes(img, 2200, (22, 50), (7, 14), lambda cx, cy: base[cy, cx] * rng.uniform(0.92, 1.08), 0.6)
    face = np.clip((edge - joint) / 0.12, 0, 1)[..., None]
    light = np.clip((edge - joint) / 0.4, 0, 1)[..., None]
    moss = np.where(noise(3, 2)[..., None] > 0.55, np.array([0.47, 0.55, 0.36]), np.array([0.52, 0.49, 0.45]))
    save(name, moss * (1 - face) + img * (0.88 + 0.12 * light) * face)


def blotches():
    img = np.stack([noise(2, 3), noise(9, 3), noise(1, 2)], -1)
    save("manchas.png", np.array(Image.fromarray((img * 255).astype(np.uint8)).resize((256, 256), Image.BILINEAR)) / 255.0)


if __name__ == "__main__":
    brush()
    stones("adoquines.png", 14, 0.1, [[0.74, 0.70, 0.66], [0.68, 0.66, 0.66], [0.78, 0.72, 0.64], [0.66, 0.67, 0.70], [0.72, 0.65, 0.60]])
    stones("losas.png", 6, 0.05, [[0.84, 0.80, 0.73], [0.80, 0.77, 0.72], [0.86, 0.81, 0.71], [0.78, 0.76, 0.74]])
    blotches()
