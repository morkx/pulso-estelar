#!/usr/bin/env python3
"""Banco de instrumentos de la música interactiva (estilo iMUSE).

La música no se guarda como audio: el juego toca una partitura (scripts/music_score.gd)
disparando estas muestras cortas a la altura justa. Todo el banco pesa unos pocos cientos de KB.

Uso:  python3 tools/gen_instruments.py
Salida: assets/music/inst/*.wav (mono, 32 kHz)
"""
import os
import subprocess

import numpy as np
from scipy.io import wavfile

import gen_music as g      # sintetizadores (cuerdas, guitarras, batería...)

SR = g.SR
OUT = os.path.join(g.ROOT, "assets", "music", "inst")
g.rng = np.random.default_rng(42)


def mono(x):
    return x.mean(1) if x.ndim == 2 else x


def norm(x, peak=0.9):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def loopable(y, start_s, length_s, xf_s=0.25):
    """Recorta un bucle sin costura: el final se funde con lo que sigue al inicio."""
    a = int(start_s * SR)
    L = int(length_s * SR)
    xf = int(xf_s * SR)
    seg = y[a: a + L + xf].copy()
    out = seg[:L].copy()
    ramp = np.linspace(0, 1, xf)
    out[:xf] = seg[:xf] * ramp + seg[L:L + xf] * (1 - ramp)
    return out


def tt(s):
    return g.tt(s)


def save(name, x):
    """WAV mono 32 kHz sin comprimir: el juego lo reproduce sin decodificar (barato en la web)."""
    tmp = "/tmp/_inst.wav"
    wavfile.write(tmp, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    path = os.path.join(OUT, name + ".wav")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-ac", "1", "-ar", "32000",
                    "-c:a", "pcm_s16le", path], check=True)
    return os.path.getsize(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    bank = {}
    # guitarra limpia y armónico
    bank["pluck"] = norm(g.pluck(57, 2.2, 0.8))
    bank["harm"] = norm(g.pluck(69, 3.0, harmonic=True))
    # cuerdas (bucle) y drone (bucle)
    s = g.strings([57], 6.0, attack=0.01, release=0.01, bright=2600)
    bank["pad"] = norm(loopable(s, 1.0, 3.0))
    t = tt(9.0)
    f = g.hz(38)
    dr = sum(a * (np.sin(2 * np.pi * f * m * t) + 0.3 * g.saw(f * m * 1.002, t))
             for m, a in ((1, 1.0), (1.5, 0.5), (2, 0.35)))
    dr = g.lp(dr, 300) + 0.02 * g.bp(g.rng.standard_normal(len(t)), 300, 1400)
    bank["drone"] = norm(loopable(dr, 1.0, 6.0, 0.6))
    # bajo, guitarras sucias, melodía
    bank["bass"] = norm(g.bass_note(33, 1.0, 1.3, 1.6))
    t = tt(0.9)
    bank["crunch"] = norm(g.power_chord(40, 0.9, 1 / 0.9, 2.4, 2600) * np.exp(-t * 3.5))
    t = tt(3.5)
    bank["crunch_sus"] = norm(g.power_chord(40, 3.5, 1 / 3.5, 2.6, 2600) * np.exp(-t * 0.9))
    t = tt(0.5)
    bank["lead"] = norm(g.lead_tremolo(69, 0.5, 2.0) * np.exp(-t * 3.0))
    # batería
    bank["kick"] = norm(g.kick())
    bank["snare"] = norm(g.snare())
    bank["tom"] = norm(g.tom(90))
    t = tt(0.15)
    bank["hat"] = norm(g.hp(g.rng.standard_normal(len(t)), 7000, 2) * np.exp(-t * 45), 0.7)
    t = tt(0.7)
    bank["ohat"] = norm(g.hp(g.rng.standard_normal(len(t)), 6000, 2) * np.exp(-t * 6), 0.7)
    bank["crash"] = norm(g.crash(3.0))
    # efectos de transición
    t = tt(2.6)
    k = t / 2.6
    riser = g.bp(g.rng.standard_normal(len(t)), 400, 6000) * k ** 2.5
    riser += 0.4 * np.sin(2 * np.pi * np.cumsum(110 * 8 ** k) / SR) * k ** 2
    bank["riser"] = norm(riser * np.clip((2.6 - t) / 0.05, 0, 1))
    bank["swell"] = norm(g.reverse_swell(57, 1.8))
    t = tt(3.0)
    boom = np.sin(2 * np.pi * np.cumsum(30 + 50 * np.exp(-t * 3)) / SR) * np.exp(-t * 1.4)
    boom += g.lp(g.rng.standard_normal(len(t)), 900) * np.exp(-t * 4) * 0.3
    bank["boom"] = norm(boom)

    total = 0
    for name, x in bank.items():
        total += save(name, mono(x))
    print(f"banco OK -> {OUT}  ({len(bank)} instrumentos, {total/1024:.0f} KB)")


if __name__ == "__main__":
    main()
