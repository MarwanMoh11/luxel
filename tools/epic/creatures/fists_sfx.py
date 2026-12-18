"""Sounds for Wick's fists and the Keeper's brood (FINALE, session FISTS, 2026-12-17), synthesized from scratch (no
samples). Pitched to the score's key, D harmonic minor (D E F G A Bb C#). Fists: short air whooshes, a punchy thud
whose body drops in pitch, Pip's glassy tick on the knuckles, a climbing chime on a kill. Brood: tar squelches and
squeaks (wisp), muffled cracked-bell tolls (husk), a low growl, a snapping jaw and a jar of lights bursting (maw).
Levels are normalised per sound (peaks listed below, printed with the RMS) and nothing clips.

Run: uv run --no-project --with numpy --with soundfile python tools/epic/creatures/fists_sfx.py
Writes luxel/audio/sfx/fist_*.ogg and brood_*.ogg, and docs/fullgame/opengame/work/fists/fists_audition.wav.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "luxel" / "audio" / "sfx"
WORK = ROOT / "docs" / "fullgame" / "opengame" / "work" / "fists"
RNG = np.random.default_rng(1217)
NOTE = {"D2": 73.42, "A2": 110.0, "D3": 146.83, "F3": 174.61, "A3": 220.0, "C#4": 277.18, "D4": 293.66,
        "F4": 349.23, "A4": 440.0, "D5": 587.33, "E5": 659.26, "F5": 698.46, "A5": 880.0, "D6": 1174.66}


def t_(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def env(n: int, a: float, r: float, curve: float = 3.0) -> np.ndarray:
    ai = max(1, int(a * SR))
    e = np.ones(n)
    e[:ai] = np.linspace(0.0, 1.0, ai)
    rest = n - ai
    if rest > 0:
        e[ai:] = np.exp(-curve * np.linspace(0.0, 1.0, rest) * (rest / SR) / max(r, 1e-3))
    return e


def onepole_lp(x: np.ndarray, fc: np.ndarray | float) -> np.ndarray:
    fc_arr = np.broadcast_to(np.asarray(fc, dtype=float), x.shape)
    a = np.exp(-2.0 * np.pi * fc_arr / SR)
    y = np.zeros_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev = (1.0 - a[i]) * x[i] + a[i] * prev
        y[i] = prev
    return y


def bandpass(x: np.ndarray, f: float, q: float) -> np.ndarray:
    w = 2.0 * np.pi * f / SR
    al = np.sin(w) / (2.0 * q)
    b0, b2 = al, -al
    a0, a1, a2 = 1.0 + al, -2.0 * np.cos(w), 1.0 - al
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, v in enumerate(x):
        o = (b0 * v + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, v, y1, o
        y[i] = o
    return y


def noise(n: int) -> np.ndarray:
    return RNG.standard_normal(n)


def sweep(f0: float, f1: float, dur: float, shape: float = 2.0) -> np.ndarray:
    t = t_(dur)
    f = f1 + (f0 - f1) * np.exp(-shape * t / dur * 3.0)
    return np.sin(2.0 * np.pi * np.cumsum(f) / SR)


def bell(f: float, dur: float, damp: float = 3.0, partials=(1.0, 2.0, 2.4, 3.0, 4.2, 5.4)) -> np.ndarray:
    t = t_(dur)
    y = np.zeros_like(t)
    for k, p in enumerate(partials):
        y += np.sin(2 * np.pi * f * p * t) * np.exp(-damp * (1 + k * 0.6) * t) / (1 + k * 0.7)
    return y


def norm(y: np.ndarray, peak_db: float) -> np.ndarray:
    pk = np.max(np.abs(y)) + 1e-9
    y = y / pk * (10 ** (peak_db / 20.0))
    fade = min(len(y), int(0.006 * SR))
    y[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y


def pad(y: np.ndarray, dur: float) -> np.ndarray:
    n = int(dur * SR)
    return np.pad(y, (0, max(0, n - len(y))))[:max(n, len(y))]


def mix(*parts: tuple) -> np.ndarray:
    n = max(len(p[1]) + int(p[0] * SR) for p in parts)
    y = np.zeros(n)
    for off, sig, g in parts:
        i = int(off * SR)
        y[i:i + len(sig)] += sig * g
    return y


# ------------------------------------------------------------------------------------------------------------ fists
def whoosh(dur: float, f0: float, f1: float, seed: int) -> np.ndarray:
    n = int(dur * SR)
    x = RNG.standard_normal(n)
    fc = np.linspace(f0, f1, n) ** 1.0
    y = onepole_lp(x, fc) - onepole_lp(x, fc * 0.35)
    e = np.sin(np.pi * np.clip(np.linspace(0, 1, n) ** 0.6, 0, 1)) ** 1.5
    return y * e


def thud(f0: float, f1: float, dur: float, crack: float = 0.5, body: float = 900.0) -> np.ndarray:
    n = int(dur * SR)
    low = sweep(f0, f1, dur, 2.5) * env(n, 0.002, dur * 0.5, 4.0)
    tr = noise(n) * env(n, 0.0005, 0.012, 6.0)
    knock = bandpass(noise(n), body, 3.0) * env(n, 0.001, 0.05, 5.0)
    return low + tr * crack * 0.6 + knock * 1.4


def pip_tick(f: float, dur: float = 0.12) -> np.ndarray:
    t = t_(dur)
    return (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.0 * t)) * np.exp(-28 * t)


SOUNDS: dict = {}


def build() -> None:
    for k, (f0, f1) in enumerate(((2400, 900), (2700, 1000), (2100, 800))):
        SOUNDS["fist_swing" + ("" if k == 0 else f"_{k + 1}")] = norm(whoosh(0.09, f0, f1, k), -15.0)
    SOUNDS["fist_hook_swing"] = norm(whoosh(0.15, 1500, 600, 7), -13.0)
    SOUNDS["fist_heavy_swing"] = norm(mix((0.0, whoosh(0.2, 1300, 380, 9), 1.0), (0.0, sweep(NOTE["D3"], NOTE["D2"], 0.2) * env(int(0.2 * SR), 0.03, 0.1), 0.25)), -11.0)
    wind_n = int(0.3 * SR)
    hum = sweep(NOTE["D2"], NOTE["A2"], 0.3, 0.6) * np.linspace(0.2, 1.0, wind_n) ** 2
    creak = bandpass(noise(wind_n), 2600, 9.0) * (np.linspace(0, 1, wind_n) ** 3)
    SOUNDS["fist_heavy_wind"] = norm(mix((0.0, hum, 0.8), (0.0, creak, 0.6), (0.0, whoosh(0.3, 300, 1400, 3), 0.5)), -16.0)
    for k, (f0, body) in enumerate(((180, 950), (165, 820), (195, 1050))):
        SOUNDS["fist_land" + ("" if k == 0 else f"_{k + 1}")] = norm(
            mix((0.0, thud(f0, 55, 0.12, 0.6, body), 1.0), (0.004, pip_tick(NOTE["D6"] * (1.0 + k * 0.0)), 0.05)), -4.5)
    SOUNDS["fist_hook_land"] = norm(mix((0.0, thud(150, 46, 0.18, 0.8, 700), 1.0), (0.006, pip_tick(NOTE["A5"]), 0.08)), -3.5)
    boom = thud(120, 36, 0.32, 1.0, 520)
    SOUNDS["fist_heavy_land"] = norm(mix((0.0, boom, 1.0), (0.0, bandpass(noise(int(0.25 * SR)), 1800, 1.5) * env(int(0.25 * SR), 0.001, 0.08), 0.5),
                                         (0.01, bell(NOTE["D3"], 0.5, 5.0) * 0.4, 0.5)), -2.5)
    chime = mix((0.0, pip_tick(NOTE["D5"], 0.18), 1.0), (0.06, pip_tick(NOTE["F5"], 0.18), 1.0), (0.12, pip_tick(NOTE["A5"], 0.3), 1.0))
    SOUNDS["fist_kill"] = norm(mix((0.0, thud(170, 45, 0.16, 0.8, 800), 1.0), (0.02, chime, 0.22)), -3.0)
    tok = bandpass(noise(int(0.14 * SR)), 330, 4.0) * env(int(0.14 * SR), 0.001, 0.04, 5.0)
    tink = bell(NOTE["A3"] * 1.5, 0.2, 14.0, (1.0, 2.76, 5.4))
    SOUNDS["fist_block"] = norm(mix((0.0, tok, 1.0), (0.0, tink, 0.35)), -7.0)

    # --- brood_wisp: tar, squeaks, a spark
    SOUNDS["brood_wisp_notice"] = norm(sweep(900, 1500, 0.09, 1.0) * env(int(0.09 * SR), 0.005, 0.05), -16.0)
    sniff = bandpass(noise(int(0.16 * SR)), 3000, 2.0) * np.abs(np.sin(np.linspace(0, 3 * np.pi, int(0.16 * SR)))) * env(int(0.16 * SR), 0.01, 0.12, 1.0)
    SOUNDS["brood_wisp_tell"] = norm(mix((0.0, sniff, 0.5), (0.18, sweep(700, 1200, 0.12, 0.8) * env(int(0.12 * SR), 0.004, 0.08), 1.0),
                                         (0.2, pip_tick(NOTE["C#4"] * 2, 0.15), 0.3)), -12.0)
    SOUNDS["brood_wisp_lunge"] = norm(mix((0.0, whoosh(0.12, 1800, 700, 11), 1.0), (0.0, bandpass(noise(int(0.12 * SR)), 500, 2.0) * env(int(0.12 * SR), 0.005, 0.05), 0.6)), -12.0)
    splat_n = int(0.18 * SR)
    splat = onepole_lp(noise(splat_n), np.linspace(2500, 300, splat_n)) * env(splat_n, 0.001, 0.07, 4.0)
    SOUNDS["brood_wisp_land"] = norm(mix((0.0, splat, 1.0), (0.0, sweep(220, 90, 0.18, 2.0) * env(splat_n, 0.002, 0.06), 0.5)), -10.0)
    SOUNDS["brood_wisp_die"] = norm(mix((0.0, splat, 1.0), (0.05, chime, 0.25)), -8.0)

    # --- brood_husk: a cracked bell, muffled; its tar body
    muffled = lambda f, d, damp=4.0: onepole_lp(bell(f, d, damp, (1.0, 2.0, 2.42, 3.1, 4.3)), 1800.0)  # noqa: E731
    SOUNDS["brood_husk_notice"] = norm(muffled(NOTE["F3"], 0.4, 6.0), -14.0)
    lift = bandpass(noise(int(0.5 * SR)), 900, 6.0) * np.linspace(0.1, 1.0, int(0.5 * SR)) ** 2
    SOUNDS["brood_husk_tell"] = norm(mix((0.0, lift, 0.5), (0.0, muffled(NOTE["D3"], 0.6, 3.0), 0.7)), -11.0)
    SOUNDS["brood_husk_swing"] = norm(whoosh(0.12, 900, 300, 13), -13.0)
    SOUNDS["brood_husk_slam"] = norm(mix((0.0, thud(110, 40, 0.25, 0.9, 420), 1.0), (0.0, muffled(NOTE["D3"], 0.9, 2.5), 0.9)), -3.5)
    SOUNDS["brood_husk_clank"] = norm(mix((0.0, tok, 1.0), (0.0, muffled(NOTE["A3"], 0.25, 9.0), 0.6)), -8.0)
    crack_n = int(0.45 * SR)
    rattle = bandpass(noise(crack_n), 2200, 3.0) * env(crack_n, 0.001, 0.12, 3.0)
    SOUNDS["brood_husk_crack"] = norm(mix((0.0, rattle, 0.8), (0.0, bell(NOTE["D3"] * 1.03, 0.45, 6.0) - bell(NOTE["D3"] * 0.97, 0.45, 6.0) * 0.8, 0.8),
                                          (0.0, thud(140, 50, 0.15, 1.0, 600), 0.8)), -3.5)
    SOUNDS["brood_husk_die"] = norm(mix((0.0, muffled(NOTE["D3"], 1.0, 2.0), 0.8), (0.2, splat, 0.7)), -8.0)

    # --- brood_maw: a growl, a jaw, a jar of lights
    def growl(dur: float, f: float) -> np.ndarray:
        t = t_(dur)
        saw = 2.0 * ((f * t + 0.3 * np.sin(2 * np.pi * 6.0 * t)) % 1.0) - 1.0
        trem = 0.6 + 0.4 * np.sin(2 * np.pi * 23.0 * t)
        return onepole_lp(saw * trem, 600.0) * env(len(t), 0.05, dur * 0.6, 1.5)
    SOUNDS["brood_maw_notice"] = norm(growl(0.4, NOTE["D2"]), -12.0)
    SOUNDS["brood_maw_tell"] = norm(mix((0.0, growl(0.6, NOTE["D2"] * 0.9), 1.0), (0.0, bandpass(noise(int(0.6 * SR)), 2400, 4.0) * np.linspace(0, 1, int(0.6 * SR)) ** 3, 0.25)), -9.0)
    SOUNDS["brood_maw_lunge"] = norm(mix((0.0, whoosh(0.28, 900, 250, 17), 1.0), (0.0, growl(0.28, NOTE["A2"]), 0.6)), -9.0)
    jaw = mix((0.0, bandpass(noise(int(0.05 * SR)), 2600, 2.0) * env(int(0.05 * SR), 0.0005, 0.01, 6.0), 1.0), (0.0, thud(160, 50, 0.16, 0.6, 700), 1.0))
    SOUNDS["brood_maw_bite"] = norm(jaw, -3.5)
    SOUNDS["brood_maw_slam"] = norm(mix((0.0, thud(90, 30, 0.4, 1.0, 380), 1.0), (0.0, onepole_lp(noise(int(0.4 * SR)), 900) * env(int(0.4 * SR), 0.002, 0.15), 0.5)), -2.5)
    glass = mix(*[(0.04 * k, pip_tick(f, 0.4), 1.0) for k, f in enumerate((NOTE["D5"], NOTE["F5"], NOTE["A5"], NOTE["D6"], NOTE["E5"] * 2))])
    SOUNDS["brood_maw_die"] = norm(mix((0.0, growl(0.7, NOTE["D2"] * 0.8), 1.0), (0.25, glass, 0.45), (0.25, thud(100, 35, 0.3, 0.8, 400), 0.8)), -4.0)


def main() -> None:
    build()
    OUT.mkdir(parents=True, exist_ok=True)
    WORK.mkdir(parents=True, exist_ok=True)
    reel = []
    for name, y in SOUNDS.items():
        y = np.clip(y, -0.999, 0.999).astype(np.float32)
        sf.write(OUT / f"{name}.ogg", y, SR, format="OGG", subtype="VORBIS")
        pk = 20 * np.log10(np.max(np.abs(y)) + 1e-9)
        rms = 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-9)
        print(f"{name:22s} {len(y) / SR:5.2f} s  peak {pk:6.1f} dBFS  rms {rms:6.1f} dBFS")
        reel.append(y)
        reel.append(np.zeros(int(0.35 * SR), dtype=np.float32))
    sf.write(WORK / "fists_audition.wav", np.concatenate(reel), SR)
    print(f"{len(SOUNDS)} sounds")


if __name__ == "__main__":
    main()
