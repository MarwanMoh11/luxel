"""Sounds for the Keeper's sky minions (FINALE2, session SKY2, 2026-12-17), synthesized from scratch (no samples),
pitched to the score's key (E harmonic minor in the sky: E F# G A B C D#). Thornwing: a leathery wing flutter, a
thin rising whistle for its tell, a tearing dive, a tumbling skid, a dry crackle as it breaks. Toll Jelly: a wet
glassy wobble, a swelling bell-in-water tell, a deep cold toll for its ring, a bubbling shatter. Peaks normalised.

Run: uv run --no-project --with numpy --with soundfile python tools/epic/creatures/sky_minions_sfx.py
Writes luxel/audio/sfx/sky_thornwing_*.ogg and sky_toll_jelly_*.ogg, and an audition wav in
docs/fullgame/opengame/work/finale2/sky/sky_minions_audition.wav.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "luxel" / "audio" / "sfx"
WORK = ROOT / "docs" / "fullgame" / "opengame" / "work" / "finale2" / "sky"
RNG = np.random.default_rng(1712)
N = {"E2": 82.41, "B2": 123.47, "E3": 164.81, "G3": 196.0, "B3": 246.94, "E4": 329.63, "F#4": 369.99, "G4": 392.0,
     "B4": 493.88, "D#5": 622.25, "E5": 659.26, "B5": 987.77}


def tt(d: float) -> np.ndarray:
    return np.arange(int(SR * d)) / SR


def env(n: int, a: float, r: float, curve: float = 3.0) -> np.ndarray:
    x = np.arange(n) / SR
    att = np.clip(x / max(a, 1e-4), 0, 1)
    rel = np.exp(-curve * np.clip(x - a, 0, None) / max(r, 1e-4))
    return att * rel


def lp(x: np.ndarray, fc: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def bp(x: np.ndarray, f: float, q: float) -> np.ndarray:
    return lp(x - lp(x, f / (1 + 1 / q)), f * (1 + 1 / q))


def noise(n: int) -> np.ndarray:
    return RNG.standard_normal(n)


def bell(f: float, d: float, damp: float = 3.0, parts=(1.0, 2.0, 2.4, 3.0, 4.2)) -> np.ndarray:
    t = tt(d)
    y = sum(np.sin(2 * np.pi * f * p * t) * np.exp(-damp * t * (1 + 0.6 * k)) / (1 + k) for k, p in enumerate(parts))
    return y


def norm(y: np.ndarray, peak_db: float) -> np.ndarray:
    m = np.max(np.abs(y)) or 1.0
    return y / m * (10 ** (peak_db / 20))


def flutter(d: float, rate: float, bright: float) -> np.ndarray:
    n = int(SR * d)
    t = tt(d)
    am = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * rate * t))
    return bp(noise(n), 900 * bright, 1.2) * am * env(n, 0.01, d * 0.7)


def build() -> dict:
    s: dict = {}
    # --- thornwing
    s["sky_thornwing_notice"] = norm(flutter(0.35, 22, 1.0) + 0.4 * np.sin(2 * np.pi * N["B4"] * tt(0.35)) * env(int(SR * 0.35), 0.02, 0.2), -6)
    t = tt(0.62)
    whistle = np.sin(2 * np.pi * np.cumsum(np.linspace(N["E4"], N["B5"], t.size)) / SR) * env(t.size, 0.4, 0.3)
    s["sky_thornwing_tell"] = norm(0.5 * whistle + flutter(0.62, 30, 1.3), -7)
    t = tt(0.45)
    tear = bp(noise(t.size), 1600, 0.8) * np.linspace(0.2, 1.0, t.size) * env(t.size, 0.25, 0.15)
    s["sky_thornwing_dive"] = norm(tear + 0.3 * np.sin(2 * np.pi * np.cumsum(np.linspace(N["B4"], N["E4"], t.size)) / SR) * env(t.size, 0.05, 0.3), -4)
    s["sky_thornwing_skid"] = norm(flutter(0.5, 14, 0.7) + 0.5 * lp(noise(int(SR * 0.5)), 400) * env(int(SR * 0.5), 0.01, 0.2), -6)
    t = tt(0.6)
    crack = np.concatenate([bp(noise(int(SR * 0.04)), 2400, 1.0) * np.hanning(int(SR * 0.04)) * (1 - i / 6) for i in range(6)])
    crack = np.pad(crack, (0, t.size - crack.size))[: t.size]
    s["sky_thornwing_die"] = norm(crack + 0.4 * bell(N["E5"], 0.6, 6.0) * env(t.size, 0.005, 0.4), -5)
    # --- toll jelly
    t = tt(0.4)
    wob = np.sin(2 * np.pi * N["G3"] * t * (1 + 0.05 * np.sin(2 * np.pi * 7 * t))) * env(t.size, 0.03, 0.3)
    s["sky_toll_jelly_notice"] = norm(wob + 0.3 * bell(N["B4"], 0.4, 7.0), -8)
    t = tt(0.85)
    swell = bell(N["E4"], 0.85, 1.2) * np.linspace(0.1, 1.0, t.size) ** 2 * (1 + 0.3 * np.sin(2 * np.pi * 9 * t))
    s["sky_toll_jelly_tell"] = norm(swell + 0.2 * lp(noise(t.size), 300) * np.linspace(0, 1, t.size), -8)
    t = tt(1.6)
    toll = bell(N["E2"] * 2, 1.6, 1.4) + 0.6 * bell(N["B3"], 1.6, 2.0) + 0.3 * np.sin(2 * np.pi * N["E2"] * t) * env(t.size, 0.005, 1.0)
    s["sky_toll_jelly_toll"] = norm(toll * env(t.size, 0.004, 1.4, 2.0), -3)
    t = tt(0.7)
    bub = sum(np.sin(2 * np.pi * (N["E5"] * (1 + 0.3 * k)) * tt(0.7)) * env(t.size, 0.002 + 0.05 * k, 0.08) for k in range(5))
    s["sky_toll_jelly_die"] = norm(bub + 0.6 * bell(N["G4"], 0.7, 5.0), -5)
    return s


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    WORK.mkdir(parents=True, exist_ok=True)
    sounds = build()
    reel = []
    for name, y in sounds.items():
        y = np.clip(y, -1.0, 1.0).astype(np.float32)
        sf.write(OUT / f"{name}.ogg", y, SR, format="OGG", subtype="VORBIS")
        reel += [y, np.zeros(int(SR * 0.35), np.float32)]
        print(f"{name}: {y.size / SR:.2f}s peak {20 * np.log10(np.max(np.abs(y)) + 1e-9):.1f} dB "
              f"rms {20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-9):.1f} dB")
    sf.write(WORK / "sky_minions_audition.wav", np.concatenate(reel), SR)


if __name__ == "__main__":
    main()
