#!/usr/bin/env python3
"""Generate E harmonic minor storybook-foley + radiant SFX for Luxel Finale2: ESCAPE.
Organic foley, resonant brass/glass/stone textures, and in-key harmonic chimes (zero chiptune bleeps).
Measures RMS and peak dBFS for every clip, guarantees zero clipping, and renders an audition .m4a.
Run: /opt/homebrew/bin/python3 luxel/finale/escape/gen_audio.py
"""
from __future__ import annotations
import math
import os
import subprocess
import wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "audio")
WORK_DIR = os.path.normpath(os.path.join(HERE, "..", "..", "..", "docs", "fullgame", "opengame", "work", "finale2", "escape"))

# E harmonic minor pitches (Hz) — matches post-fusion super-lantern key (E, F#, G, A, B, C, D#)
NOTE = {
    "E1": 41.203, "B1": 61.735,
    "E2": 82.407, "F#2": 92.499, "G2": 97.999, "A2": 110.000, "B2": 123.471, "C3": 130.813, "D#3": 155.563,
    "E3": 164.814, "F#3": 184.997, "G3": 195.998, "A3": 220.000, "B3": 246.942, "C4": 261.626, "D#4": 311.127,
    "E4": 329.628, "F#4": 369.994, "G4": 391.995, "A4": 440.000, "B4": 493.883, "C5": 523.251, "D#5": 622.254,
    "E5": 659.255, "F#5": 739.989, "G5": 783.991, "A5": 880.000, "B5": 987.767, "C6": 1046.502, "D#6": 1244.508,
    "E6": 1318.510, "G6": 1567.982, "B6": 1975.533,
}


def t_arr(dur: float) -> np.ndarray:
    return np.arange(int(round(dur * SR)), dtype=np.float64) / SR


def fft_bandpass(x: np.ndarray, lo_hz: float, hi_hz: float) -> np.ndarray:
    n = len(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(x)
    mask = np.ones_like(freqs)
    if lo_hz > 1.0:
        mask *= 1.0 / np.sqrt(1.0 + (lo_hz / np.maximum(freqs, 1e-3)) ** 4)
    if hi_hz < SR * 0.49:
        mask *= 1.0 / np.sqrt(1.0 + (freqs / hi_hz) ** 4)
    return np.fft.irfft(spec * mask, n=n)


def env_ad(t: np.ndarray, a_s: float, d_s: float, curve: float = 2.0) -> np.ndarray:
    a = np.clip(t / max(a_s, 1e-4), 0.0, 1.0)
    d = np.clip(1.0 - np.maximum(0.0, t - a_s) / max(d_s, 1e-4), 0.0, 1.0) ** curve
    return a * d


def env_asr(t: np.ndarray, a_s: float, s_s: float, r_s: float) -> np.ndarray:
    a = np.clip(t / max(a_s, 1e-4), 0.0, 1.0)
    r = np.clip(1.0 - np.maximum(0.0, t - (a_s + s_s)) / max(r_s, 1e-4), 0.0, 1.0)
    return a * (r ** 1.6)


def add_at(dst: np.ndarray, src: np.ndarray, start_s: float, gain: float = 1.0) -> None:
    i0 = int(round(start_s * SR))
    if i0 >= len(dst) or i0 + len(src) <= 0:
        return
    s0 = max(0, -i0)
    d0 = max(0, i0)
    cnt = min(len(src) - s0, len(dst) - d0)
    if cnt > 0:
        dst[d0:d0 + cnt] += src[s0:s0 + cnt] * gain


def bell_tone(t: np.ndarray, f0: float, decay: float, bright: float = 0.5) -> np.ndarray:
    ratios = [(1.0, 1.0, 1.0), (2.0, 0.45 * bright, 1.4), (2.756, 0.25 * bright, 2.0), (4.07, 0.14 * bright, 2.8)]
    y = np.zeros_like(t)
    for r, amp, dr in ratios:
        y += amp * np.sin(2.0 * math.pi * f0 * r * t) * np.exp(-t * dr / max(decay, 0.02))
    return y


def chain_clink(rng: np.random.Generator, dur: float = 0.11, pitch_mul: float = 1.0) -> np.ndarray:
    t = t_arr(dur)
    y = np.zeros_like(t)
    for f, a, dec in [(1480.0, 0.42, 0.028), (2390.0, 0.35, 0.022), (3710.0, 0.24, 0.016), (5120.0, 0.15, 0.011)]:
        y += a * np.sin(2.0 * math.pi * f * pitch_mul * t + rng.uniform(0, 6.28)) * np.exp(-t / dec)
    click = fft_bandpass(rng.standard_normal(len(t)), 1600.0, 6500.0) * np.exp(-t / 0.008)
    return (y + click * 0.45) * np.clip(t / 0.002, 0.0, 1.0)


def soft_limit(x: np.ndarray, target_peak_db: float = -2.0) -> np.ndarray:
    peak = float(np.max(np.abs(x))) + 1e-9
    target = 10.0 ** (target_peak_db / 20.0)
    y = x * (target / peak)
    return np.tanh(y * 1.15) / math.tanh(1.15) * target


def save_wav(path: str, x: np.ndarray) -> tuple[float, float]:
    clipped = np.clip(x, -0.999, 0.999)
    pcm = np.round(clipped * 32767.0).astype("<i2")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    rms = 20.0 * math.log10(float(np.sqrt(np.mean(clipped ** 2))) + 1e-9)
    pk = 20.0 * math.log10(float(np.max(np.abs(clipped))) + 1e-9)
    return rms, pk


# ---- SFX generators -------------------------------------------------------------------------------------

def mk_inhale(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(1.65)
    n = rng.standard_normal(len(t))
    whoosh_lo = fft_bandpass(n, 110.0, 520.0)
    whoosh_hi = fft_bandpass(rng.standard_normal(len(t)), 480.0, 1900.0)
    swell = (t / 1.65) ** 1.45 * np.clip((1.65 - t) / 0.14, 0.0, 1.0)
    # Hollow sucking sweep (pitch pulls inward)
    f_sweep = 95.0 + 185.0 * (t / 1.65) ** 1.7
    ph = 2.0 * math.pi * np.cumsum(f_sweep) / SR
    hollow = (0.45 * np.sin(ph) + 0.22 * np.sin(2.0 * ph)) * swell
    y = (whoosh_lo * 0.72 + whoosh_hi * 0.38 * (t / 1.65)) * swell + hollow * 0.42
    # Paying-out chain links as lantern gets pulled in
    for i in range(9):
        at = 0.65 + i * 0.105
        add_at(y, chain_clink(rng, 0.09, 0.92 + 0.04 * i), at, 0.28 + 0.03 * i)
    return soft_limit(y, -3.5)


def mk_bite(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(0.75)
    # Deep jaw slam
    f_thump = 135.0 * np.exp(-t / 0.055) + 46.0
    ph = 2.0 * math.pi * np.cumsum(f_thump) / SR
    thump = np.sin(ph) * env_ad(t, 0.004, 0.26, 2.2)
    crunch = fft_bandpass(rng.standard_normal(len(t)), 350.0, 2900.0) * env_ad(t, 0.003, 0.14, 2.4)
    # Taut metallic link holding (iron ring in E3 + B3)
    ring = (bell_tone(t, NOTE["E3"] * 2.0, 0.32, 0.85) * 0.5 + bell_tone(t, NOTE["B3"] * 2.0, 0.24, 0.7) * 0.35) * np.clip(t / 0.005, 0.0, 1.0)
    y = thump * 0.95 + crunch * 0.62 + ring * 0.48
    add_at(y, chain_clink(rng, 0.14, 1.12), 0.012, 0.55)
    add_at(y, chain_clink(rng, 0.12, 1.24), 0.095, 0.35)
    return soft_limit(y, -1.8)


def mk_launch(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(1.10)
    # Violent upward rush + cloak snap
    f_rise = 72.0 + 260.0 * (t / 1.10) ** 1.3
    ph = 2.0 * math.pi * np.cumsum(f_rise) / SR
    sub = np.sin(ph) * env_ad(t, 0.03, 0.85, 1.6)
    wind = fft_bandpass(rng.standard_normal(len(t)), 160.0, 2400.0) * env_asr(t, 0.08, 0.45, 0.55)
    snap = fft_bandpass(rng.standard_normal(len(t)), 600.0, 3800.0) * env_ad(t, 0.005, 0.12, 2.5)
    y = sub * 0.72 + wind * 0.78 + snap * 0.55
    for i in range(6):
        add_at(y, chain_clink(rng, 0.09, 1.05 + 0.07 * i), 0.04 + i * 0.07, 0.36 * (1.0 - i * 0.1))
    return soft_limit(y, -2.4)


def mk_wind_loop(rng: np.random.Generator) -> np.ndarray:
    dur = 2.40
    pad = 0.35
    raw = rng.standard_normal(int(round((dur + pad) * SR)))
    lo = fft_bandpass(raw, 95.0, 420.0)
    mid = fft_bandpass(rng.standard_normal(len(raw)), 420.0, 1650.0)
    t_full = np.arange(len(raw), dtype=np.float64) / SR
    mod = 0.78 + 0.22 * np.sin(2.0 * math.pi * (t_full / dur) * 2.0)
    sig = (lo * 0.80 + mid * 0.32) * mod
    # Seamless overlap-add wrap
    n = int(round(dur * SR))
    p = len(sig) - n
    fade = 0.5 * (1.0 - np.cos(math.pi * np.arange(p) / p))
    out = sig[:n].copy()
    out[:p] = out[:p] * fade + sig[n:] * (1.0 - fade)
    return soft_limit(out, -9.5)


def mk_smash_ceiling(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(0.90)
    f = 115.0 * np.exp(-t / 0.065) + 38.0
    boom = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(t, 0.003, 0.38, 2.1)
    crack = fft_bandpass(rng.standard_normal(len(t)), 240.0, 2600.0) * env_ad(t, 0.004, 0.24, 2.2)
    rubble = fft_bandpass(rng.standard_normal(len(t)), 650.0, 4200.0) * env_ad(t, 0.06, 0.72, 1.8)
    y = boom * 1.0 + crack * 0.82 + rubble * 0.34
    for i in range(7):
        at = 0.07 + rng.uniform(0.0, 0.38)
        d = t_arr(0.09)
        chunk = fft_bandpass(rng.standard_normal(len(d)), 300.0, 1500.0) * np.exp(-d / 0.022)
        add_at(y, chunk, at, rng.uniform(0.18, 0.38))
    return soft_limit(y, -1.6)


def mk_smash_shelves(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(0.95)
    f = 130.0 * np.exp(-t / 0.05) + 52.0
    wood = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(t, 0.003, 0.22, 2.2)
    splinter = fft_bandpass(rng.standard_normal(len(t)), 420.0, 3400.0) * env_ad(t, 0.004, 0.19, 2.2)
    y = wood * 0.72 + splinter * 0.58
    # Cascading glass jar shatters tuned to E harmonic minor upper partials
    glass_notes = [NOTE["E5"], NOTE["G5"], NOTE["B5"], NOTE["D#6"], NOTE["E6"], NOTE["G6"], NOTE["B6"]]
    for i in range(18):
        at = 0.005 + (i / 18.0) ** 1.25 * 0.42 + rng.uniform(0.0, 0.03)
        gd = t_arr(0.22)
        gn = glass_notes[i % len(glass_notes)] * rng.uniform(0.985, 1.015)
        shard = (np.sin(2.0 * math.pi * gn * gd) + 0.45 * np.sin(2.0 * math.pi * gn * 1.52 * gd)) * np.exp(-gd / rng.uniform(0.035, 0.085))
        add_at(y, shard * np.clip(gd / 0.002, 0.0, 1.0), at, rng.uniform(0.10, 0.22))
    return soft_limit(y, -1.8)


def mk_smash_roots(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(0.85)
    f = 105.0 * np.exp(-t / 0.07) + 42.0
    thud = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(t, 0.004, 0.34, 2.0)
    tear = fft_bandpass(rng.standard_normal(len(t)), 180.0, 2100.0) * env_ad(t, 0.015, 0.36, 1.7)
    y = thud * 0.88 + tear * 0.68
    # Sharp woody root snaps
    for i in range(6):
        at = 0.01 + i * 0.055 + rng.uniform(0.0, 0.02)
        sd = t_arr(0.08)
        snap = fft_bandpass(rng.standard_normal(len(sd)), 950.0, 4800.0) * np.exp(-sd / 0.012)
        add_at(y, snap, at, rng.uniform(0.28, 0.48))
    return soft_limit(y, -1.8)


def mk_smash_gate(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(1.45)
    # Monumental Belfry gate blast + low bronze bell resonance + open-air wind rush
    f = 148.0 * np.exp(-t / 0.085) + 34.0
    sub = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(t, 0.003, 0.58, 1.8)
    blast = fft_bandpass(rng.standard_normal(len(t)), 160.0, 3800.0) * env_ad(t, 0.004, 0.42, 2.0)
    bell = (
        bell_tone(t, NOTE["E2"], 0.95, 0.7) * 0.45
        + bell_tone(t, NOTE["E3"], 0.80, 0.8) * 0.38
        + bell_tone(t, NOTE["B3"], 0.65, 0.7) * 0.25
        + bell_tone(t, NOTE["G4"], 0.50, 0.6) * 0.16
    ) * np.clip(t / 0.008, 0.0, 1.0)
    sky_air = fft_bandpass(rng.standard_normal(len(t)), 420.0, 2900.0) * env_asr(t, 0.14, 0.35, 0.90)
    y = sub * 1.0 + blast * 0.82 + bell * 0.62 + sky_air * 0.32
    for i in range(6):
        add_at(y, chain_clink(rng, 0.14, 0.82 + 0.09 * i), 0.02 + i * 0.05, 0.26)
    return soft_limit(y, -1.2)


def mk_pulse(rng: np.random.Generator, idx: int) -> np.ndarray:
    dur = 0.68 if idx < 3 else 0.78
    t = t_arr(dur)
    chords = {
        1: [NOTE["E4"], NOTE["B4"], NOTE["E5"]],
        2: [NOTE["G4"], NOTE["D#5"], NOTE["G5"]],
        3: [NOTE["B4"], NOTE["E5"], NOTE["G5"], NOTE["B5"]],
    }
    notes = chords[idx]
    swell = env_ad(t, 0.032, dur - 0.04, 2.3)
    tones = np.zeros_like(t)
    for k, fn in enumerate(notes):
        tones += (0.45 / (1.0 + 0.35 * k)) * bell_tone(t, fn, 0.32 + 0.08 * idx, 0.75 + 0.1 * idx)
    # Warm filtered breath/radiance pressure under the mask
    glow_air = fft_bandpass(rng.standard_normal(len(t)), 280.0 + 90.0 * idx, 2200.0 + 450.0 * idx) * env_ad(t, 0.025, 0.34, 1.8)
    f_sub = (92.0 + 20.0 * idx) * np.exp(-t / 0.075) + 46.0
    thump = np.sin(2.0 * math.pi * np.cumsum(f_sub) / SR) * env_ad(t, 0.008, 0.24, 2.2)
    # Sharp ceramic/stone mask fissure crackle
    crackle = fft_bandpass(rng.standard_normal(len(t)), 1600.0, 6200.0) * env_ad(t, 0.004, 0.16, 2.6)
    y = tones * swell * (0.62 + 0.12 * idx) + glow_air * (0.34 + 0.08 * idx) + thump * (0.65 + 0.10 * idx) + crackle * (0.28 + 0.10 * idx)
    return soft_limit(y, -2.5 + 0.4 * (idx - 1))


def mk_cough(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(1.05)
    # Explosive expulsion + glowing Pip-lime lantern launch shimmer
    f_heave = 165.0 * np.exp(-t / 0.075) + 44.0
    heave = np.sin(2.0 * math.pi * np.cumsum(f_heave) / SR) * env_ad(t, 0.005, 0.36, 2.0)
    spit = fft_bandpass(rng.standard_normal(len(t)), 260.0, 3200.0) * env_ad(t, 0.006, 0.28, 2.1)
    # Rising radiant chime as super lantern rockets free
    shimmer = np.zeros_like(t)
    for k, fn in enumerate([NOTE["E5"], NOTE["G5"], NOTE["B5"], NOTE["E6"]]):
        at = 0.02 + k * 0.032
        dt_s = np.maximum(0.0, t - at)
        m = (t >= at).astype(np.float64)
        shimmer += m * 0.32 * bell_tone(dt_s, fn, 0.45, 0.9) * np.clip(dt_s / 0.004, 0.0, 1.0)
    y = heave * 0.95 + spit * 0.74 + shimmer * 0.62
    return soft_limit(y, -1.5)


def mk_reel(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(0.92)
    y = np.zeros_like(t)
    # Rapid metallic chain links reeling inward (accelerating up to catch at 0.56 s)
    for i in range(11):
        u = i / 10.0
        at = u * 0.52
        add_at(y, chain_clink(rng, 0.085, 0.95 + 0.35 * u), at, 0.24 + 0.16 * u)
    # Solid catch impact + warm golden lantern snap at 0.55 s
    cd = t_arr(0.36)
    catch_thump = np.sin(2.0 * math.pi * (120.0 * np.exp(-cd / 0.035) + 64.0) * cd) * env_ad(cd, 0.003, 0.14, 2.4)
    catch_chime = (bell_tone(cd, NOTE["B4"], 0.28, 0.7) * 0.5 + bell_tone(cd, NOTE["E5"], 0.34, 0.85) * 0.6) * np.clip(cd / 0.003, 0.0, 1.0)
    add_at(y, catch_thump * 0.75 + catch_chime * 0.65, 0.55, 1.0)
    return soft_limit(y, -2.0)


def mk_wingbeat(rng: np.random.Generator) -> np.ndarray:
    t = t_arr(1.45)
    # Soft feathery unfurl (0.0..0.16s) -> deep velvety moth downstroke whoosh (0.14..0.72s) -> soaring lift shimmer
    unfurl = fft_bandpass(rng.standard_normal(len(t)), 700.0, 3400.0) * env_ad(t, 0.035, 0.20, 1.8) * 0.42
    t_air = np.maximum(0.0, t - 0.11)
    m_air = (t >= 0.11).astype(np.float64)
    # Velvety wing downstroke: warm low-mid air displacement (feels like wide moth wings catching night wind)
    f_air = 112.0 * np.exp(-t_air / 0.16) + 46.0
    whoosh_lo = fft_bandpass(rng.standard_normal(len(t)), 85.0, 480.0) * env_ad(t_air, 0.045, 0.44, 1.8) * m_air
    whoosh_hi = fft_bandpass(rng.standard_normal(len(t)), 480.0, 1650.0) * env_ad(t_air, 0.055, 0.36, 1.9) * m_air
    thrum = np.sin(2.0 * math.pi * np.cumsum(f_air) / SR) * env_ad(t_air, 0.035, 0.32, 2.0) * m_air
    # Radiant uplifting chime arpeggio (E4 -> B4 -> E5 -> G5 -> B5)
    chime = np.zeros_like(t)
    for k, fn in enumerate([NOTE["E4"], NOTE["B4"], NOTE["E5"], NOTE["G5"], NOTE["B5"]]):
        at = 0.16 + k * 0.048
        dt_s = np.maximum(0.0, t - at)
        m = (t >= at).astype(np.float64)
        chime += m * (0.24 / (1.0 + 0.14 * k)) * bell_tone(dt_s, fn, 0.78, 0.72) * np.clip(dt_s / 0.008, 0.0, 1.0)
    y = unfurl + whoosh_lo * 1.15 + whoosh_hi * 0.55 + thrum * 0.72 + chime * 0.56
    return soft_limit(y, -2.0)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(WORK_DIR, exist_ok=True)
    rng = np.random.default_rng(20261217)

    clips = {
        "escape_inhale": mk_inhale(rng),
        "escape_bite": mk_bite(rng),
        "escape_launch": mk_launch(rng),
        "escape_wind_loop": mk_wind_loop(rng),
        "escape_smash_ceiling": mk_smash_ceiling(rng),
        "escape_smash_shelves": mk_smash_shelves(rng),
        "escape_smash_roots": mk_smash_roots(rng),
        "escape_smash_gate": mk_smash_gate(rng),
        "escape_pulse_1": mk_pulse(rng, 1),
        "escape_pulse_2": mk_pulse(rng, 2),
        "escape_pulse_3": mk_pulse(rng, 3),
        "escape_cough": mk_cough(rng),
        "escape_reel": mk_reel(rng),
        "escape_wingbeat": mk_wingbeat(rng),
    }

    print("Generated luxel/finale/escape/audio/*.wav:")
    for name, data in clips.items():
        p = os.path.join(OUT_DIR, f"{name}.wav")
        rms, pk = save_wav(p, data)
        print(f"  {name:22s}  {len(data)/SR:4.2f}s  RMS {rms:6.1f} dBFS  Peak {pk:5.1f} dBFS")

    # Render chronological 13.0 s audition mix matching exact LxEscape timeline
    mix = np.zeros(int(round(13.2 * SR)), dtype=np.float64)
    # Wind loop bed across the shaft ride (2.95..7.90s)
    w_clip = clips["escape_wind_loop"]
    w_len = len(w_clip)
    t_mix = np.arange(len(mix), dtype=np.float64) / SR
    wind_env = np.clip((t_mix - 2.85) / 0.55, 0.0, 1.0) * np.clip((8.30 - t_mix) / 1.10, 0.0, 1.0)
    wind_tiled = np.resize(w_clip, len(mix))
    mix += wind_tiled * wind_env * 0.58

    timeline = [
        (0.20, "escape_inhale", 0.85),
        (1.72, "escape_bite", 1.00),
        (2.85, "escape_launch", 0.92),
        (3.79, "escape_smash_ceiling", 0.95),
        (4.78, "escape_smash_shelves", 0.95),
        (5.77, "escape_smash_roots", 0.95),
        (6.73, "escape_smash_gate", 1.00),
        (8.31, "escape_pulse_1", 0.86),
        (9.16, "escape_pulse_2", 0.92),
        (9.90, "escape_pulse_3", 0.98),
        (10.43, "escape_cough", 1.00),
        (10.80, "escape_reel", 0.92),
        (11.56, "escape_wingbeat", 0.96),
    ]
    for at, name, g in timeline:
        add_at(mix, clips[name], at, g)

    mix_lim = soft_limit(mix, -1.5)
    wav_mix = os.path.join(WORK_DIR, "escape_sfx_audition.wav")
    m4a_mix = os.path.join(WORK_DIR, "escape_sfx_audition.m4a")
    m_rms, m_pk = save_wav(wav_mix, mix_lim)
    print(f"Audition mix: {wav_mix}  RMS {m_rms:5.1f} dBFS  Peak {m_pk:5.1f} dBFS")
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "192000", wav_mix, m4a_mix], check=True)
    os.remove(wav_mix)
    print(f"Audition m4a: {m4a_mix}")


if __name__ == "__main__":
    main()
