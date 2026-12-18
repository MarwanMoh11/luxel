"""FINALE3 ENDING: the win's sounds, synthesised (numpy) and encoded to Ogg Vorbis (ffmpeg from imageio-ffmpeg).

  win_flood            1.4 s   the beam floods his mouth: a rising roar and a climbing tone (D harmonic minor)
  win_boom             4.0 s   the explosion: crack, sub thump, rumble, a shimmer of the light he ate ringing out
  win_crumble          2.2 s   his body coming apart: thousands of small glassy grains, thinning out
  win_white            4.2 s   everything white: a high, still ring (D6 / A6 / D7, slow beating), soft air
  keeper_flee_whisper  1.6 s   the eyes open in the dust: a reversed breath, far off
  keeper_flee_skitter  0.55 s  running away on spindly legs: dry chitin clicks
  keeper_flee_giggle   1.5 s   he stops and looks back: a wrong, falling little giggle, far off
  keeper_flee_cry      2.6 s   gone into the clouds: a distant descending wail with a long tail

Writes luxel/finale/sky/win_audio/<id>.ogg and prints peak / RMS per file (the levels are set in sky_win.gd).
Run from the repo root:
  uv run --no-project --with numpy --with imageio-ffmpeg python tools/finale/win_sounds.py
"""
from __future__ import annotations

import subprocess
import tempfile
import wave
from pathlib import Path

import imageio_ffmpeg
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "luxel/finale/sky/win_audio"
RNG = np.random.default_rng(1218)
D4 = 293.66


def note(semi: float) -> float:
    return D4 * 2.0 ** (semi / 12.0)


def t_of(sec: float) -> np.ndarray:
    return np.arange(int(sec * SR)) / SR


def env(n: int, a: float, d: float, curve: float = 4.0) -> np.ndarray:
    t = np.arange(n) / SR
    att = np.clip(t / max(a, 1e-4), 0.0, 1.0)
    dec = np.exp(-np.maximum(0.0, t - a) * curve / max(d, 1e-4))
    return att * dec


def band(x: np.ndarray, lo: float, hi: float, soft: float = 0.25) -> np.ndarray:
    """A static band-pass in the frequency domain with soft (log) edges."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    X = np.fft.rfft(x)
    lf = np.log2(np.maximum(f, 1.0))
    g = 1.0 / (1.0 + np.exp(-(lf - np.log2(lo)) / soft)) * 1.0 / (1.0 + np.exp((lf - np.log2(hi)) / soft))
    return np.fft.irfft(X * g, n)


def lowpass(x: np.ndarray, hz: float) -> np.ndarray:
    return band(x, 10.0, hz)


def reverb(x: np.ndarray, secs: float, mix: float, damp: float = 3000.0) -> np.ndarray:
    n = int(secs * SR)
    ir = RNG.standard_normal(n) * np.exp(-np.arange(n) / SR * 6.0 / secs)
    ir = lowpass(ir, damp)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    out = np.zeros(len(x) + n)
    out[: len(x)] += x * (1.0 - mix)
    out += wet * mix * 2.0
    return out


def glide(f0: float, f1: float, n: int, shape: float = 1.0) -> np.ndarray:
    u = (np.arange(n) / max(1, n - 1)) ** shape
    f = f0 * (f1 / f0) ** u
    return 2.0 * np.pi * np.cumsum(f) / SR


def fit(x: np.ndarray, peak_db: float) -> np.ndarray:
    x = np.tanh(x * 1.2) / np.tanh(1.2) if np.max(np.abs(x)) > 0 else x
    m = np.max(np.abs(x)) + 1e-9
    return x / m * 10.0 ** (peak_db / 20.0)


def fade_tail(x: np.ndarray, secs: float = 0.08) -> np.ndarray:
    n = min(len(x), int(secs * SR))
    x = x.copy()
    x[-n:] *= np.linspace(1.0, 0.0, n)
    x[: 32] *= np.linspace(0.0, 1.0, 32)
    return x


# ---- the sounds ------------------------------------------------------------------------------------------------------

def win_flood() -> np.ndarray:
    n = int(1.45 * SR)
    t = np.arange(n) / SR
    u = t / t[-1]
    roar = band(RNG.standard_normal(n), 180.0, 2600.0) * (0.25 + 1.1 * u ** 2)
    tone = np.sin(glide(note(-12), note(12), n, 1.6) + 0.4 * np.sin(2 * np.pi * 6.0 * t)) * (0.15 + 0.6 * u ** 1.5)
    fifth = np.sin(glide(note(-5), note(19), n, 1.6)) * 0.3 * u ** 2
    x = roar * 0.6 + tone + fifth
    return fit(fade_tail(x, 0.03), -4.0)


def win_boom() -> np.ndarray:
    n = int(4.0 * SR)
    t = np.arange(n) / SR
    crack = band(RNG.standard_normal(n), 1500.0, 9000.0) * np.exp(-t * 55.0)
    thump = np.sin(glide(70.0, 28.0, n, 0.35)) * env(n, 0.004, 1.1, 3.0)
    rumble = lowpass(RNG.standard_normal(n), 220.0) * env(n, 0.02, 3.0, 3.5) * 2.2
    body = band(RNG.standard_normal(n), 120.0, 1400.0) * env(n, 0.005, 0.9, 4.0) * 0.8
    shimmer = sum(np.sin(2 * np.pi * note(s) * t + i) * a for i, (s, a) in enumerate([(24, 0.10), (31, 0.07), (36, 0.05), (28, 0.05)]))
    shimmer = shimmer * env(n, 0.25, 3.2, 3.0)
    x = crack * 0.9 + thump * 1.4 + rumble + body + shimmer
    x = reverb(x, 1.6, 0.25, 2500.0)[:n]
    return fit(fade_tail(x, 0.4), -1.5)


def win_crumble() -> np.ndarray:
    n = int(2.2 * SR)
    x = np.zeros(n)
    t = np.arange(n) / SR
    k = 0
    pos = 0.0
    while pos < 2.0:
        i = int(pos * SR)
        fr = RNG.uniform(2400.0, 6500.0)
        ln = int(0.012 * SR)
        g = np.sin(2 * np.pi * fr * np.arange(ln) / SR) * np.exp(-np.arange(ln) / SR * 380.0) * RNG.uniform(0.3, 1.0)
        x[i: i + ln] += g[: max(0, min(ln, n - i))]
        pos += RNG.exponential(0.0025 + 0.03 * (pos / 2.0) ** 1.6)
        k += 1
    x *= np.exp(-t * 1.2)
    sand = band(RNG.standard_normal(n), 3000.0, 11000.0) * env(n, 0.01, 1.6, 3.5) * 0.12
    x = reverb(x + sand, 0.7, 0.3, 6000.0)[:n]
    return fit(fade_tail(x, 0.3), -6.0)


def win_white() -> np.ndarray:
    n = int(4.2 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for s, a, det in [(24, 0.5, 0.0), (31, 0.32, 0.7), (36, 0.22, -0.45), (43, 0.08, 0.3)]:
        fr = note(s)
        x += a * 0.5 * (np.sin(2 * np.pi * fr * t) + np.sin(2 * np.pi * (fr + det) * t))
    x *= np.clip(t / 0.35, 0, 1) * np.clip((4.2 - t) / 2.6, 0, 1) ** 1.5
    air = band(RNG.standard_normal(n), 4000.0, 12000.0) * 0.03 * np.clip((4.2 - t) / 3.5, 0, 1)
    x = reverb(x + air, 1.2, 0.35, 7000.0)[:n]
    return fit(fade_tail(x, 0.3), -9.0)


def keeper_flee_whisper() -> np.ndarray:
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    br = RNG.standard_normal(n)
    v = band(br, 500.0, 900.0, 0.12) * 0.8 + band(br, 1100.0, 1500.0, 0.1) * 0.6 + band(br, 2300.0, 3000.0, 0.1) * 0.35
    v *= np.exp(-t * 2.4) * np.clip(t / 0.02, 0, 1)
    x = v[::-1].copy()  # a breath pulled back in
    x = reverb(lowpass(x, 3200.0), 1.0, 0.4, 2000.0)[:n]
    return fit(fade_tail(x, 0.12), -8.0)


def keeper_flee_skitter() -> np.ndarray:
    n = int(0.55 * SR)
    x = np.zeros(n)
    pos = 0.0
    j = 0
    while pos < 0.48:
        i = int(pos * SR)
        ln = int(0.009 * SR)
        fr = RNG.uniform(1700.0, 3300.0)
        c = np.sin(2 * np.pi * fr * np.arange(ln) / SR) * np.exp(-np.arange(ln) / SR * 600.0)
        c += RNG.standard_normal(ln) * np.exp(-np.arange(ln) / SR * 1500.0) * 0.6
        x[i: i + ln] += c[: max(0, min(ln, n - i))] * (1.0 - 0.6 * pos / 0.5)
        pos += RNG.uniform(0.022, 0.046)
        j += 1
    x = reverb(lowpass(x, 5200.0), 0.5, 0.3, 3000.0)[:n]
    return fit(fade_tail(x, 0.05), -6.0)


def _voiced(n: int, f0: np.ndarray, form: list) -> np.ndarray:
    ph = 2 * np.pi * np.cumsum(f0) / SR
    saw = sum(np.sin(k * ph) / k for k in range(1, 24))
    return sum(band(saw, lo, hi, 0.1) * g for lo, hi, g in form)


def keeper_flee_giggle() -> np.ndarray:
    n = int(1.5 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    starts = [0.0, 0.16, 0.30, 0.46, 0.60, 0.80]
    for k, s0 in enumerate(starts):
        ln = int((0.11 + 0.02 * k) * SR)
        i = int(s0 * SR)
        f0 = np.linspace(note(10 - k * 1.3), note(7 - k * 1.6), ln) * (1.0 + 0.012 * np.sin(2 * np.pi * 31.0 * np.arange(ln) / SR))
        v = _voiced(ln, f0, [(600.0, 900.0, 1.0), (1500.0, 2100.0, 0.6), (2600.0, 3200.0, 0.3)])
        breath = band(RNG.standard_normal(ln), 1200.0, 5000.0) * 0.35
        e = np.sin(np.pi * np.arange(ln) / ln) ** 1.5
        seg = (v + breath) * e * (1.0 - 0.1 * k)
        seg *= 1.0 + 0.5 * np.sin(2 * np.pi * 47.0 * np.arange(ln) / SR)  # ring-modded: not quite a voice
        x[i: i + ln] += seg[: max(0, min(ln, n - i))]
    x = reverb(lowpass(x, 3600.0), 1.3, 0.45, 1800.0)[:n]
    return fit(fade_tail(x, 0.2), -7.0)


def keeper_flee_cry() -> np.ndarray:
    n = int(2.6 * SR)
    t = np.arange(n) / SR
    f0 = note(7) * (note(-5) / note(7)) ** (t / t[-1]) ** 0.7
    f0 = f0 * (1.0 + 0.03 * np.sin(2 * np.pi * 5.5 * t))
    v = _voiced(n, f0, [(500.0, 800.0, 1.0), (900.0, 1300.0, 0.7)])
    v2 = _voiced(n, f0 * 1.012, [(500.0, 800.0, 0.6)])
    x = (v + v2) * np.clip(t / 0.25, 0, 1) * np.clip((2.6 - t) / 1.5, 0, 1)
    x = reverb(lowpass(x, 2000.0), 2.2, 0.55, 1400.0)[:n]
    return fit(fade_tail(x, 0.4), -9.0)


SOUNDS = [win_flood, win_boom, win_crumble, win_white, keeper_flee_whisper, keeper_flee_skitter, keeper_flee_giggle, keeper_flee_cry]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    ff = imageio_ffmpeg.get_ffmpeg_exe()
    for fn in SOUNDS:
        x = fn()
        pk = 20.0 * np.log10(np.max(np.abs(x)) + 1e-12)
        rms = 20.0 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
        with tempfile.TemporaryDirectory() as td:
            wp = Path(td) / "a.wav"
            with wave.open(str(wp), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
            op = OUT / f"{fn.__name__}.ogg"
            subprocess.run([ff, "-y", "-loglevel", "error", "-i", str(wp), "-c:a", "libvorbis", "-q:a", "5", str(op)], check=True)
        print(f"{fn.__name__:22s} {len(x) / SR:4.2f} s  peak {pk:6.1f} dBFS  rms {rms:6.1f} dBFS  {op.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
