#!/usr/bin/env python3
"""Genera los sonidos de Gastrópolis por síntesis: música, ambientes y efectos.

Son nuestros (no hay licencias de terceros) y se rehacen igual cada vez (semilla fija).
Necesita numpy y ffmpeg (con libvorbis). Uso, desde la raíz del repositorio:

    python3 tools/sonidos/generar_sonidos.py

Escribe los .ogg en game/audio/sonidos/. Los bucles (música y ambientes) duran un número
exacto de compases o segundos y su final enlaza con el principio, para que no se note el
corte al repetirse.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "game", "audio", "sonidos")
rng = np.random.default_rng(1234)


# --- Utilidades --------------------------------------------------------------------------

def t_axis(seconds):
    return np.arange(int(seconds * SR)) / SR


def env_exp(n, decay):
    """Caída exponencial: `decay` segundos hasta 1/e."""
    return np.exp(-np.arange(n) / SR / decay)


def env_adsr(n, a=0.01, r=0.05):
    e = np.ones(n)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def fft_filter(x, shape):
    """Filtra `x` multiplicando su espectro por shape(frecuencias)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(spec * shape(f), len(x))


def bandpass(x, lo, hi):
    return fft_filter(x, lambda f: ((f >= lo) & (f <= hi)).astype(float))


def lowpass(x, cut, order=2):
    return fft_filter(x, lambda f: 1.0 / (1.0 + (f / cut) ** (2 * order)) ** 0.5)


def highpass(x, cut, order=2):
    return fft_filter(x, lambda f: 1.0 - 1.0 / (1.0 + (f / max(cut, 1)) ** (2 * order)) ** 0.5)


def resonance(x, center, width):
    """Formante: campana alrededor de `center` Hz."""
    return fft_filter(x, lambda f: np.exp(-0.5 * ((f - center) / width) ** 2))


def noise(seconds):
    return rng.standard_normal(int(seconds * SR))


def brown(seconds):
    b = np.cumsum(noise(seconds))
    b -= np.linspace(b[0], b[-1], len(b))  # sin deriva: empieza y acaba en el mismo sitio
    return b / (np.abs(b).max() + 1e-9)


def normalize(x, peak=0.9):
    m = np.abs(x).max()
    return x * (peak / m) if m > 0 else x


def loop_crossfade(x, fade):
    """Hace que `x` enlace consigo mismo: se le quitan `fade` segundos del final, que se
    funden sobre el principio."""
    n = int(fade * SR)
    body = x[:-n].copy()
    tail = x[-n:]
    ramp = np.linspace(0, 1, n)
    body[:n] = body[:n] * ramp + tail * (1 - ramp)
    return body


def add_at(buf, sig, start, wrap=True):
    """Suma `sig` en `buf` desde la muestra `start`; lo que sobra del final vuelve al
    principio (para los bucles)."""
    n = len(buf)
    end = start + len(sig)
    if end <= n:
        buf[start:end] += sig
    else:
        cut = n - start
        buf[start:] += sig[:cut]
        if wrap:
            rest = sig[cut:]
            while len(rest) > 0:
                k = min(len(rest), n)
                buf[:k] += rest[:k]
                rest = rest[k:]


def midi(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def write_ogg(name, x, quality=4, loop=False):
    os.makedirs(OUT, exist_ok=True)
    x = np.clip(x, -1, 1)
    if not loop:
        # Los efectos acaban en silencio (si no, se oye un «clic» al cortar).
        n = min(len(x), int(0.02 * SR))
        x[-n:] *= np.linspace(1, 0, n)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    dest = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis",
                    "-q:a", str(quality), dest], check=True)
    os.remove(path)
    print("%-16s %5.1f s  %4d KB" % (name, len(x) / SR, os.path.getsize(dest) // 1024))


# --- Instrumentos ------------------------------------------------------------------------

def bell(freq, seconds, decay=0.6, partials=((1, 1.0), (2.76, 0.45), (5.4, 0.25), (8.93, 0.1))):
    t = t_axis(seconds)
    x = np.zeros_like(t)
    for ratio, amp in partials:
        x += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / (decay / ratio ** 0.5))
    x *= env_adsr(len(t), 0.002, 0.05)
    return x


def epiano(freq, seconds, vel=1.0):
    """Piano eléctrico suave: seno con un poco de segundo armónico y trémolo."""
    t = t_axis(seconds)
    x = np.sin(2 * np.pi * freq * t) + 0.25 * np.sin(2 * np.pi * 2 * freq * t) * np.exp(-t / 0.3)
    x *= (1 + 0.08 * np.sin(2 * np.pi * 4.5 * t))
    x *= np.exp(-t / 1.4) * env_adsr(len(t), 0.008, 0.25)
    return vel * x


def pad(freq, seconds):
    t = t_axis(seconds)
    x = sum(np.sin(2 * np.pi * freq * d * t + rng.uniform(0, 6)) for d in (0.997, 1.0, 1.004))
    x += 0.3 * sum(np.sin(2 * np.pi * 2 * freq * d * t) for d in (0.998, 1.003))
    return x * env_adsr(len(t), 0.6, 0.8) / 4


def pluck(freq, seconds, bright=0.5):
    """Cuerda pulsada (Karplus-Strong): guitarra o arpa suaves."""
    n = int(seconds * SR)
    period = max(2, int(SR / freq))
    buf = lowpass(rng.uniform(-1, 1, period * 4), 2000 + 5000 * bright)[:period]
    out = np.zeros(n)
    damp = 0.996
    for i in range(n):
        v = buf[i % period]
        out[i] = v
        buf[i % period] = damp * 0.5 * (v + buf[(i + 1) % period])
    return out * env_adsr(n, 0.001, 0.08)


def marimba(freq, seconds):
    t = t_axis(seconds)
    x = np.sin(2 * np.pi * freq * t) * np.exp(-t / 0.35) + 0.3 * np.sin(2 * np.pi * 4 * freq * t) * np.exp(-t / 0.05)
    return x * env_adsr(len(t), 0.002, 0.05)


def bass(freq, seconds):
    t = t_axis(seconds)
    x = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * 2 * freq * t)
    return x * np.exp(-t / 0.6) * env_adsr(len(t), 0.01, 0.06)


def brush(seconds=0.12, level=1.0):
    x = highpass(noise(seconds), 4000) * env_exp(int(seconds * SR), 0.035)
    return level * x / (np.abs(x).max() + 1e-9)


def rim(seconds=0.08):
    t = t_axis(seconds)
    x = np.sin(2 * np.pi * 1700 * t) * np.exp(-t / 0.012) + 0.5 * bandpass(noise(seconds), 2000, 6000) * np.exp(-t / 0.008)
    return x


def kick(seconds=0.25):
    t = t_axis(seconds)
    f = 50 + 70 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)


# --- Música ------------------------------------------------------------------------------

def chord_notes(root, kind):
    shapes = {"maj7": (0, 4, 7, 11), "m7": (0, 3, 7, 10), "7": (0, 4, 7, 10), "m9": (0, 3, 7, 10, 14)}
    return [root + i for i in shapes[kind]]


def music_planning():
    """Planificar: tranquila, piano eléctrico y colchón, 80 por minuto, 16 compases (la
    segunda vuelta, con la melodía una octava más grave, para que no canse)."""
    bpm, bars = 80, 16
    beat = 60 / bpm
    total = int(bars * 4 * beat * SR)
    buf = np.zeros(total)
    prog = [(53, "maj7"), (52, "m7"), (50, "m7"), (48, "maj7")] * 2  # Fa, Mi m, Re m, Do
    melody = [77, 76, 72, None, 74, 72, 69, None, 72, 74, 76, None, 79, 77, 76, 72,
              77, 76, 72, None, 74, 76, 77, None, 76, 74, 72, None, 71, 72, None, None]
    for b in range(bars):
        root, kind = prog[b % len(prog)]
        start = int(b * 4 * beat * SR)
        notes = chord_notes(root, kind)
        for n in notes:
            add_at(buf, 0.10 * pad(midi(n), 4 * beat + 0.8), start)
        add_at(buf, 0.22 * bass(midi(root - 12), 2 * beat), start)
        add_at(buf, 0.16 * bass(midi(root - 5), 2 * beat), start + int(2 * beat * SR))
        # Arpegio de corcheas, suave.
        arp = notes + [notes[1] + 12, notes[2] + 12, notes[1] + 12, notes[0] + 12]
        for i in range(8):
            add_at(buf, 0.07 * epiano(midi(arp[i % len(arp)] + 12), beat * 1.5, 0.8), start + int(i * beat / 2 * SR))
        for j in range(4):
            note = melody[(b * 4 + j) % len(melody)]
            if note is not None:
                add_at(buf, 0.13 * marimba(midi(note - (12 if b >= 8 else 0)), beat * 1.6), start + int(j * beat * SR))
    return normalize(lowpass(buf, 6000), 0.8)


def music_service():
    """Servicio: aire de bossa alegre, guitarra pulsada, bajo, escobillas; 108 por minuto,
    16 compases."""
    bpm, bars = 108, 16
    beat = 60 / bpm
    total = int(bars * 4 * beat * SR)
    buf = np.zeros(total)
    prog = [(48, "maj7"), (45, "7"), (50, "m7"), (43, "7"), (52, "m7"), (45, "7"), (50, "m7"), (43, "7")]
    # Ritmo de bossa en corcheas (1 = acorde).
    comp = [1, 0, 0, 1, 0, 0, 1, 0]
    melody = [(0, 76), (1.5, 74), (2, 72), (3, 69), (4, 72), (5.5, 74), (6, 76), (7, 79)]
    for b in range(bars):
        root, kind = prog[b % len(prog)]
        start = int(b * 4 * beat * SR)
        notes = chord_notes(root, kind)
        for i, hit in enumerate(comp):
            if hit:
                for k, n in enumerate(notes[1:]):
                    add_at(buf, 0.07 * pluck(midi(n + 12), beat * 1.2, 0.4), start + int((i * beat / 2 + k * 0.012) * SR))
        # Bajo: fundamental y quinta, al estilo bossa.
        add_at(buf, 0.30 * bass(midi(root - 12), beat * 1.4), start)
        add_at(buf, 0.24 * bass(midi(root - 5), beat * 0.9), start + int(1.5 * beat * SR))
        add_at(buf, 0.28 * bass(midi(root - 12), beat * 1.4), start + int(2 * beat * SR))
        add_at(buf, 0.24 * bass(midi(root - 5), beat * 0.9), start + int(3.5 * beat * SR))
        for i in range(8):
            add_at(buf, 0.05 * brush(level=1.0 if i % 2 else 0.6), start + int(i * beat / 2 * SR))
        for i in (3, 6):
            add_at(buf, 0.07 * rim(), start + int(i * beat / 2 * SR))
        add_at(buf, 0.10 * kick(), start)
        add_at(buf, 0.08 * kick(), start + int(2 * beat * SR))
        # Melodía en compases alternos, para que respire.
        if b % 2 == 0:
            for pos, note in melody:
                if pos < 4 or b % 4 == 0:
                    add_at(buf, 0.12 * marimba(midi(note + (12 if b >= 8 and pos < 4 else 0) - (12 if pos >= 4 else 0)), beat), start + int(pos * beat * SR))
    return normalize(lowpass(buf, 7000), 0.8)


# --- Ambientes ---------------------------------------------------------------------------

def amb_street():
    """Calle: tráfico lejano, algún coche que pasa y pájaros."""
    secs = 16.0
    x = 0.5 * lowpass(brown(secs + 1), 250)
    t = t_axis(secs + 1)
    for c in (3.0, 10.5):
        car = bandpass(noise(secs + 1), 150, 1800) * np.exp(-0.5 * ((t - c) / 1.2) ** 2)
        x += 0.35 * car / (np.abs(car).max() + 1e-9)
    for _ in range(5):
        start = rng.uniform(0.5, secs - 0.5)
        f0 = rng.uniform(2800, 4200)
        for k in range(int(rng.integers(2, 4))):
            tt = t_axis(0.09)
            chirp = np.sin(2 * np.pi * np.cumsum(f0 + 900 * np.sin(np.pi * tt / 0.09)) / SR) * np.sin(np.pi * tt / 0.09)
            add_at(x, 0.06 * chirp, int((start + k * 0.13) * SR), wrap=False)
    return normalize(loop_crossfade(x, 1.0), 0.7)


def voice_babble(secs):
    """Una voz que habla a lo lejos: sílabas con zumbido y formantes, sin palabras."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(100, 230)
    pitch = f0 * (1 + 0.06 * np.sin(2 * np.pi * rng.uniform(0.2, 0.5) * t + rng.uniform(0, 6)))
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(pitch) / SR)) * 0.5 + 0.3 * noise(secs)
    out = np.zeros(n)
    for center in (rng.uniform(450, 800), rng.uniform(1100, 1900), rng.uniform(2300, 2900)):
        out += resonance(buzz, center, 120)
    # Sílabas: 4-6 por segundo, en frases con pausas.
    env = np.zeros(n)
    pos = rng.uniform(0, 1.0)
    while pos < secs:
        phrase = rng.uniform(1.0, 3.0)
        end = min(secs, pos + phrase)
        while pos < end:
            d = rng.uniform(0.12, 0.24)
            i0, i1 = int(pos * SR), min(n, int((pos + d) * SR))
            if i1 > i0:
                env[i0:i1] += np.sin(np.linspace(0, np.pi, i1 - i0)) * rng.uniform(0.5, 1.0)
            pos += d + rng.uniform(0.0, 0.05)
        pos += rng.uniform(0.6, 2.0)
    return out * env


def amb_dining():
    """Sala: murmullo de varias mesas y algún cubierto o copa."""
    secs = 14.0
    x = np.zeros(int((secs + 1) * SR))
    for _ in range(10):
        x += voice_babble(secs + 1) * rng.uniform(0.5, 1.0)
    x = lowpass(normalize(x), 3500)
    x += 0.08 * lowpass(brown(secs + 1), 400)
    for _ in range(7):
        clink = bell(rng.uniform(2500, 4200), 0.4, 0.12, ((1, 1.0), (2.3, 0.4), (3.9, 0.2)))
        add_at(x, 0.08 * clink, int(rng.uniform(0.2, secs) * SR), wrap=False)
    return normalize(loop_crossfade(x, 1.0), 0.7)


def amb_kitchen():
    """Cocina: chisporroteo de la plancha, campana extractora y algún golpe de sartén."""
    secs = 12.0
    n = int((secs + 1) * SR)
    hiss = highpass(noise(secs + 1), 3000) * 0.15
    crackle = np.zeros(n)
    idx = rng.integers(0, n, 2600)
    crackle[idx] = rng.uniform(-1, 1, len(idx))
    crackle = bandpass(crackle, 1500, 9000)
    hum = 0.2 * lowpass(brown(secs + 1), 180)
    t = np.arange(n) / SR
    hum += 0.04 * np.sin(2 * np.pi * 100 * t)
    x = hiss * (1 + 0.3 * np.sin(2 * np.pi * 0.3 * t)) + 0.6 * crackle / (np.abs(crackle).max() + 1e-9) + hum
    for _ in range(4):
        clank = bell(rng.uniform(600, 1100), 0.5, 0.15, ((1, 1.0), (1.7, 0.6), (2.9, 0.4), (4.1, 0.2)))
        add_at(x, 0.15 * clank, int(rng.uniform(0.5, secs) * SR), wrap=False)
    return normalize(loop_crossfade(x, 1.0), 0.7)


# --- Efectos -----------------------------------------------------------------------------

def sfx_click():
    t = t_axis(0.06)
    f = 1300 * np.exp(-t / 0.02) + 500
    return 0.6 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.012)


def sfx_coin():
    """Caja registradora: clac y campanilla doble."""
    click = 0.4 * bandpass(noise(0.05), 2000, 8000) * env_exp(int(0.05 * SR), 0.008)
    x = np.zeros(int(0.9 * SR))
    add_at(x, click, 0, wrap=False)
    add_at(x, 0.55 * bell(1568, 0.8, 0.35), int(0.03 * SR), wrap=False)
    add_at(x, 0.5 * bell(2093, 0.8, 0.4), int(0.11 * SR), wrap=False)
    return normalize(x, 0.8)


def sfx_door():
    """Campanilla de la puerta: dos toques."""
    x = np.zeros(int(1.4 * SR))
    add_at(x, bell(1320, 1.2, 0.5), 0, wrap=False)
    add_at(x, 0.7 * bell(1480, 1.2, 0.5), int(0.13 * SR), wrap=False)
    return normalize(x, 0.7)


def sfx_dish_ready():
    """Timbre del pase: «¡ding!»."""
    return normalize(bell(2200, 1.0, 0.45, ((1, 1.0), (2.4, 0.3), (4.1, 0.15))), 0.7)


def sfx_crash():
    """Plato que se rompe: golpe y trozos de loza."""
    secs = 0.7
    x = 0.6 * bandpass(noise(secs), 1500, 9000) * env_exp(int(secs * SR), 0.06)
    for _ in range(9):
        shard = bell(rng.uniform(2500, 6000), 0.3, 0.05, ((1, 1.0), (1.6, 0.5), (2.7, 0.3)))
        add_at(x, 0.3 * shard, int(rng.uniform(0, 0.35) * SR), wrap=False)
    return normalize(x, 0.8)


def sfx_place():
    """Mueble colocado: golpe de madera."""
    t = t_axis(0.22)
    f = 160 * np.exp(-t / 0.05) + 90
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.06)
    knock = bandpass(noise(0.22), 800, 3000) * np.exp(-t / 0.01)
    return normalize(body + 0.5 * knock, 0.8)


def sfx_remove():
    """Quitar o derribar: «fium» corto hacia abajo."""
    t = t_axis(0.18)
    f = 700 * np.exp(-t / 0.08) + 200
    return normalize(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / 0.18) ** 2, 0.6)


def sfx_error():
    """No se puede: dos notas suaves que bajan."""
    x = np.zeros(int(0.36 * SR))
    for k, f in enumerate((392, 311)):
        tt = t_axis(0.17)
        tone = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 3 * f * tt)) * env_adsr(len(tt), 0.005, 0.06)
        add_at(x, tone, int(k * 0.17 * SR), wrap=False)
    return normalize(lowpass(x, 2500), 0.6)


def sfx_burn():
    """Plato quemado: chisporroteo que se apaga."""
    secs = 0.9
    x = highpass(noise(secs), 2500) * env_exp(int(secs * SR), 0.3)
    return normalize(x, 0.5)


def main():
    write_ogg("musica_planificar", music_planning(), loop=True)
    write_ogg("musica_servicio", music_service(), loop=True)
    write_ogg("ambiente_calle", amb_street(), 3, loop=True)
    write_ogg("ambiente_sala", amb_dining(), 3, loop=True)
    write_ogg("ambiente_cocina", amb_kitchen(), 3, loop=True)
    write_ogg("clic", sfx_click())
    write_ogg("cobro", sfx_coin())
    write_ogg("puerta", sfx_door())
    write_ogg("plato_listo", sfx_dish_ready())
    write_ogg("plato_roto", sfx_crash())
    write_ogg("colocar", sfx_place())
    write_ogg("quitar", sfx_remove())
    write_ogg("error", sfx_error())
    write_ogg("quemado", sfx_burn())


if __name__ == "__main__":
    main()
