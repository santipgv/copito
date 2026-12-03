"""Sonidos de Copito, sintetizados desde cero (sin muestras de terceros)."""
import numpy as np, wave, subprocess, os, sys

SR = 44100
OUT = next((a for a in sys.argv[1:] if not a.startswith("--")), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t_(d): return np.arange(int(SR * d)) / SR

def lowpass(x, cut):
    # filtro de un polo, ida y vuelta (sin desfase)
    a = np.exp(-2 * np.pi * cut / SR)
    y = np.zeros_like(x); acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc; y[i] = acc
    acc = 0.0
    for i in range(len(x) - 1, -1, -1):
        acc = (1 - a) * y[i] + a * acc; y[i] = acc
    return y

def highpass(x, cut): return x - lowpass(x, cut)

def bandpass(x, lo, hi): return highpass(lowpass(x, hi), lo)

def bell(f, d, decay=6.0, partials=((1, 1), (2.32, 0.5), (4.25, 0.3), (6.63, 0.18)), amp=1.0):
    t = t_(d)
    y = np.zeros_like(t)
    for m, a in partials:
        y += a * np.sin(2 * np.pi * f * m * t + rng.uniform(0, 6)) * np.exp(-t * decay * (0.7 + m * 0.3))
    y[: int(SR * 0.002)] *= np.linspace(0, 1, int(SR * 0.002))
    return amp * y

def place(buf, snd, at):
    i = int(at * SR)
    n = min(len(snd), len(buf) - i)
    if n > 0: buf[i:i + n] += snd[:n]

def fade(x, fin=0.01, fout=0.05):
    n1, n2 = int(SR * fin), int(SR * fout)
    if n1: x[:n1] *= np.linspace(0, 1, n1)
    if n2: x[-n2:] *= np.linspace(1, 0, n2)
    return x

def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1
    return x / m * peak

def save(name, x, loop=False):
    x = norm(x)
    if loop:  # cruce suave entre el final y el principio para que el bucle no se note
        n = int(SR * 0.08)
        x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n)
        x = x[:-n]
    wav = f"{OUT}/{name}.wav"
    with wave.open(wav, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "aac", "-b:a", "96k", f"{OUT}/{name}.m4a"], check=True)
    os.remove(wav)

# --- Cascabeles del trineo (bucle de 4 s, al ritmo del galope)
def sleigh_bells():
    d = 4.0
    buf = np.zeros(int(SR * d))
    beat = 0.5
    for k in range(int(d / beat)):
        t0 = k * beat
        for j, off in enumerate((0, 0.07, 0.14, 0.26)):
            for _ in range(3):
                f = rng.uniform(2300, 4600)
                b = bell(f, 0.5, decay=rng.uniform(9, 14), amp=rng.uniform(0.3, 0.6) * (1 if j < 3 else 0.6))
                place(buf, b, t0 + off + rng.uniform(0, 0.012))
        # chasquido metálico del cascabel
        click = highpass(rng.standard_normal(int(SR * 0.03)), 3000) * np.exp(-t_(0.03) * 90) * 0.25
        place(buf, click, t0)
    return buf

# --- Cencerros de camello (bucle de 3,4 s: un paso cada 0,85 s)
def camel_bells():
    d = 3.4
    buf = np.zeros(int(SR * d))
    for k in range(4):
        f = [520, 660, 590, 700][k]
        b = bell(f, 1.2, decay=3.2, partials=((1, 1), (2.76, 0.45), (5.4, 0.2), (8.9, 0.08)))
        place(buf, b * 0.9, k * 0.85)
        place(buf, bell(f * 1.5, 0.6, decay=5) * 0.25, k * 0.85 + 0.05)
    return buf

# --- Motor de la quitanieves (bucle de 3 s) con roce de la pala
def plow_engine():
    d = 3.0
    t = t_(d)
    f0 = 34
    phase = 2 * np.pi * f0 * t + 0.4 * np.sin(2 * np.pi * 1.3 * t)
    saw = sum(np.sin(k * phase) / k for k in range(1, 12))
    rumble = lowpass(saw, 380) * (0.8 + 0.2 * np.sin(2 * np.pi * 4.5 * t))
    noise = lowpass(rng.standard_normal(len(t)), 600) * 0.6
    scrape = bandpass(rng.standard_normal(len(t)), 1800, 5000) * 0.18 * (0.7 + 0.3 * np.sin(2 * np.pi * 7 * t))
    return rumble + noise + scrape

def backup_beep():
    buf = np.zeros(int(SR * 1.3))
    for k in range(3):
        tb = t_(0.24)
        tone = np.sign(np.sin(2 * np.pi * 1050 * tb)) * 0.35 + np.sin(2 * np.pi * 1050 * tb) * 0.4
        place(buf, fade(lowpass(tone, 4000), 0.005, 0.02), k * 0.42)
    return buf

def whoosh():
    d = 0.5
    t = t_(d)
    n = rng.standard_normal(len(t))
    env = np.sin(np.pi * t / d) ** 2
    lo = bandpass(n, 300, 1200); hi = bandpass(n, 1200, 3500)
    mix = lo * (1 - t / d) + hi * (t / d)
    return mix * env

def splat():
    d = 0.45
    t = t_(d)
    thump = np.sin(2 * np.pi * (110 - 60 * t / d) * t) * np.exp(-t * 18)
    crunch = bandpass(rng.standard_normal(len(t)), 500, 4500) * np.exp(-t * 14)
    grains = np.zeros_like(t)
    for _ in range(40):
        place(grains, highpass(rng.standard_normal(int(SR * 0.01)), 2500) * rng.uniform(0.1, 0.4), rng.uniform(0, 0.25))
    return thump * 0.9 + crunch * 0.7 + grains * 0.5

def thud():
    d = 0.35
    t = t_(d)
    return np.sin(2 * np.pi * (80 - 30 * t / d) * t) * np.exp(-t * 16) + lowpass(rng.standard_normal(len(t)), 900) * np.exp(-t * 20) * 0.6

def pop():
    d = 0.16
    t = t_(d)
    f = 520 + 600 * t / d
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 26) + bandpass(rng.standard_normal(len(t)), 1500, 5000) * np.exp(-t * 80) * 0.2

def chime():
    buf = np.zeros(int(SR * 1.6))
    for k, f in enumerate([1568, 2093, 2637, 3136]):
        place(buf, bell(f, 1.2, decay=4, partials=((1, 1), (2.76, 0.3), (5.4, 0.12))) * 0.6, k * 0.09)
    return buf

def tink():
    return bell(3500, 0.25, decay=16) * 0.7

def fluff():
    d = 0.6
    t = t_(d)
    return lowpass(rng.standard_normal(len(t)), 1400) * np.exp(-t * 7) * np.minimum(1, t / 0.02)

if __name__ == "__main__" and "--navidad" not in sys.argv and "--reyes" not in sys.argv:
    save("sleigh_bells", sleigh_bells(), loop=True)
    save("camel_bells", camel_bells(), loop=True)
    save("plow_engine", plow_engine(), loop=True)
    save("backup_beep", backup_beep())
    save("whoosh", fade(whoosh()))
    save("splat", fade(splat(), 0.002, 0.05))
    save("thud", fade(thud(), 0.002, 0.05))
    save("pop", fade(pop(), 0.002, 0.03))
    save("chime", fade(chime(), 0.002, 0.3))
    save("tink", fade(tink(), 0.002, 0.05))
    save("fluff", fade(fluff(), 0.01, 0.1))
    print("ok")

# --- Versión navideña (diciembre 2026): menos "obra", más campanas.

def glock(f, d=1.6):
    """Nota de glockenspiel: barra metálica, ataque brillante y cola larga."""
    t = t_(d)
    y = (np.sin(2 * np.pi * f * t) * np.exp(-t * 2.6)
         + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 7)
         + 0.12 * np.sin(2 * np.pi * f * 5.40 * t) * np.exp(-t * 14))
    strike = highpass(rng.standard_normal(len(t)), 4000) * np.exp(-t * 300) * 0.15
    return y + strike

def tiny_bell():
    """Cascabel pequeño (pasos de elfo, gotas, adornos): dos o tres golpecitos."""
    buf = np.zeros(int(SR * 0.4))
    for k in range(3):
        place(buf, bell(rng.uniform(3000, 4200), 0.3, decay=15) * (0.7 - k * 0.2), k * 0.018 + rng.uniform(0, 0.006))
    return buf

def sparkle():
    """Destello mágico: arpegio rápido de glockenspiel hacia arriba (Do-Mi-Sol-Do)."""
    buf = np.zeros(int(SR * 1.2))
    for k, f in enumerate([1046.5, 1318.5, 1568.0, 2093.0]):
        place(buf, glock(f, 1.0) * (0.55 + k * 0.1), k * 0.055)
    return buf

def handbells():
    """La quitanieves da marcha atrás tocando campanillas: Sol-Mi-Do, tres veces."""
    buf = np.zeros(int(SR * 1.4))
    for k, f in enumerate([1568.0, 1318.5, 1046.5]):
        place(buf, bell(f, 0.9, decay=4.5, partials=((1, 1), (2.4, 0.4), (4.1, 0.15))) * 0.7, k * 0.42)
    return buf

def plow_jingle():
    """Motor suave de la quitanieves con cascabeles colgados (bucle de 3 s)."""
    d = 3.0
    t = t_(d)
    f0 = 30
    phase = 2 * np.pi * f0 * t + 0.3 * np.sin(2 * np.pi * 1.0 * t)
    saw = sum(np.sin(k * phase) / k for k in range(1, 8))
    rumble = lowpass(saw, 220) * 0.35
    buf = np.zeros(len(t))
    for k in range(6):   # tintineo con el traqueteo
        for _ in range(3):
            place(buf, bell(rng.uniform(2400, 4300), 0.45, decay=12) * rng.uniform(0.25, 0.45), k * 0.5 + rng.uniform(0, 0.03))
    return rumble + buf

def plow_sleigh():
    """Quitanieves 2: sin motor. Cascabeles a ritmo de trote y nieve que se aparta suave (bucle de 3 s)."""
    d = 3.0
    t = t_(d)
    # Nieve empujada: ruido muy filtrado que sube y baja con cada empujón.
    hiss = lowpass(highpass(rng.standard_normal(len(t)), 500), 2200)
    swell = 0.5 + 0.5 * np.sin(2 * np.pi * (1 / 0.75) * t - np.pi / 2)
    snow = hiss * (0.05 + 0.07 * swell)
    # Cascabeles: golpe fuerte en cada tiempo y uno flojo a contratiempo (ritmo de trineo).
    buf = np.zeros(len(t))
    beat = 0.375
    k = 0
    while k * beat < d - 0.05:
        strong = k % 2 == 0
        for _ in range(4 if strong else 2):
            place(buf, bell(rng.uniform(2600, 3900), 0.5, decay=11) * (rng.uniform(0.28, 0.4) if strong else rng.uniform(0.12, 0.2)),
                  k * beat + rng.uniform(0, 0.025))
        k += 1
    return snow + buf * 0.8

def shake_snow():
    """Sacudir la nieve: soplo suave de nieve que cae y una cascadita de campanillas hacia abajo."""
    d = 1.3
    t = t_(d)
    env = np.minimum(1, t / 0.08) * np.exp(-t * 2.8)
    hiss = lowpass(highpass(rng.standard_normal(len(t)), 700), 3000) * env * 0.12
    buf = np.zeros(len(t))
    notes = [2093.0, 1760.0, 1568.0, 1318.5, 1174.7, 1046.5]
    for k, f in enumerate(notes):
        place(buf, glock(f, 0.9) * (0.32 - k * 0.03), 0.03 + k * 0.07 + rng.uniform(0, 0.01))
    return hiss + buf

# Notas para los carámbanos: al caer tocan Jingle Bells (James Lord Pierpont, 1857, dominio público).
NOTES = {"c": 1046.5, "d": 1174.7, "e": 1318.5, "f": 1396.9, "g": 1568.0}

if __name__ == "__main__" and "--navidad" in sys.argv:
    for name, f in NOTES.items():
        save(f"glock_{name}", fade(glock(f), 0.001, 0.2))
    save("tink", fade(tiny_bell(), 0.001, 0.05))
    save("pop", fade(sparkle(), 0.001, 0.2))
    save("backup_beep", fade(handbells(), 0.001, 0.2))
    save("plow_engine", plow_sleigh(), loop=True)
    save("shake", fade(shake_snow(), 0.001, 0.15))
    print("navidad ok")

# --- Reyes Magos (diciembre 2026): villancico de cabalgata en vez de cencerros sueltos.
# Melodía propia, al estilo de los villancicos populares españoles (Sol mayor, 2/4),
# con flauta, pandereta, zambomba y cascabeles de camello. Bucle de 16 tiempos.

def flute(f, d):
    """Flauta de villancico: tono casi puro, vibrato suave y un poco de soplo."""
    t = t_(d)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / 0.25)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    y = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.09 * np.sin(3 * ph)
    env = np.minimum(1, t / 0.03) * np.minimum(1, (d - t) / 0.06).clip(0) * (0.85 + 0.15 * np.exp(-t * 6))
    breath = bandpass(rng.standard_normal(len(t)), f * 0.8, f * 3) * 0.05 * np.exp(-t * 10)
    return (y * env + breath) * 0.5

def pandereta(strong):
    """Golpe de pandereta: sonajas metálicas y, en los tiempos fuertes, el parche."""
    d = 0.35
    t = t_(d)
    jingle = np.zeros(len(t))
    for _ in range(6 if strong else 3):
        place(jingle, bell(rng.uniform(5200, 8200), 0.25, decay=22, partials=((1, 1), (1.47, 0.6), (2.1, 0.3))) * rng.uniform(0.2, 0.35),
              rng.uniform(0, 0.02))
    skin = lowpass(rng.standard_normal(len(t)), 900) * np.exp(-t * 40) * (0.5 if strong else 0)
    return jingle * (1.0 if strong else 0.55) + skin

def zambomba(d=0.42):
    """Zambomba: el 'rum' grave y rasposo de la caña frotada."""
    t = t_(d)
    f = 72 + 6 * np.exp(-t * 8)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    rasp = lowpass(rng.standard_normal(len(t)), 400) * 0.6
    env = np.minimum(1, t / 0.04) * np.exp(-t * 4.5)
    return lowpass(tone + rasp, 500) * env * 0.6

# (nota, tiempos). Dos frases de 8 tiempos: pregunta y respuesta.
REYES_MELODY = [
    ("g4", .5), ("b4", .5), ("d5", .5), ("d5", .5), ("e5", .5), ("d5", .5), ("b4", 1),
    ("c5", .5), ("a4", .5), ("b4", .5), ("g4", .5), ("a4", 1.5), ("d4", .5),
    ("g4", .5), ("b4", .5), ("d5", .5), ("d5", .5), ("e5", .5), ("g5", .5), ("d5", 1),
    ("c5", .5), ("b4", .5), ("a4", .5), ("fs4", .5), ("g4", 2),
]
PITCH = {"d4": 293.66, "fs4": 369.99, "g4": 392.0, "a4": 440.0, "b4": 493.88, "c5": 523.25,
         "d5": 587.33, "e5": 659.25, "g5": 783.99}

def reyes_villancico(bpm=126):
    beat = 60 / bpm
    total = sum(b for _, b in REYES_MELODY)
    d = total * beat
    buf = np.zeros(int(SR * (d + 0.1)))
    at = 0.0
    for n, b in REYES_MELODY:
        f = PITCH[n]
        place(buf, flute(f, b * beat * 0.95), at)
        place(buf, glock(f * 2, 0.9) * 0.10, at)          # brillo de glockenspiel una octava arriba
        at += b * beat
    k = 0
    while k * beat / 2 < d - 0.01:                          # pandereta en corcheas, acento en el tiempo
        place(buf, pandereta(k % 2 == 0) * 0.35, k * beat / 2)
        k += 1
    for i in range(int(total)):                             # zambomba en cada tiempo, más fuerte en el 1
        place(buf, zambomba() * (0.55 if i % 2 == 0 else 0.3), i * beat)
    for i in range(int(total // 2)):                        # cascabeles de los camellos, un paso por compás
        place(buf, bell(rng.choice([1320, 1480, 1560]), 0.8, decay=4, partials=((1, 1), (2.76, 0.4), (5.4, 0.15))) * 0.12,
              i * 2 * beat + beat * 0.5)
    return buf[: int(SR * d) + int(SR * 0.08)]

if __name__ == "__main__" and "--reyes" in sys.argv:
    save("camel_bells", reyes_villancico(), loop=True)
    print("reyes ok")
