#!/usr/bin/env python3
"""
Genera TODOS los assets provisorios de PULSO ESTELAR:
  - sprites pixel art (paleta Sweetie-16) en assets/sprites/
  - efectos de sonido sintetizados (estéreo, 44.1 kHz) en assets/sfx/

Uso:  python3 tools/gen_assets.py      (desde la raíz del proyecto)
Requiere: numpy, pillow

La idea es que puedas jugar YA y después reemplazar cada archivo por arte
y sonido hecho a mano (Pixelorama / LibreSprite, jsfxr / Audacity) sin tocar código.
"""
import os
import wave
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPR = os.path.join(ROOT, "assets", "sprites")
SFX = os.path.join(ROOT, "assets", "sfx")
os.makedirs(SPR, exist_ok=True)
os.makedirs(SFX, exist_ok=True)

# ----------------------------------------------------------------------------
#  PALETA  (Sweetie 16 de GrafxKid — libre, muy usada en pixel art)
# ----------------------------------------------------------------------------
PAL = {
    "0": "1a1c2c", "1": "5d275d", "2": "b13e53", "3": "ef7d57",
    "4": "ffcd75", "5": "a7f070", "6": "38b764", "7": "257179",
    "8": "29366f", "9": "3b5dc9", "a": "41a6f6", "b": "73eff7",
    "c": "f4f4f4", "d": "94b0c2", "e": "566c86", "f": "333c57",
}


def rgba(ch):
    if ch == "." or ch == " ":
        return (0, 0, 0, 0)
    h = PAL[ch]
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def save_rows(name, rows):
    h = len(rows)
    w = max(len(r) for r in rows)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            img.putpixel((x, y), rgba(ch))
    img.save(os.path.join(SPR, name + ".png"))


def mirror(halves):
    """Recibe la mitad izquierda de cada fila y la espeja (sprites simétricos)."""
    return [h + h[::-1] for h in halves]


# ---------------------------------------------------------------- nave jugador
# (mira hacia ARRIBA; el juego la rota en los niveles horizontales)
PLAYER = mirror([
    "........",
    ".......0",
    "......0c",
    "......0b",
    ".....0db",
    ".....0da",
    "....0eda",
    "...00edc",
    "..0e0edd",
    ".0de0edd",
    "0dde0edd",
    "0de00edd",
    "0e0220ee",
    "00.0340e",
    "....0430",
    ".....00.",
])

# ------------------------------------------------- enemigos (miran hacia ABAJO)
DRONE = mirror([
    "........",
    "...00000",
    "..022222",
    ".0223333",
    ".0233000",
    "023300bc",
    "023300bb",
    "02233000",
    "02223333",
    ".0222222",
    ".0102222",
    "..010.02",
    "..010..0",
    "...010..",
    "...0.0..",
    "........",
])[::-1]  # tentáculos hacia atrás

FIGHTER = mirror([
    "........",
    "...0....",
    "..0d0...",
    "..0d0..0",
    ".0ed0.0e",
    ".0ed00ee",
    "0eedd0e9",
    "0ed99d99",
    "0e9aa9aa",
    ".09aab9b",
    ".0e99d99",
    "..0ed0ee",
    "..0e0.0e",
    "...0...0",
    "........",
    "........",
])

TURRET = mirror([
    "........",
    "..000000",
    ".0feeeee",
    "0feddddd",
    "0edd0000",
    "0ed03333",
    "0ed03444",
    "0ed03440",
    "0ed03444",
    "0ed03333",
    "0edd0000",
    "0feddddd",
    ".0feeeee",
    "..000000",
    "........",
    "........",
])

# ------------------------------------------------------------------ proyectiles
# (miran hacia la DERECHA; el juego los rota según su velocidad)
SHOT = [
    "...aabb.",
    ".9abbccc",
    ".9abbccc",
    "...aabb.",
]
RIPPLE = [
    "bb....",
    ".bb...",
    "..bc..",
    "...cb.",
    "...cc.",
    "...cc.",
    "...cb.",
    "..bc..",
    ".bb...",
    "bb....",
]
LASER = ["a" * 22 + "bb", "b" + "c" * 22 + "c", "a" * 22 + "bb"]
MISSILE = [
    "..eeed..",
    "34eddddc",
    "34eddddc",
    "..eeed..",
]
EBULLET = [
    ".2222.",
    "233332",
    "23cc32",
    "23cc32",
    "233332",
    ".2222.",
]
EBULLET_W = [   # bala neutra: el juego la tiñe con el color de cada facción
    ".0000.",
    "0dccd0",
    "0cccc0",
    "0cccc0",
    "0dccd0",
    ".0000.",
]
OPTION = [
    "..2222..",
    ".234432.",
    "234cc432",
    "23c44432",
    "23444432",
    "23444432",
    ".234432.",
    "..2222..",
]
CAPSULE = [
    "...0000...",
    ".00222200.",
    ".023cc320.",
    "0233c33320",
    "0233333320",
    "0223333220",
    "0222332220",
    ".02222220.",
    ".00222200.",
    "...0000...",
]
GEM = [
    "..b..",
    ".bcb.",
    "bcccb",
    ".bab.",
    "..a..",
]
LIFE = [
    "...c...",
    "..0d0..",
    "..0d0..",
    ".0ddd0.",
    "0ddadd0",
    "0d0.0d0",
    "0.....0",
]

# Matriz de Bayer 4x4 para tramado (dithering) estilo 16 bits
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def blank(w, h):
    return [["." for _ in range(w)] for _ in range(h)]


def outline(grid, col="0"):
    h, w = len(grid), len(grid[0])
    out = [row[:] for row in grid]
    for y in range(h):
        for x in range(w):
            if grid[y][x] != ".":
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and grid[ny][nx] not in (".", col):
                    out[y][x] = col
                    break
    return out


def shaded_ellipse(grid, cx, cy, rx, ry, tones, lobes=0, lobe_amt=0.0):
    """Elipse sombreada con luz arriba-izquierda y tramado Bayer."""
    h, w = len(grid), len(grid[0])
    lx, ly, lz = -0.55, -0.65, 0.52
    for y in range(h):
        for x in range(w):
            nx = (x + 0.5 - cx) / rx
            ny = (y + 0.5 - cy) / ry
            d = nx * nx + ny * ny
            if lobes:
                ang = np.arctan2(ny, nx)
                d *= 1.0 + lobe_amt * np.sin(ang * lobes)
            if d > 1.0:
                continue
            nz = np.sqrt(max(0.0, 1 - min(d, 1.0)))
            light = nx * lx + ny * ly + nz * lz
            if lobes:
                light += 0.25 * np.sin(np.arctan2(ny, nx) * lobes * 2 + d * 6)
            v = np.clip((light + 0.4) / 1.3, 0, 0.999) * len(tones)
            idx = int(v)
            frac = v - idx
            if frac > BAYER[y % 4][x % 4] and idx + 1 < len(tones):
                idx += 1
            grid[y][x] = tones[min(idx, len(tones) - 1)]


def disc(grid, cx, cy, r, col):
    for y in range(len(grid)):
        for x in range(len(grid[0])):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                grid[y][x] = col


def grid_rows(grid):
    return ["".join(r) for r in grid]


def make_carrier():
    g = blank(32, 32)
    shaded_ellipse(g, 6, 16, 5, 7, ["f", "e", "d"])       # cápsulas laterales
    shaded_ellipse(g, 26, 16, 5, 7, ["f", "e", "d"])
    shaded_ellipse(g, 16, 15, 12, 11, ["8", "f", "e", "d", "c"])
    for y in (9, 14, 20):                                   # bandas de blindaje
        for x in range(5, 27):
            if g[y][x] != ".":
                g[y][x] = "f"
    shaded_ellipse(g, 16, 16, 4.5, 4.5, ["1", "2", "3", "4"])  # núcleo rojo
    g[14][14] = "c"
    for x in (9, 23):                                       # cañones
        for y in range(24, 30):
            g[y][x] = "e"
            g[y][x + 1] = "f"
    return grid_rows(outline(g))


def make_boss():
    g = blank(64, 64)
    # tentáculos inferiores
    for i, x0 in enumerate((14, 22, 32, 42, 50)):
        for k in range(14):
            x = int(x0 + np.sin(k * 0.5 + i) * 2)
            y = 44 + k
            if 0 <= y < 64:
                g[y][x] = "1" if k % 3 else "2"
                if k < 9:
                    g[y][x + 1] = "2"
    shaded_ellipse(g, 32, 28, 29, 23, ["0", "1", "1", "2", "2", "3", "4"], lobes=9, lobe_amt=0.08)
    # ojo central
    shaded_ellipse(g, 32, 30, 10, 8, ["e", "d", "c"])
    shaded_ellipse(g, 32, 31, 5.5, 5.5, ["7", "a", "b"])
    disc(g, 32, 31.5, 2.2, "0")
    g[28][30] = "c"
    g[28][31] = "c"
    g[29][30] = "c"
    # venas
    for k in range(18):
        for sx in (-1, 1):
            x = int(32 + sx * (11 + k))
            y = int(30 + np.sin(k * 0.6) * 3 - k * 0.4)
            if 0 <= x < 64 and 0 <= y < 64 and g[y][x] != ".":
                g[y][x] = "1"
    return grid_rows(outline(g))


def make_plate_tile():
    g = [["f" for _ in range(32)] for _ in range(32)]
    for y in range(32):
        for x in range(32):
            if x % 16 == 0 or y % 16 == 0:
                g[y][x] = "8"
            elif x % 16 == 1 or y % 16 == 1:
                g[y][x] = "e"
            elif (x + y) % 7 == 0 and 4 < x % 16 < 12 and 4 < y % 16 < 12:
                g[y][x] = "8"
    for px in (3, 12, 19, 28):
        for py in (3, 12, 19, 28):
            g[py][px] = "d"
    for x in range(20, 29):        # rejilla de ventilación
        for y in (6, 8, 10):
            g[y][x] = "0"
    g[24][6] = "a"                 # lucecitas
    g[24][7] = "b"
    return grid_rows(g)


def build_sprites():
    for name, rows in [
        ("player", PLAYER), ("drone", DRONE), ("fighter", FIGHTER), ("turret", TURRET),
        ("shot", SHOT), ("ripple", RIPPLE), ("laser", LASER), ("missile", MISSILE),
        ("ebullet", EBULLET), ("ebullet_w", EBULLET_W), ("option", OPTION), ("capsule", CAPSULE), ("gem", GEM),
        ("life_icon", LIFE), ("carrier", make_carrier()), ("boss", make_boss()),
        ("tile_plate", make_plate_tile()),
    ]:
        save_rows(name, rows)
    print("sprites OK ->", SPR)


# ============================================================================
#  SONIDO
# ============================================================================
SR = 44100
rng = np.random.default_rng(1985)  # año de Life Force :)


def tt(dur):
    return np.arange(int(SR * dur)) / SR


def lp(x, fc):
    """Filtro pasa-bajos de un polo con frecuencia de corte variable."""
    fc = np.broadcast_to(np.asarray(fc, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * np.clip(fc, 10, SR / 2.2) / SR)
    y = np.empty_like(x)
    s = 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def hp(x, fc):
    return x - lp(x, fc)


def norm(x, peak=1.0):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def sweep_phase(f0, f1, t, dur):
    f = f0 * (f1 / f0) ** (np.clip(t / dur, 0, 1))
    return 2 * np.pi * np.cumsum(f) / SR


def stereo(m):
    return np.stack([m, m], axis=1)


def pad(x, n):
    if len(x) >= n:
        return x[:n]
    shape = (n - len(x),) + x.shape[1:]
    return np.concatenate([x, np.zeros(shape)])


def fade(x, ms=6):
    n = int(SR * ms / 1000)
    env = np.ones(len(x))
    env[-n:] = np.linspace(1, 0, n)
    env[:16] = np.linspace(0, 1, 16)
    return x * (env[:, None] if x.ndim == 2 else env)


def write(name, x, peak=0.89):
    if x.ndim == 1:
        x = stereo(x)
    x = fade(norm(x, peak))
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(SFX, name + ".wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def crackles(dur, density, level, bright=0.6):
    """Chisporroteo tipo fuegos artificiales / leña: el 'ASMR' de las explosiones.
    density(t) = eventos por segundo, level(t) = volumen."""
    n = int(SR * dur)
    out = np.zeros((n, 2))
    t = 0.0
    while True:
        rate = max(density(t), 0.5)
        t += rng.exponential(1.0 / rate)
        if t >= dur:
            break
        i = int(t * SR)
        blen = int(SR * rng.uniform(0.0012, 0.006))
        b = rng.standard_normal(blen) * np.exp(-np.arange(blen) / (blen * 0.22))
        if rng.random() < bright:
            b = np.diff(b, prepend=0.0) * 1.6        # más agudo: "tic"
        amp = (rng.uniform(0.1, 1.0) ** 2) * level(t)
        pan = rng.uniform(-0.95, 0.95)
        gl, gr = np.sqrt((1 - pan) / 2), np.sqrt((1 + pan) / 2)
        e = min(n, i + blen)
        out[i:e, 0] += b[: e - i] * amp * gl
        out[i:e, 1] += b[: e - i] * amp * gr
    return out


def boom(dur, f0, f1, thump_decay, noise_decay, lp0, lp1, drive=1.6, click=0.7):
    """Núcleo de una explosión: golpe sub-grave + ruido filtrado estéreo + transitorio."""
    t = tt(dur)
    sub = np.sin(sweep_phase(f0, f1, t, dur)) * np.exp(-t / thump_decay)
    fc = lp0 * (lp1 / lp0) ** (t / dur)
    chans = []
    for _ in range(2):                                 # ruido decorrelacionado = ancho estéreo
        nz = rng.standard_normal(len(t))
        nz = norm(lp(lp(nz, fc), fc)) * np.exp(-t / noise_decay)
        ck = rng.standard_normal(len(t)) * np.exp(-t / 0.0035) * click
        chans.append(np.tanh((sub * 1.1 + nz * 1.2 + ck) * drive))
    return np.stack(chans, axis=1)


def tone(freq, dur, kind="sine", decay=0.1, duty=0.5):
    t = tt(dur)
    ph = 2 * np.pi * freq * t
    if kind == "sine":
        w = np.sin(ph)
    elif kind == "square":
        w = np.where((freq * t) % 1.0 < duty, 1.0, -1.0) * 0.6
    elif kind == "tri":
        w = 2 * np.abs(2 * ((freq * t) % 1.0) - 1) - 1
    else:
        w = np.sin(ph)
    return w * np.exp(-t / decay)


def seq(notes, step, kind="square", decay=0.12, tail=0.3):
    total = int(SR * (step * len(notes) + tail))
    out = np.zeros(total)
    for i, f in enumerate(notes):
        if f <= 0:
            continue
        s = tone(f, step + tail, kind, decay)
        k = int(i * step * SR)
        out[k:k + len(s)] += s[: total - k]
    return out


def build_sfx():
    # --- disparo: suave y corto para que no canse aunque suene 12 veces por segundo
    t = tt(0.075)
    pew = np.sin(sweep_phase(1500, 420, t, 0.075)) * np.exp(-t / 0.022)
    thup = np.sin(2 * np.pi * 170 * t) * np.exp(-t / 0.015) * 0.5
    clk = hp(rng.standard_normal(len(t)), 3000) * np.exp(-t / 0.002) * 0.4
    write("shoot", pew * 0.7 + thup + clk, 0.6)

    # --- ripple: "fuuup" con modulación
    t = tt(0.14)
    rip = np.sin(sweep_phase(300, 1100, t, 0.14) + 3 * np.sin(2 * np.pi * 40 * t)) * np.exp(-t / 0.05)
    write("ripple", rip, 0.55)

    # --- láser: zumbido brillante
    t = tt(0.16)
    saw = ((sweep_phase(2400, 800, t, 0.16) / (2 * np.pi)) % 1.0) * 2 - 1
    las = lp(saw, 5000) * np.exp(-t / 0.06) * (1 + 0.3 * np.sin(2 * np.pi * 60 * t))
    write("laser", las, 0.5)

    # --- misil: soplido que sube
    t = tt(0.28)
    nz = rng.standard_normal(len(t))
    ms = hp(lp(nz, 900 * (4 ** (t / 0.28))), 400) * np.sin(np.pi * np.clip(t / 0.28, 0, 1)) ** 0.5
    write("missile", ms, 0.45)

    # --- impacto en blindaje: "tink" metálico (2 variantes)
    for v in (1, 2):
        t = tt(0.06)
        f = rng.uniform(0.9, 1.1)
        met = sum(np.sin(2 * np.pi * fr * f * t) * a for fr, a in ((2830, 1), (4170, .6), (5390, .4), (7020, .25)))
        met *= np.exp(-t / 0.011)
        met += hp(rng.standard_normal(len(t)), 4000) * np.exp(-t / 0.0018) * 0.8
        write(f"hit{v}", met, 0.5)

    # --- explosión chica (3 variantes): golpe + chisporroteo corto
    for v in (1, 2, 3):
        dur = 0.6
        b = boom(dur, rng.uniform(150, 190), 42, 0.07, 0.085, 7000, 280, drive=1.8)
        cr = crackles(dur, lambda x: 160 * np.exp(-x / 0.18), lambda x: 0.35 * np.exp(-x / 0.25))
        write(f"explode_small{v}", b + cr, 0.85)

    # --- explosión mediana
    dur = 1.1
    b = boom(dur, 130, 32, 0.16, 0.18, 6000, 180, drive=2.0)
    cr = crackles(dur, lambda x: 220 * np.exp(-x / 0.35), lambda x: 0.4 * np.exp(-x / 0.45))
    write("explode_med", b + cr, 0.9)

    # --- explosión grande: doble golpe + rumble + chisporroteo largo
    dur = 1.8
    n = int(SR * dur)
    b = boom(dur, 90, 26, 0.38, 0.35, 5000, 120, drive=2.2)
    second = boom(1.2, 110, 30, 0.2, 0.22, 4000, 150, drive=1.8) * 0.7
    k = int(0.09 * SR)
    b[k:k + len(second)] += second[: n - k]
    cr = crackles(dur, lambda x: 300 * np.exp(-x / 0.6), lambda x: 0.45 * np.exp(-x / 0.8))
    write("explode_big", b + cr, 0.92)

    # --- explosión de jefe: cadena de golpes + chisporroteo que se apaga lento
    dur = 3.4
    n = int(SR * dur)
    out = np.zeros((n, 2))
    for k_t, amp in ((0.0, 1.0), (0.22, 0.7), (0.47, 0.8), (0.8, 0.6), (1.1, 0.9)):
        bb = boom(2.2, rng.uniform(70, 100), 24, 0.45, 0.4, 4500, 100, drive=2.3) * amp
        k = int(k_t * SR)
        out[k:k + len(bb)] += bb[: n - k]
    t = tt(dur)
    rumble = lp(rng.standard_normal(n), 90) * np.exp(-t / 1.2)
    out += stereo(norm(rumble) * 0.5)
    out += crackles(dur, lambda x: 380 * np.exp(-x / 1.3), lambda x: 0.5 * np.exp(-x / 1.5), bright=0.7)
    write("explode_boss", out, 0.95)

    # --- chisporroteo puro (cola ASMR que suena después de explosiones medianas/grandes)
    for v in (1, 2, 3):
        dur = 1.2
        cr = crackles(dur, lambda x: 260 * np.exp(-x / 0.45) + 20, lambda x: np.exp(-x / 0.55), bright=0.75)
        hiss = np.stack([hp(rng.standard_normal(int(SR * dur)), 6000) for _ in range(2)], 1)
        hiss *= (np.exp(-tt(dur) / 0.3) * 0.05)[:, None]
        write(f"crackle{v}", cr + hiss, 0.7)

    # --- cápsula recogida: arpegio cristalino
    cap = seq([1318.5, 1661.2, 1975.5, 2637.0], 0.045, "sine", 0.09, 0.25)
    cap += seq([1318.5, 1661.2, 1975.5, 2637.0], 0.045, "tri", 0.05, 0.25) * 0.3
    write("capsule", cap, 0.65)

    # --- power-up activado: barrido ascendente + acorde brillante
    t = tt(0.9)
    sw = np.sin(sweep_phase(220, 1760, t, 0.35)) * np.exp(-t / 0.25) * 0.5
    arp = seq([523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0], 0.05, "square", 0.15, 0.6)
    pw = pad(sw, len(arp)) + arp
    pw += pad(seq([2093, 2637, 3136], 0.03, "sine", 0.3, 0.6) * 0.3, len(pw))
    write("powerup", pw, 0.7)

    write("select", tone(880, 0.06, "square", 0.03), 0.4)

    # --- escudo golpeado: "bong" grave metálico
    t = tt(0.5)
    sh = (np.sin(2 * np.pi * 220 * t) + 0.5 * np.sin(2 * np.pi * 331 * t) + 0.3 * np.sin(2 * np.pi * 587 * t))
    sh *= np.exp(-t / 0.12)
    sh += hp(rng.standard_normal(len(t)), 2000) * np.exp(-t / 0.01) * 0.6
    write("shield_hit", sh, 0.7)

    # --- muerte del jugador: caída de tono + explosión grande
    dur = 2.0
    t = tt(dur)
    fall = np.sin(sweep_phase(1200, 60, t, 1.2)) * np.exp(-t / 0.5) * 0.5
    pd = boom(dur, 100, 25, 0.4, 0.4, 5000, 100, drive=2.2)
    pd += stereo(fall)
    pd += crackles(dur, lambda x: 250 * np.exp(-x / 0.7), lambda x: 0.4 * np.exp(-x / 0.9))
    write("player_die", pd, 0.9)

    # --- gema de puntos (se reproduce con tono creciente en cadena)
    t = tt(0.09)
    gm = (np.sin(2 * np.pi * 2093 * t) + 0.4 * np.sin(2 * np.pi * 4186 * t)) * np.exp(-t / 0.03)
    write("gem", gm, 0.45)

    # --- sector despejado: fanfarria chiptune
    mel = [523.3, 0, 659.3, 0, 784.0, 0, 1046.5, 1046.5, 0, 784.0, 1046.5, 1046.5, 1046.5]
    bass = [130.8, 130.8, 164.8, 164.8, 196.0, 196.0, 261.6, 261.6, 196.0, 196.0, 261.6, 261.6, 261.6]
    j = seq(mel, 0.1, "square", 0.18, 0.6) + seq(bass, 0.1, "tri", 0.2, 0.6) * 0.6
    write("stage_clear", j, 0.7)

    # --- alarma de jefe
    t = tt(2.4)
    f = np.where((t * 2.5) % 1.0 < 0.5, 660, 880)
    al = np.where((np.cumsum(f) / SR) % 1.0 < 0.5, 1.0, -1.0) * 0.5
    al = lp(al, 3000) * (0.6 + 0.4 * np.sin(2 * np.pi * 5 * t)) * np.minimum(1, (2.4 - t) * 4)
    write("alarm", al, 0.55)

    # --- salto del vehículo lunar: "buing" ascendente
    t = tt(0.22)
    jp = np.sin(sweep_phase(260, 900, t, 0.22)) * np.exp(-t / 0.09)
    jp += np.sin(sweep_phase(520, 1800, t, 0.22)) * np.exp(-t / 0.05) * 0.3
    write("jump", jp, 0.5)

    # --- aterrizaje: golpe sordo con crujido de grava
    t = tt(0.18)
    ld = np.sin(sweep_phase(140, 50, t, 0.18)) * np.exp(-t / 0.05)
    ld += lp(rng.standard_normal(len(t)), 2500) * np.exp(-t / 0.03) * 0.8
    write("land", ld, 0.55)

    # --- salto a la velocidad de la luz: zumbido que sube + "fuuum" + estampido
    dur = 2.1
    t = tt(dur)
    f = 80 * (40 ** np.clip(t / 1.3, 0, 1))
    hum = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(t / 0.7, 0, 1) * np.exp(-np.clip(t - 1.3, 0, None) / 0.25)
    whoosh = np.stack([hp(lp(rng.standard_normal(len(t)), 600 + 6000 * np.clip(t / 1.3, 0, 1)), 200) for _ in range(2)], 1)
    whoosh *= (np.clip(t / 1.2, 0, 1) ** 2 * np.exp(-np.clip(t - 1.3, 0, None) / 0.35))[:, None]
    boom_part = boom(0.8, 120, 30, 0.2, 0.25, 6000, 200, drive=1.8) * 0.8
    wr = stereo(hum * 0.6) + norm(whoosh) * 0.7
    k = int(1.3 * SR)
    wr[k:k + len(boom_part)] += boom_part[: len(wr) - k]
    write("warp", wr, 0.85)

    print("sfx OK ->", SFX)


if __name__ == "__main__":
    build_sprites()
    build_sfx()
