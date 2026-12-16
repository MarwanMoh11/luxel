"""Pantry Safe sounds (room 1:manor_r3, PANTRY_WHEEL 2026-12-16), synthesized from scratch (no samples):
- pantry_creak(_2, _3): the portrait door's wooden creak as it comes a step off the wall (stick-slip friction pulses
  gliding up through a walnut body resonance), one per seated tumbler;
- pantry_tumbler: a tumbler dropping into its seat (a brass click and a low thunk on D3);
- pantry_ratchet: the wheel's quiet ratchet tick while it turns.
Run: uv run --no-project --with numpy --with soundfile python tools/epic/themes/props/sfx_manor_pantry.py
Writes luxel/audio/sfx/pantry_*.ogg.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
OUT = Path(__file__).resolve().parents[4] / "luxel" / "audio" / "sfx"


def _bandpass(x: np.ndarray, f: float, q: float) -> np.ndarray:
    """A two-pole resonator (RBJ band-pass, constant peak gain)."""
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


def _fade(y: np.ndarray, a: float = 0.004, r: float = 0.03) -> np.ndarray:
    n = len(y)
    ai, ri = int(a * SR), int(r * SR)
    y[:ai] *= np.linspace(0.0, 1.0, ai)
    y[n - ri:] *= np.linspace(1.0, 0.0, ri)
    return y


def _norm(y: np.ndarray, peak: float) -> np.ndarray:
    return y / (np.max(np.abs(y)) + 1e-9) * peak


def creak(seed: int, f0: float, f1: float, dur: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    rate = f0 + (f1 - f0) * (t / dur) ** 0.7 + 6.0 * np.sin(2 * np.pi * 3.1 * t)  # the slip rate glides up, unsteady
    phase = np.cumsum(rate / SR)
    pulses = np.zeros(n)
    idx = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
    pulses[idx] = 0.6 + 0.4 * rng.random(len(idx))
    exc = pulses + 0.04 * rng.standard_normal(n)
    body = _bandpass(exc, 520.0, 6.0) + 0.7 * _bandpass(exc, 1150.0, 8.0) + 0.35 * _bandpass(exc, 2300.0, 10.0)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.6
    return _fade(_norm(np.tanh(1.8 * body * env / (np.max(np.abs(body * env)) + 1e-9)), 0.9), 0.01, 0.06)


def tumbler() -> np.ndarray:
    rng = np.random.default_rng(7)
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for at, g in ((0.0, 1.0), (0.016, 0.55)):            # the click and its seat
        i = int(at * SR)
        m = n - i
        tt = np.arange(m) / SR
        nz = rng.standard_normal(m) * np.exp(-tt / 0.004)
        y[i:] += g * (_bandpass(nz, 3200.0, 5.0) + 0.6 * _bandpass(nz, 5100.0, 7.0))
    thunk = np.sin(2 * np.pi * 146.83 * t) * np.exp(-t / 0.05) * np.clip(t / 0.003, 0, 1)
    y += 0.35 * thunk
    return _fade(_norm(y, 0.8), 0.001, 0.02)


def ratchet() -> np.ndarray:
    rng = np.random.default_rng(3)
    n = int(0.05 * SR)
    t = np.arange(n) / SR
    nz = rng.standard_normal(n) * np.exp(-t / 0.0025)
    y = _bandpass(nz, 2600.0, 6.0) + 0.5 * _bandpass(nz, 4400.0, 8.0)
    return _fade(_norm(y, 0.35), 0.0005, 0.01)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    out = {
        "pantry_creak": creak(11, 38.0, 74.0, 0.42),
        "pantry_creak_2": creak(23, 46.0, 88.0, 0.38),
        "pantry_creak_3": creak(37, 34.0, 66.0, 0.46),
        "pantry_tumbler": tumbler(),
        "pantry_ratchet": ratchet(),
    }
    for name, y in out.items():
        sf.write(str(OUT / f"{name}.ogg"), np.clip(y, -1, 1).astype(np.float32), SR, format="OGG", subtype="VORBIS")
        print(name, f"{len(y) / SR:.2f}s", f"peak {20 * np.log10(np.max(np.abs(y))):.1f} dBFS")


if __name__ == "__main__":
    main()
