#!/usr/bin/env python3
"""Música de Pulso Estelar: post-rock apocalíptico instrumental, sintetizado por código.

Por facción se generan:
  <f>_level.ogg      pista del sector, en bucle. Intro escasa (drone, guitarra con delay) que solo
                     suena la primera vez; después el bucle vuelve al compás donde entra el bajo.
  <f>_boss_0..3.ogg  tema del jefe en 4 capas de igual duración que el juego reproduce
                     sincronizadas (AudioStreamSynchronized). La capa 0 suena siempre; las demás
                     entran a medida que el jefe pierde vida:
                       0 base:    drone, bajo pulsante, cellos
                       1 tensión: guitarra limpia en trémolo, tambores de guerra
                       2 carga:   guitarras sucias, bombo y caja, violas
                       3 colapso: melodía en trémolo, violines, platillos, guitarras al máximo
Además escribe scripts/music_data.gd (offsets de bucle) y, con --preview, mp3 para escuchar.

Uso:  python3 tools/gen_music.py [facción ...] [--preview]
"""
import os
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")
PREVIEW = os.path.join(os.path.dirname(ROOT), "previews")

# umbrales de las capas del jefe (daño causado 0..1) — los mismos que usa scripts/music.gd
LAYER_AT = [0.0, 0.06, 0.32, 0.64]
LAYER_FADE = 0.10

FACTIONS = {
    "resistencia": dict(
        key=38, bpm=76, seed=7,
        prog=[(0, "m"), (-4, "M"), (3, "M"), (-2, "M")],              # Dm Bb F C
        melody=[
            [(0, 4, 36), (4, 2, 34), (6, 2, 31)],
            [(0, 6, 32), (6, 2, 31)],
            [(0, 4, 34), (4, 4, 31)],
            [(0, 4, 29), (4, 2, 26), (6, 2, 29)],
        ],
        boss_prog=[(0, "m"), (1, "M"), (0, "m"), (-2, "M"), (0, "m"), (1, "M"), (-4, "M"), (-5, "M")],
        boss_melody=[   # Dm Eb Dm C Dm Eb Bb A (frigio + dominante: amenaza)
            [(0, 4, 36), (4, 2, 37), (6, 2, 36)],
            [(0, 6, 34), (6, 2, 32)],
            [(0, 4, 33), (4, 4, 29)],
            [(0, 4, 31), (4, 4, 28)],
            [(0, 4, 36), (4, 2, 38), (6, 2, 39)],
            [(0, 4, 41), (4, 4, 39)],
            [(0, 4, 36), (4, 4, 32)],
            [(0, 4, 35), (4, 4, 31)],
        ],
    ),
}

rng = np.random.default_rng(1)


# ===================================================================== utilidades
def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR * 0.45), "low", fs=SR, output="sos"), x, axis=0)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x, axis=0)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x, axis=0)


def tt(sec):
    return np.arange(int(sec * SR)) / SR


def pan(mono, p):
    a = (p + 1) * np.pi / 4
    return np.stack([mono * np.cos(a), mono * np.sin(a)], 1)


def saw(f, t, phase=0.0):
    return 2.0 * ((f * t + phase) % 1.0) - 1.0


class Track:
    def __init__(self, n, send=0.3):
        self.buf = np.zeros((n, 2))
        self.send = send

    def add(self, sig, start_s, gain=1.0):
        if sig.ndim == 1:
            sig = pan(sig, 0.0)
        i = int(round(start_s * SR))
        if i < 0:
            sig = sig[-i:]
            i = 0
        if i >= len(self.buf):
            return
        j = min(len(self.buf), i + len(sig))
        self.buf[i:j] += sig[: j - i] * gain


def stereo_delay(x, delay_s, fb=0.45, taps=6):
    out = x.copy()
    d = int(delay_s * SR)
    g = 1.0
    for k in range(1, taps + 1):
        g *= fb
        if k * d >= len(x):
            break
        sh = np.zeros_like(x)
        sh[k * d:] = x[: len(x) - k * d]
        sh = lp(sh, 4500 - 400 * k)
        if k % 2 == 1:
            sh = sh[:, ::-1]
        out += sh * g
    return out


def reverb_ir(sec=4.5, bright=5000):
    t = tt(sec)
    ir = rng.standard_normal((len(t), 2)) * np.exp(-t * 6.9 / sec)[:, None]
    ir = lp(ir, bright)
    ir[: int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR))[:, None]
    return ir / np.sqrt(np.sum(ir ** 2) / 2)


# ===================================================================== instrumentos
def pluck(m, dur=3.5, bright=1.0, harmonic=False):
    t = tt(dur)
    f0 = hz(m)
    s = np.zeros_like(t)
    for n in range(1, 14):
        f = f0 * n * (1 + 0.0004 * n * n)
        if f > 9000:
            break
        amp = (1.0 / n ** 1.1) * (bright if n > 3 else 1.0)
        if harmonic:
            amp = 1.0 if n == 1 else 0.08 / n
        s += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t * (0.9 + 0.55 * n))
    s *= np.clip(t / 0.004, 0, 1)
    return s * 0.35


def reverse_swell(m, length=2.4):
    p = pluck(m, 1.5, 0.6)
    ir = reverb_ir(length, 3500)[:, 0]
    w = fftconvolve(p, ir)[: int(length * SR)]
    w = w[::-1] * np.linspace(0, 1, len(w)) ** 1.5
    return w / (np.max(np.abs(w)) + 1e-9) * 0.25


def strings(notes, dur, attack=1.5, release=2.0, bright=2400, vib=5.0):
    t = tt(dur + release)
    s = np.zeros_like(t)
    for m in notes:
        f0 = hz(m)
        for v in range(5):
            det = 1 + (v - 2) * 0.0035
            vibr = 1 + 0.003 * np.sin(2 * np.pi * (vib + v * 0.3) * t + v)
            ph = np.cumsum(f0 * det * vibr) / SR
            s += 2.0 * ((ph + rng.uniform()) % 1.0) - 1.0
    s = hp(lp(s, bright, 2), 90)
    env = np.clip(t / attack, 0, 1) ** 2 * np.clip((dur + release - t) / release, 0, 1)
    return s * env / (5 * len(notes)) * 0.9


def bass_note(m, dur, drive=1.0, decay=0.35):
    t = tt(dur + 0.25)
    f = hz(m)
    s = np.sin(2 * np.pi * f * t) + 0.35 * saw(f, t)
    s = np.tanh(s * drive) / np.tanh(drive)
    s = lp(s, 380 + 120 * drive)
    env = np.clip(t / 0.015, 0, 1) * np.exp(-t * decay) * np.clip((dur + 0.25 - t) / 0.25, 0, 1)
    return s * env * 0.5


def power_chord(m, dur, pick_rate, gain, bright=2600):
    """Guitarra sucia en trémolo. Ganancia moderada: crunch, no fuzz aplastado."""
    t = tt(dur)
    s = np.zeros_like(t)
    for iv, a in ((0, 1.0), (7, 0.7), (12, 0.45)):
        f = hz(m + iv)
        for d in (-0.003, 0.0, 0.003):
            s += a * saw(f * (1 + d), t, rng.uniform())
    s /= 6.5
    ph = (t * pick_rate) % 1.0
    s = s * (0.45 + 0.55 * np.exp(-ph * 7.0))
    s = np.tanh(s * gain) / np.tanh(gain)
    s = lp(hp(s, 120), bright, 4)
    env = np.clip(t / 0.03, 0, 1) * np.clip((dur - t) / 0.05, 0, 1)
    return s * env * 0.5


def tremolo_clean(m, dur, pick_rate):
    """Guitarra limpia rasgueada en trémolo sobre una nota (típico del post-rock)."""
    t = tt(dur)
    f = hz(m)
    s = sum((1 / n ** 1.3) * np.sin(2 * np.pi * f * n * t + n) for n in range(1, 7))
    ph = (t * pick_rate) % 1.0
    s = s * (0.2 + 0.8 * np.exp(-ph * 9.0))
    env = np.clip(t / 0.01, 0, 1) * np.clip((dur - t) / 0.05, 0, 1)
    return s * env * 0.18


def lead_tremolo(m, dur, pick_rate):
    t = tt(dur)
    f = hz(m)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.6, 0, 1)
    ph = np.cumsum(f * vib) / SR
    s = (2 * (ph % 1) - 1) + 0.5 * (2 * ((ph * 2) % 1) - 1)
    s = s * (0.5 + 0.5 * np.exp(-((t * pick_rate) % 1.0) * 5.0))
    s = np.tanh(s * 1.4) / np.tanh(1.4)
    s = lp(hp(s, 300), 3400, 4)
    env = np.clip(t / 0.02, 0, 1) * np.clip((dur - t) / 0.08, 0, 1)
    return s * env * 0.3


def kick():
    t = tt(0.7)
    f = 48 + 90 * np.exp(-t * 30)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5.5)
    s += lp(rng.standard_normal(len(t)), 3000) * np.exp(-t * 80) * 0.15
    return s * 0.75


def snare():
    t = tt(0.6)
    n = bp(rng.standard_normal(len(t)), 900, 7000) * np.exp(-t * 11)
    tone = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 25)
    return (n * 0.6 + tone * 0.5) * 0.7


def tom(f0=88):
    t = tt(1.0)
    f = f0 * (1 + 0.5 * np.exp(-t * 18))
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 4.0)
    s += lp(rng.standard_normal(len(t)), 1500) * np.exp(-t * 30) * 0.2
    return s * 0.7


def crash(dur=3.5):
    t = tt(dur)
    n = lp(hp(rng.standard_normal(len(t)), 3000, 2), 11000, 2)
    metal = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) for f in (3120, 4370, 5230, 6890, 8150))
    s = (n + 0.12 * metal) * np.exp(-t * 1.6) * np.clip(t / 0.008, 0, 1)
    return s * 0.15


# ===================================================================== armado
class Song:
    def __init__(self, F, bars, tail=8.0):
        self.F = F
        self.key = F["key"]
        self.beat = 60.0 / F["bpm"]
        self.bar = self.beat * 4
        self.bars = bars
        self.length = bars * self.bar
        self.N = int((self.length + tail) * SR)

    def bt(self, b, q=0.0):
        return b * self.bar + q * self.beat

    @staticmethod
    def tones(q):
        return [0, 3 if q == "m" else 4, 7]


def mixdown(tracks, gains, ir):
    """Suma pistas con envío a reverb. Sin saturación de bus."""
    n = len(next(iter(tracks.values())).buf)
    dry = np.zeros((n, 2))
    send = np.zeros((n, 2))
    for k, trk in tracks.items():
        g = gains.get(k, 1.0)
        dry += trk.buf * g
        send += trk.buf * g * trk.send
    wet = np.stack([fftconvolve(send[:, c], ir[:, c])[:n] for c in range(2)], 1)
    return dry + wet * 0.4


def wrap_loop(x, song, loop_start_s):
    """Cierra el bucle: la cola (reverb, delays) que pasa del final se suma al punto de vuelta."""
    L = int(round(song.length * SR))
    ls = int(round(loop_start_s * SR))
    out = x[:L].copy()
    tail = x[L:]
    k = min(len(tail), L - ls)
    out[ls: ls + k] += tail[:k]
    return out


def drone_layer(song, total_s, level_curve):
    t = tt(total_s)
    dr = np.zeros_like(t)
    for m, a in ((song.key - 12, 1.0), (song.key - 5, 0.5), (song.key, 0.35)):
        f = hz(m)
        dr += a * (np.sin(2 * np.pi * f * t) + 0.3 * saw(f * 1.002, t))
    dr = lp(dr, 260) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 23.0))
    return pan(dr * level_curve(t) * 0.2, 0)


# ===================================================================== pista del sector
def compose_level(fk):
    F = FACTIONS[fk]
    global rng
    rng = np.random.default_rng(F["seed"])
    S = Song(F, 44)
    bt, key, beat, bar = S.bt, S.key, S.beat, S.bar
    LOOP = 8                                  # el bucle vuelve acá (entra el bajo)
    total = S.N / SR

    def chord(b):
        deg, q = F["prog"][(b // 2) % 4]
        return deg, q, (b // 2) % 4

    tr = {k: Track(S.N, s) for k, s in dict(
        drone=0.5, ambient=0.9, clean=0.6, bass=0.1, strings=0.55, dist=0.3, drums=0.3, fx=0.7).items()}

    tr["drone"].add(drone_layer(S, total, lambda t: np.interp(
        t, [0, 8, bt(8), bt(20), bt(36), bt(42), bt(44)], [0, 0.35, 0.45, 0.65, 0.9, 0.6, 0.45])), 0)

    t = tt(total)
    eerie = np.zeros_like(t)
    for m, d in ((key + 36, 0), (key + 37, 0.7), (key + 43, 1.9)):
        eerie += np.sin(2 * np.pi * hz(m) * t + d) * (0.5 + 0.5 * np.sin(2 * np.pi * t / (11 + d * 3)))
    eerie *= np.interp(t, [0, 6, bt(7), bt(12), bt(40), bt(43), bt(44)], [0, 0.035, 0.04, 0, 0, 0.02, 0])
    tr["ambient"].add(np.stack([eerie, np.roll(eerie, 900)], 1), 0)
    wind = bp(rng.standard_normal(len(t)), 300, 1600) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 13.0))
    wind *= np.interp(t, [0, 5, bt(16), bt(36), bt(44)], [0, 0.04, 0.025, 0.05, 0.03])
    tr["ambient"].add(np.stack([wind, np.roll(wind, 4000)], 1), 0)
    for b in (2, 6):
        n = bp(rng.standard_normal(int(4.0 * SR)), 1200, 3200)
        n *= ((rng.random(len(n)) > 0.985) * 2 + 0.25) * np.sin(np.linspace(0, np.pi, len(n))) * 0.04
        tr["fx"].add(pan(n, rng.uniform(-0.7, 0.7)), bt(b, 1))

    clean = Track(S.N, 0.6)
    for b in range(0, 8):                         # intro: notas sueltas
        deg, q, _ = chord(b)
        if b % 2 == 0 or rng.random() < 0.5:
            m = key + 24 + deg + int(rng.choice(S.tones(q))) + int(rng.choice([0, 12]))
            clean.add(pluck(m, 4.0, 0.6, harmonic=rng.random() < 0.35), bt(b, rng.choice([0, 1.5, 2, 3])))
    for b in (3, 7):
        deg, q, _ = chord(b + 1)
        sw = reverse_swell(key + 24 + deg + 7)
        clean.add(pan(sw, -0.4 if b == 3 else 0.4), bt(b + 1) - len(sw) / SR)
    shape = [0, 2, 4, 2, 5, 4, 2, 1]
    for b in range(8, 44):                        # arpegio hipnótico
        deg, q, _ = chord(b)
        ts = S.tones(q)
        ladder = [key + 12 + deg + x for x in ts] + [key + 24 + deg + x for x in ts]
        step = 1.0 if b < 20 else 0.5
        ns = int(4 / step)
        for k in range(ns):
            clean.add(pan(pluck(ladder[shape[(b * ns + k) % 8]], 2.5, 0.8), 0.25 if k % 2 else -0.25),
                      bt(b, k * step), (0.55 if b < 20 else 0.45) * (1.0 if k % 2 == 0 else 0.8))
    tr["clean"].add(stereo_delay(clean.buf, beat * 0.75, 0.45, 6), 0)

    for b in range(8, 44):
        deg, q, _ = chord(b)
        r = key + deg
        tr["bass"].add(bass_note(r, beat * 2.9), bt(b, 0), 0.9)
        tr["bass"].add(bass_note(r + 12, beat * 0.9), bt(b, 3), 0.65)

    for b in range(20, 44, 2):
        deg, q, ci = chord(b)
        ts = S.tones(q)
        grow = np.interp(b, [20, 36, 42], [0.35, 0.75, 0.55])
        tr["strings"].add(pan(strings([key + deg, key + deg + 7], bar * 2, 1.8, 1.5, 900 + 900 * grow), -0.35),
                          bt(b), grow)
        if b >= 24:
            tr["strings"].add(pan(strings([key + 12 + deg + ts[1], key + 12 + deg + ts[2]], bar * 2, 1.5, 1.5,
                                          1500 + 1200 * grow), 0.35), bt(b), grow * 0.75)
        if b >= 28:
            for q0, d, m in F["melody"][ci]:
                tr["strings"].add(pan(strings([key + m], d * beat, 0.9, 1.2, 2600 + 1400 * grow, 5.5), 0.1),
                                  bt(b, q0), grow * 0.85)

    for b in range(30, 42, 2):                   # guitarra sucia que asoma (reservo el muro para el jefe)
        deg, q, _ = chord(b)
        lvl = np.interp(b, [30, 36, 40], [0.15, 0.4, 0.3])
        pc = power_chord(key + 12 + deg, bar * 2, 2 / beat, 2.0, 2200)
        pc2 = power_chord(key + 12 + deg, bar * 2, 2 / beat, 2.0, 2200)
        tr["dist"].add(np.stack([pc, np.roll(pc2, 300)], 1), bt(b), lvl)

    K = kick()
    for b in range(26, 42):
        lvl = np.interp(b, [26, 36, 41], [0.25, 0.6, 0.45])
        tr["drums"].add(pan(tom(80), -0.2), bt(b, 0), lvl)
        tr["drums"].add(pan(tom(80), -0.2), bt(b, 2), lvl * 0.8)
        if b >= 32:
            tr["drums"].add(pan(K, 0), bt(b, 0), lvl)
            tr["drums"].add(pan(tom(110), 0.3), bt(b, 3.5), lvl * 0.6)
    # compases 42-43: se desarma todo y queda el bajo con el arpegio -> vuelta al compás 8

    mix = mixdown(tr, dict(drone=1.0, clean=0.9, bass=0.9, strings=0.85, dist=0.7, drums=0.75), reverb_ir(5.0, 4200))
    mix = wrap_loop(mix, S, bt(LOOP))
    return mix, bt(LOOP), S


# ===================================================================== tema del jefe (capas)
def compose_boss(fk):
    F = FACTIONS[fk]
    global rng
    rng = np.random.default_rng(F["seed"] + 100)
    S = Song(F, 16)
    bt, key, beat, bar = S.bt, S.key, S.beat, S.bar
    total = S.N / SR
    prog, mel = F["boss_prog"], F["boss_melody"]

    def chord(b):
        i = (b // 2) % len(prog)
        return prog[i][0], prog[i][1], i

    layers = []
    # ---- capa 0: base (drone, bajo pulsante en corcheas, cellos)
    tr = {k: Track(S.N, s) for k, s in dict(drone=0.4, bass=0.08, strings=0.5).items()}
    tr["drone"].add(drone_layer(S, total, lambda t: np.full_like(t, 0.9)), 0)
    for b in range(16):
        deg, q, _ = chord(b)
        r = key + deg
        for k in range(8):
            acc = 1.0 if k in (0, 3, 6) else 0.6
            tr["bass"].add(bass_note(r if k != 7 else r + 12, beat * 0.45, 1.3, 2.0), bt(b, k * 0.5), acc)
        if b % 2 == 0:
            tr["strings"].add(pan(strings([r, r + 7], bar * 2, 0.6, 1.2, 1100), -0.3), bt(b), 0.8)
    layers.append(tr)

    # ---- capa 1: tensión (guitarra limpia en trémolo, tambores de guerra)
    tr = {k: Track(S.N, s) for k, s in dict(clean=0.6, drums=0.35).items()}
    for b in range(0, 16, 2):
        deg, q, ci = chord(b)
        top = key + 24 + deg + S.tones(q)[2]
        tr["clean"].add(pan(tremolo_clean(top, bar * 2, 4 / beat), -0.45), bt(b), 1.0)
        tr["clean"].add(pan(tremolo_clean(top + 5 if q == "m" else top + 4, bar * 2, 4 / beat), 0.45), bt(b), 0.7)
    tr["clean"].buf = stereo_delay(tr["clean"].buf, beat * 0.75, 0.3, 3)
    for b in range(16):
        for q0, f0, g in ((0, 78, 1.0), (1.5, 78, 0.7), (2, 95, 0.8), (3, 78, 0.9), (3.5, 110, 0.6)):
            tr["drums"].add(pan(tom(f0), -0.25 if f0 == 78 else 0.3), bt(b, q0), g * 0.8)
    layers.append(tr)

    # ---- capa 2: carga (guitarras sucias en corcheas, bombo y caja, violas)
    tr = {k: Track(S.N, s) for k, s in dict(dist=0.3, drums=0.3, strings=0.5).items()}
    K, SN = kick(), snare()
    for b in range(0, 16, 2):
        deg, q, ci = chord(b)
        pc = power_chord(key + 12 + deg, bar * 2, 2 / beat, 2.2, 2400)
        pc2 = power_chord(key + 12 + deg, bar * 2, 2 / beat, 2.2, 2400)
        tr["dist"].add(np.stack([pc, np.roll(pc2, 300)], 1), bt(b), 0.55)
        ts = S.tones(q)
        tr["strings"].add(pan(strings([key + 12 + deg + ts[1], key + 12 + deg + ts[2]], bar * 2, 0.8, 1.2, 2200),
                              0.35), bt(b), 0.7)
    for b in range(16):
        for q0 in (0, 2, 2.5):
            tr["drums"].add(pan(K, 0), bt(b, q0), 0.9)
        for q0 in (1, 3):
            tr["drums"].add(pan(SN, 0.05), bt(b, q0), 0.8)
    layers.append(tr)

    # ---- capa 3: colapso (melodía en trémolo, violines, platillos, guitarras en semicorcheas)
    tr = {k: Track(S.N, s) for k, s in dict(lead=0.45, strings=0.5, dist=0.3, drums=0.35).items()}
    for b in range(0, 16, 2):
        deg, q, ci = chord(b)
        for q0, d, m in mel[ci]:
            tr["lead"].add(pan(lead_tremolo(key + m, d * beat, 8 / beat), 0.15), bt(b, q0), 0.7)
            tr["strings"].add(pan(strings([key + m + 12], d * beat, 0.5, 1.0, 4200, 5.8), -0.15), bt(b, q0), 0.55)
        pc = power_chord(key + deg, bar * 2, 4 / beat, 2.8, 2800)
        pc2 = power_chord(key + 24 + deg, bar * 2, 4 / beat, 2.0, 3200)
        w = pc + pc2 * 0.4
        tr["dist"].add(np.stack([w * 0.8, np.roll(w, 500)], 1), bt(b), 0.4)
    for b in range(16):
        if b % 2 == 0:
            tr["drums"].add(pan(crash(3.5), -0.5 if b % 4 else 0.5), bt(b), 0.9)
        for k in range(8):
            if k % 2:
                tr["drums"].add(pan(K, 0), bt(b, k * 0.5), 0.55)
        if b % 4 == 3:
            for k in range(8):
                tr["drums"].add(pan(tom(75 if k % 2 else 100), -0.3 if k % 2 else 0.3), bt(b, k * 0.5), 0.55)
    layers.append(tr)

    ir = reverb_ir(4.0, 4200)
    out = []
    for tr in layers:
        m = mixdown(tr, dict(drone=1.0, bass=0.9, strings=0.85, clean=0.9, dist=0.75, lead=0.75, drums=0.75), ir)
        out.append(wrap_loop(m, S, 0.0))
    return out, S


# ===================================================================== exportar
def layer_gain(intensity, i):
    if i == 0:
        return 1.0
    return float(np.clip((intensity - LAYER_AT[i]) / LAYER_FADE, 0, 1))


def write_audio(path, x, codec_args):
    tmp = "/tmp/_mus.wav"
    wavfile.write(tmp, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp] + codec_args + [path], check=True)


def db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    preview = "--preview" in sys.argv
    fks = args or list(FACTIONS.keys())
    os.makedirs(OUT, exist_ok=True)
    ogg = ["-c:a", "libvorbis", "-q:a", "4"]
    mp3 = ["-c:a", "libmp3lame", "-b:a", "192k"]
    data = {}
    for fk in fks:
        level, loop_s, S = compose_level(fk)
        boss, SB = compose_boss(fk)
        # pico del sector a -3 dB; el jefe con todas las capas a -1 dB
        level *= 10 ** (-3 / 20) / np.max(np.abs(level))
        g = 10 ** (-1 / 20) / np.max(np.abs(sum(boss)))
        boss = [b * g for b in boss]
        print(f"[{fk}] sector {S.length:.1f}s (bucle desde {loop_s:.2f}s)  RMS intro {db(level[:int(loop_s*SR)]):.1f} dB"
              f" / resto {db(level[int(loop_s*SR):]):.1f} dB")
        for i in range(4):
            print(f"   jefe capas 0..{i}: RMS {db(sum(boss[:i+1])):.1f} dB")
        write_audio(os.path.join(OUT, f"{fk}_level.ogg"), level, ogg)
        for i, b in enumerate(boss):
            write_audio(os.path.join(OUT, f"{fk}_boss_{i}.ogg"), b, ogg)
        data[fk] = dict(loop=round(loop_s, 4), bpm=FACTIONS[fk]["bpm"])
        if preview:
            os.makedirs(PREVIEW, exist_ok=True)
            ls = int(loop_s * SR)
            write_audio(os.path.join(PREVIEW, f"{fk}_sector.mp3"),
                        np.concatenate([level, level[ls:ls + 30 * SR]]), mp3)
            # pelea simulada: el daño al jefe sube de 0 a 100 % a lo largo de 3 vueltas del tema
            n = len(boss[0])
            reps = 3
            dmg = np.linspace(-0.05, 1.0, n * reps)
            mix = np.zeros((n * reps, 2))
            for i, b in enumerate(boss):
                gc = np.clip((dmg - LAYER_AT[i]) / LAYER_FADE, 0, 1) if i else np.ones_like(dmg)
                mix += np.tile(b, (reps, 1)) * gc[:, None]
            fade = np.clip((n * reps - np.arange(n * reps)) / (3 * SR), 0, 1)
            write_audio(os.path.join(PREVIEW, f"{fk}_jefe.mp3"), mix * fade[:, None], mp3)
    with open(os.path.join(ROOT, "scripts", "music_data.gd"), "w") as fh:
        fh.write("## Generado por tools/gen_music.py — no editar a mano.\nextends RefCounted\n\n")
        fh.write("const LAYER_AT := %s\nconst LAYER_FADE := %s\n" % (LAYER_AT, LAYER_FADE))
        fh.write("const TRACKS := {\n")
        for fk, d in data.items():
            fh.write(f'\t"{fk}": {{"loop": {d["loop"]}, "bpm": {d["bpm"]}}},\n')
        fh.write("}\n")
    print("música OK ->", OUT)


if __name__ == "__main__":
    main()
