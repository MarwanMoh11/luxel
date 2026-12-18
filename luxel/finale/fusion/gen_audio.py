#!/usr/bin/env python3
"""Generate D harmonic minor SFX for Luxel Finale: FUSION.
Warm storybook / lantern-bell / crystalline timbres — no chiptune bleeps.
Measures RMS and peak dBFS for every clip, zero clipping, and renders an audition .m4a via afconvert.
Run: /opt/homebrew/bin/python3 luxel/finale/fusion/gen_audio.py
"""
from __future__ import annotations
import math
import os
import subprocess
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio")

# D harmonic minor pitches (Hz)
NOTE = {
    "D2": 73.416, "A2": 110.000, "Bb2": 116.541, "C#3": 138.591,
    "D3": 146.832, "E3": 164.814, "F3": 174.614, "G3": 195.998, "A3": 220.000, "Bb3": 233.082, "C#4": 277.183,
    "D4": 293.665, "E4": 329.628, "F4": 349.228, "G4": 391.995, "A4": 440.000, "Bb4": 466.164, "C#5": 554.365,
    "D5": 587.330, "E5": 659.255, "F5": 698.456, "G5": 783.991, "A5": 880.000, "Bb5": 932.328, "C#6": 1108.731,
    "D6": 1174.659, "F#5": 739.989, "F#4": 369.994,
}


def t_arr(dur: float) -> np.ndarray:
    return np.arange(int(round(dur * SR)), dtype=np.float64) / SR


def env_ad(n: int, a_s: float, d_s: float, curve: float = 2.0) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    a = np.clip(t / max(a_s, 1e-4), 0.0, 1.0)
    d = np.clip(1.0 - np.maximum(0.0, t - a_s) / max(d_s, 1e-4), 0.0, 1.0) ** curve
    return a * d


def lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    rc = 1.0 / (2.0 * math.pi * max(cutoff_hz, 20.0))
    dt = 1.0 / SR
    alpha = dt / (rc + dt)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return x - lowpass(x, cutoff_hz)


def bell_tone(t: np.ndarray, f0: float, decay: float = 0.6, bright: float = 0.45) -> np.ndarray:
    """Warm lantern-glass / celesta bell harmonic stack."""
    partials = [
        (1.0, 1.0, decay),
        (2.0, 0.36 * bright, decay * 0.62),
        (2.756, 0.22 * bright, decay * 0.42),
        (4.0, 0.14 * bright, decay * 0.28),
        (5.404, 0.07 * bright, decay * 0.18),
    ]
    out = np.zeros_like(t)
    for ratio, amp, dec in partials:
        if f0 * ratio < SR * 0.42:
            out += amp * np.sin(2.0 * math.pi * f0 * ratio * t) * np.exp(-t / max(dec, 0.01))
    attack = np.clip(t / 0.004, 0.0, 1.0)
    return out * attack


def warm_pad_chord(t: np.ndarray, freqs: list[float], attack: float, release: float) -> np.ndarray:
    out = np.zeros_like(t)
    for idx, f in enumerate(freqs):
        det = 1.0 + 0.0025 * (1 if idx % 2 == 0 else -1)
        out += 0.55 * np.sin(2.0 * math.pi * f * t)
        out += 0.30 * np.sin(2.0 * math.pi * f * det * t)
        out += 0.15 * np.sin(2.0 * math.pi * f * 2.0 * t) * np.exp(-t * 0.8)
    dur = len(t) / SR
    e_in = np.clip(t / max(attack, 0.005), 0.0, 1.0) ** 1.4
    e_out = np.clip((dur - t) / max(release, 0.01), 0.0, 1.0) ** 1.6
    return out * e_in * e_out / max(len(freqs), 1)


def filtered_noise(n: int, lo_hz: float, hi_hz: float, seed: int = 1) -> np.ndarray:
    rng = np.random.default_rng(seed)
    raw = rng.standard_normal(n)
    x = lowpass(raw, hi_hz)
    if lo_hz > 25.0:
        x = highpass(x, lo_hz)
    mx = np.max(np.abs(x)) + 1e-9
    return x / mx


def normalize(x: np.ndarray, target_dbfs: float = -3.0) -> np.ndarray:
    # Gentle saturation for organic warmth, then scale to exact peak dBFS
    x = np.tanh(x * 1.15) / math.tanh(1.15)
    # Short anti-click fade on start/end
    f_n = min(128, len(x) // 8)
    if f_n > 2:
        x[:f_n] *= np.linspace(0.0, 1.0, f_n)
        x[-f_n:] *= np.linspace(1.0, 0.0, f_n)
    peak = float(np.max(np.abs(x))) + 1e-12
    target = 10.0 ** (target_dbfs / 20.0)
    return x * (target / peak)


def save_wav(path: str, x: np.ndarray) -> tuple[float, float]:
    peak = float(np.max(np.abs(x))) + 1e-12
    rms = float(np.sqrt(np.mean(x * x))) + 1e-12
    peak_db = 20.0 * math.log10(peak)
    rms_db = 20.0 * math.log10(rms)
    pcm = np.clip(np.round(x * 32767.0), -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    return peak_db, rms_db


# ---- Individual SFX synthesizers (D harmonic minor) ----

def sfx_fusion_look() -> np.ndarray:
    """Pip's tender questioning two-note chirp (A4 -> D5), warm firefly flute-bell."""
    dur = 0.52
    t = t_arr(dur)
    out = np.zeros_like(t)
    # Note 1: A4 gentle upward bend
    f1 = NOTE["A4"] * (1.0 + 0.04 * np.sin(np.pi * np.clip(t / 0.16, 0.0, 1.0)))
    ph1 = 2.0 * math.pi * np.cumsum(f1) / SR
    out += (0.7 * np.sin(ph1) + 0.25 * np.sin(2.0 * ph1)) * env_ad(len(t), 0.012, 0.17, 1.8)
    # Note 2: D5 crystalline bell-flute starting at 0.14s
    s2 = int(0.14 * SR)
    t2 = t_arr(dur - 0.14)
    n2 = bell_tone(t2, NOTE["D5"], decay=0.22, bright=0.55) + 0.35 * bell_tone(t2, NOTE["A5"], decay=0.14, bright=0.3)
    out[s2:s2 + len(n2)] += n2 * 0.9
    return normalize(out, -4.5)


def sfx_fusion_dive() -> np.ndarray:
    """Ascending D-harmonic-minor harp sweep + airy wing whoosh as Pip streaks into the lantern."""
    dur = 0.95
    t = t_arr(dur)
    out = np.zeros_like(t)
    arp = ["D4", "F4", "A4", "C#5", "D5", "F5", "A5"]
    for i, nm in enumerate(arp):
        s = int(i * 0.095 * SR)
        seg_t = t_arr(dur - i * 0.095)
        tone = bell_tone(seg_t, NOTE[nm], decay=0.26, bright=0.65)
        out[s:s + len(tone)] += tone * (0.45 + 0.08 * i)
    whoosh = filtered_noise(len(t), 350.0, 2200.0, seed=11) * np.sin(math.pi * t / dur) ** 1.5
    out += whoosh * 0.22
    return normalize(out, -3.5)


def sfx_fusion_crack() -> np.ndarray:
    """Crystalline lime-gold light fissures spreading across glass (D5-F5-A5-C#6)."""
    dur = 0.72
    t = t_arr(dur)
    out = np.zeros_like(t)
    notes = [("D5", 0.00), ("A5", 0.06), ("C#6", 0.13), ("F5", 0.21), ("D6", 0.29), ("A5", 0.40)]
    for nm, off in notes:
        s = int(off * SR)
        seg = t_arr(dur - off)
        out[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.20, bright=0.85) * 0.55
    crackle = filtered_noise(len(t), 1800.0, 6500.0, seed=17) * env_ad(len(t), 0.02, 0.65, 2.2)
    out += crackle * 0.18
    return normalize(out, -4.0)


def sfx_fusion_heartbeat() -> np.ndarray:
    """Deep resonant sub-bell + timpani heartbeat in D2+A2."""
    dur = 0.68
    t = t_arr(dur)
    # Pitch drop from 92Hz -> D2 (73.4Hz)
    f_sub = NOTE["D2"] + 28.0 * np.exp(-t / 0.045)
    ph = 2.0 * math.pi * np.cumsum(f_sub) / SR
    sub = np.sin(ph) * env_ad(len(t), 0.008, 0.52, 2.2)
    # Warm resonant D3+A3 bell undertone
    body = 0.45 * bell_tone(t, NOTE["D3"], decay=0.38, bright=0.3) + 0.28 * bell_tone(t, NOTE["A3"], decay=0.28, bright=0.25)
    # Second soft echo thump at 0.16s (lub-DUB)
    s2 = int(0.16 * SR)
    t2 = t_arr(dur - 0.16)
    f2 = NOTE["D2"] * 1.12 + 22.0 * np.exp(-t2 / 0.035)
    ph2 = 2.0 * math.pi * np.cumsum(f2) / SR
    dub = np.sin(ph2) * env_ad(len(t2), 0.006, 0.40, 2.4) * 0.72
    out = sub * 0.95 + body * 0.45
    out[s2:s2 + len(dub)] += dub
    return normalize(out, -2.5)


def sfx_fusion_rebirth() -> np.ndarray:
    """Radiant rebirth burst: sub impact + blooming D-major/harmonic triumph chord + chime cascade."""
    dur = 1.85
    t = t_arr(dur)
    # Sub boom
    f_sub = NOTE["D2"] + 45.0 * np.exp(-t / 0.06)
    sub = np.sin(2.0 * math.pi * np.cumsum(f_sub) / SR) * env_ad(len(t), 0.006, 0.85, 2.0)
    # Warm radiant chord (D3, A3, D4, F#4, A4, D5 — triumphant Picardy glow!)
    chord = warm_pad_chord(t, [NOTE["D3"], NOTE["A3"], NOTE["D4"], NOTE["F#4"], NOTE["A4"], NOTE["D5"]], 0.04, 1.35)
    # Sparkling bell burst
    sparks = np.zeros_like(t)
    for i, nm in enumerate(["D5", "A5", "D6", "F#5", "A5", "D6"]):
        s = int((0.02 + i * 0.055) * SR)
        seg = t_arr(dur - (0.02 + i * 0.055))
        sparks[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.55, bright=0.75) * 0.38
    air = filtered_noise(len(t), 400.0, 4800.0, seed=23) * env_ad(len(t), 0.015, 0.55, 2.4) * 0.25
    out = sub * 0.65 + chord * 1.1 + sparks * 0.7 + air
    return normalize(out, -2.0)


def sfx_super_bolt() -> np.ndarray:
    """Punchy crisp solar-lime spread bolt shot (D5->A4 chirp + soft snap)."""
    dur = 0.16
    t = t_arr(dur)
    f = NOTE["D5"] * (0.68 + 0.52 * np.exp(-t / 0.028))
    ph = 2.0 * math.pi * np.cumsum(f) / SR
    core = (0.7 * np.sin(ph) + 0.3 * np.sin(2.0 * ph)) * env_ad(len(t), 0.003, 0.14, 2.4)
    chime = bell_tone(t, NOTE["A5"], decay=0.06, bright=0.5) * 0.35
    snap = filtered_noise(len(t), 900.0, 4200.0, seed=31) * env_ad(len(t), 0.002, 0.045, 3.0) * 0.28
    return normalize(core + chime + snap, -4.5)


def sfx_super_explode() -> np.ndarray:
    """Joyful punchy micro-explosion on bolt hit (D3 thump + lime sparkle pop)."""
    dur = 0.24
    t = t_arr(dur)
    f = NOTE["D3"] * (0.65 + 0.85 * np.exp(-t / 0.032))
    thump = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(len(t), 0.003, 0.18, 2.2)
    burst = filtered_noise(len(t), 220.0, 2800.0, seed=37) * env_ad(len(t), 0.004, 0.14, 2.5) * 0.45
    ping = bell_tone(t, NOTE["A4"], decay=0.09, bright=0.6) * 0.38
    return normalize(thump * 0.85 + burst + ping, -3.5)


def sfx_sun_throw() -> np.ndarray:
    """Spinning solar whoosh + bell harmonic on RMB sun bomb throw."""
    dur = 0.36
    t = t_arr(dur)
    wob = 1.0 + 0.12 * np.sin(2.0 * math.pi * 16.0 * t)
    f = (NOTE["D4"] + (NOTE["A4"] - NOTE["D4"]) * np.clip(t / 0.22, 0.0, 1.0)) * wob
    ph = 2.0 * math.pi * np.cumsum(f) / SR
    tone = (0.65 * np.sin(ph) + 0.25 * np.sin(2.0 * ph)) * env_ad(len(t), 0.01, 0.32, 1.8)
    whoosh = filtered_noise(len(t), 300.0, 2600.0, seed=41) * env_ad(len(t), 0.02, 0.30, 1.7) * 0.42
    ring = bell_tone(t, NOTE["D5"], decay=0.22, bright=0.6) * 0.4
    return normalize(tone * 0.75 + whoosh + ring, -3.0)


def sfx_sun_detonate() -> np.ndarray:
    """Massive resonant solar detonation boom + descending D harmonic minor bell tail."""
    dur = 0.78
    t = t_arr(dur)
    f = NOTE["D2"] * (0.85 + 1.45 * np.exp(-t / 0.055))
    boom = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(len(t), 0.005, 0.56, 2.0)
    roar = filtered_noise(len(t), 120.0, 2400.0, seed=43) * env_ad(len(t), 0.008, 0.46, 2.3) * 0.55
    bell = (
        0.55 * bell_tone(t, NOTE["D4"], decay=0.45, bright=0.65)
        + 0.40 * bell_tone(t, NOTE["A4"], decay=0.38, bright=0.65)
        + 0.30 * bell_tone(t, NOTE["F4"], decay=0.32, bright=0.55)
    )
    return normalize(boom * 0.95 + roar + bell * 0.65, -2.0)


def sfx_sun_swallow_boom() -> np.ndarray:
    """Deep muffled internal detonation when the Keeper swallows the Sun Bomb: gut-punch + bell crack!"""
    dur = 0.92
    t = t_arr(dur)
    # Brief tension swell (0..0.08s) then massive sub-bell rupture
    f = NOTE["D2"] * (0.72 + 1.8 * np.exp(-t / 0.07))
    sub = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(len(t), 0.012, 0.75, 1.8)
    rumble = filtered_noise(len(t), 65.0, 950.0, seed=47) * env_ad(len(t), 0.015, 0.68, 2.0) * 0.65
    # Cracked bronze bell resonance (D3 + C#4 + A4)
    crack = (
        0.55 * bell_tone(t, NOTE["D3"], decay=0.60, bright=0.8)
        + 0.40 * bell_tone(t, NOTE["A3"], decay=0.50, bright=0.75)
        + 0.35 * bell_tone(t, NOTE["D5"], decay=0.38, bright=0.9)
    )
    return normalize(sub * 1.05 + rumble + crack * 0.65, -1.8)


def sfx_dash_fire() -> np.ndarray:
    """Ignited solar fire-trail dash whoosh."""
    dur = 0.28
    t = t_arr(dur)
    whoosh = filtered_noise(len(t), 320.0, 3400.0, seed=53) * env_ad(len(t), 0.012, 0.24, 2.0)
    f = NOTE["A3"] * (1.0 + 0.65 * np.exp(-t / 0.06))
    ign = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(len(t), 0.005, 0.16, 2.2) * 0.55
    sp = bell_tone(t, NOTE["D5"], decay=0.12, bright=0.55) * 0.35
    return normalize(whoosh * 0.75 + ign + sp, -3.5)


def sfx_nova_charge() -> np.ndarray:
    """Short dramatic rising crystalline swell (0.22 s) before Pip-Solar Nova."""
    dur = 0.24
    t = t_arr(dur)
    u = t / dur
    f1 = NOTE["D4"] * (1.0 + 1.0 * (u ** 1.7))
    f2 = NOTE["A4"] * (1.0 + 0.5 * (u ** 1.7))
    ph1 = 2.0 * math.pi * np.cumsum(f1) / SR
    ph2 = 2.0 * math.pi * np.cumsum(f2) / SR
    env = (u ** 1.3) * np.clip((dur - t) / 0.015, 0.0, 1.0)
    out = (0.6 * np.sin(ph1) + 0.4 * np.sin(ph2)) * env
    air = filtered_noise(len(t), 700.0, 3800.0, seed=59) * env * 0.25
    return normalize(out + air, -4.0)


def sfx_nova_release() -> np.ndarray:
    """Grand radial solar nova release chord in D harmonic minor."""
    dur = 0.96
    t = t_arr(dur)
    f = NOTE["D2"] * (0.9 + 1.4 * np.exp(-t / 0.055))
    sub = np.sin(2.0 * math.pi * np.cumsum(f) / SR) * env_ad(len(t), 0.005, 0.62, 2.0)
    chord = (
        bell_tone(t, NOTE["D4"], decay=0.55, bright=0.75)
        + 0.75 * bell_tone(t, NOTE["F4"], decay=0.48, bright=0.70)
        + 0.85 * bell_tone(t, NOTE["A4"], decay=0.52, bright=0.75)
        + 0.65 * bell_tone(t, NOTE["D5"], decay=0.58, bright=0.80)
        + 0.40 * bell_tone(t, NOTE["A5"], decay=0.42, bright=0.65)
    ) * 0.45
    whoosh = filtered_noise(len(t), 260.0, 4200.0, seed=61) * env_ad(len(t), 0.008, 0.45, 2.3) * 0.42
    return normalize(sub * 0.85 + chord + whoosh, -2.0)


def sfx_comet_launch() -> np.ndarray:
    """Cascading 3-note Pip-lime comet launch harp chimes (D5-F5-A5)."""
    dur = 0.34
    t = t_arr(dur)
    out = np.zeros_like(t)
    for i, nm in enumerate(["D5", "F5", "A5"]):
        s = int(i * 0.045 * SR)
        seg = t_arr(dur - i * 0.045)
        out[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.17, bright=0.72) * 0.6
    return normalize(out, -4.0)


def sfx_pickup_knock() -> np.ndarray:
    """Bright sparkling D5->A5 chime when a swallowed light orb pops out or is collected."""
    dur = 0.28
    t = t_arr(dur)
    out = bell_tone(t, NOTE["D5"], decay=0.14, bright=0.75) * 0.65
    s2 = int(0.055 * SR)
    seg = t_arr(dur - 0.055)
    out[s2:s2 + len(seg)] += bell_tone(seg, NOTE["A5"], decay=0.18, bright=0.85) * 0.75
    return normalize(out, -4.5)


def sfx_beam_loop() -> np.ndarray:
    """Seamless 1.0 s loopable solar-lime beam hum in D3 + A3 + D4."""
    dur = 1.0
    t = t_arr(dur)
    # Exact integer cycles in 1.0s for clickless looping!
    f1 = round(NOTE["D3"])     # 147 Hz
    f2 = round(NOTE["A3"])     # 220 Hz
    f3 = round(NOTE["D4"])     # 294 Hz
    f4 = round(NOTE["A4"])     # 440 Hz
    mod = 1.0 + 0.12 * np.sin(2.0 * math.pi * 6.0 * t)
    hum = (
        0.50 * np.sin(2.0 * math.pi * f1 * t)
        + 0.38 * np.sin(2.0 * math.pi * f2 * t)
        + 0.28 * np.sin(2.0 * math.pi * f3 * t) * mod
        + 0.16 * np.sin(2.0 * math.pi * f4 * t) * (1.0 + 0.15 * np.sin(2.0 * math.pi * 9.0 * t))
    )
    # Crossfaded noise bed for airy solar plasma texture
    rng = np.random.default_rng(71)
    raw = rng.standard_normal(len(t) * 2)
    tex = highpass(lowpass(raw, 2800.0), 600.0)
    a = tex[:len(t)]
    b = tex[len(t):]
    xf = np.linspace(0.0, 1.0, len(t))
    loop_tex = a * np.cos(xf * math.pi * 0.5) + b * np.sin(xf * math.pi * 0.5)
    loop_tex /= (np.max(np.abs(loop_tex)) + 1e-9)
    out = hum * 0.8 + loop_tex * 0.16
    # Normalize without edge fade so loop stays seamless!
    out = np.tanh(out * 1.1) / math.tanh(1.1)
    peak = float(np.max(np.abs(out))) + 1e-12
    target = 10.0 ** (-5.0 / 20.0)
    return out * (target / peak)


def sfx_fusion_gutter() -> np.ndarray:
    """Lantern flame guttering: sputtering warm ember crackle + soft descending glass sigh."""
    dur = 0.60
    t = t_arr(dur)
    f_drop = NOTE["A4"] * np.exp(-t * 0.55)
    sigh = np.sin(2.0 * math.pi * np.cumsum(f_drop) / SR) * env_ad(len(t), 0.04, 0.50, 1.8) * 0.35
    # Crackle bursts of ember noise
    crackle = filtered_noise(len(t), 700.0, 3600.0, seed=101)
    gate = (
        np.exp(-((t - 0.06) / 0.025) ** 2) * 0.9
        + np.exp(-((t - 0.19) / 0.022) ** 2) * 0.75
        + np.exp(-((t - 0.34) / 0.032) ** 2) * 0.55
    )
    low_rumble = filtered_noise(len(t), 60.0, 320.0, seed=102) * env_ad(len(t), 0.03, 0.48, 1.5) * 0.45
    return normalize(sigh + crackle * gate * 0.75 + low_rumble, -3.5)


def sfx_fusion_flash() -> np.ndarray:
    """Pip's bright decision flash: crisp crystalline celesta twinkle + warm glass answer."""
    dur = 0.48
    t = t_arr(dur)
    out = bell_tone(t, NOTE["A5"], decay=0.22, bright=0.82) * 0.62
    s2 = int(0.055 * SR)
    seg = t_arr(dur - 0.055)
    out[s2:s2 + len(seg)] += bell_tone(seg, NOTE["D6"], decay=0.24, bright=0.72) * 0.52
    out += warm_pad_chord(t, [NOTE["D4"], NOTE["A4"]], 0.03, 0.35) * 0.25
    return normalize(out, -3.5)


def sfx_fusion_shutter() -> np.ndarray:
    """Brass lantern shutters sliding open/shut: resonant metallic slide + warm brass latch click."""
    dur = 0.52
    t = t_arr(dur)
    # Metallic brass slide (band-limited noise + resonant brass overtones)
    slide_n = filtered_noise(len(t), 900.0, 4200.0, seed=105) * env_ad(len(t), 0.05, 0.30, 1.6) * 0.42
    brass_ring = (
        bell_tone(t, NOTE["D4"] * 1.5, decay=0.18, bright=0.65) * 0.40
        + bell_tone(t, NOTE["A4"] * 2.0, decay=0.14, bright=0.55) * 0.28
    )
    # Crisp latch click at 0.32 s
    click = np.zeros_like(t)
    s_c = int(0.30 * SR)
    seg_c = t_arr(dur - 0.30)
    click[s_c:s_c + len(seg_c)] = (
        bell_tone(seg_c, NOTE["D5"], decay=0.09, bright=0.90) * 0.55
        + filtered_noise(len(seg_c), 1400.0, 5200.0, seed=106) * env_ad(len(seg_c), 0.002, 0.045, 2.5) * 0.50
    )
    return normalize(slide_n + brass_ring + click, -3.2)


def sfx_fusion_heat_push() -> np.ndarray:
    """Roaring ember flare inside the lantern throwing Pip back."""
    dur = 0.65
    t = t_arr(dur)
    # Low warm furnace punch + rising flame whoosh
    f_sub = 135.0 * np.exp(-t * 3.8) + 52.0
    sub = np.sin(2.0 * math.pi * np.cumsum(f_sub) / SR) * env_ad(len(t), 0.015, 0.42, 1.8) * 0.78
    flame = filtered_noise(len(t), 220.0, 2600.0, seed=111) * env_ad(len(t), 0.035, 0.52, 1.5) * 0.72
    sizzle = filtered_noise(len(t), 2200.0, 6200.0, seed=112) * env_ad(len(t), 0.015, 0.25, 2.0) * 0.32
    brass_thrum = bell_tone(t, NOTE["D3"], decay=0.35, bright=0.35) * 0.38
    return normalize(sub + flame + sizzle + brass_thrum, -2.5)


def sfx_fusion_burst_scatter() -> np.ndarray:
    """Massive radiant shockwave bursting out of the winged lantern to scatter the brood (E minor / D harmonic lift)."""
    dur = 1.25
    t = t_arr(dur)
    # Deep resonant impact drop
    f_sub = 165.0 * np.exp(-t * 4.5) + 46.0
    sub = np.sin(2.0 * math.pi * np.cumsum(f_sub) / SR) * env_ad(len(t), 0.008, 0.85, 1.8) * 0.85
    # Radiant open fifth + bell shimmer (D4-A4-D5-F5-A5)
    chord = warm_pad_chord(t, [NOTE["D4"], NOTE["A4"], NOTE["D5"], NOTE["A5"]], 0.02, 1.05) * 0.70
    shimmer = np.zeros_like(t)
    for i, nm in enumerate(["D5", "F5", "A5", "D6"]):
        s = int(i * 0.032 * SR)
        seg = t_arr(dur - i * 0.032)
        shimmer[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.65, bright=0.85) * 0.40
    whoosh = filtered_noise(len(t), 300.0, 4800.0, seed=120) * env_ad(len(t), 0.015, 0.65, 1.9) * 0.55
    return normalize(sub + chord + shimmer + whoosh, -2.0)


def sfx_release_dim() -> np.ndarray:
    """Tender descending chime sigh as the winged lantern fades back to its ordinary glow."""
    dur = 1.05
    t = t_arr(dur)
    out = warm_pad_chord(t, [NOTE["A4"], NOTE["F4"], NOTE["D4"]], 0.08, 0.88) * 0.55
    # Gentle descending 3-note glass sigh (A5 -> F5 -> D5)
    for i, nm in enumerate(["A5", "F5", "D5"]):
        s = int(i * 0.16 * SR)
        seg = t_arr(dur - i * 0.16)
        out[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.45, bright=0.42) * 0.36
    air = filtered_noise(len(t), 350.0, 1600.0, seed=130) * env_ad(len(t), 0.12, 0.78, 1.8) * 0.18
    return normalize(out + air, -4.5)


def sfx_release_tumble() -> np.ndarray:
    """Fragile fluttering stumble + tiny crystal shard scatter as hurt Pip tumbles from the lantern."""
    dur = 0.75
    t = t_arr(dur)
    # Soft uneven wing flutters
    flut = filtered_noise(len(t), 500.0, 2400.0, seed=131)
    env_f = (
        np.exp(-((t - 0.09) / 0.035) ** 2) * 0.75
        + np.exp(-((t - 0.24) / 0.042) ** 2) * 0.50
        + np.exp(-((t - 0.44) / 0.055) ** 2) * 0.25
    )
    # Tiny fragile falling glass glints (F5 -> E5 -> D5)
    glints = np.zeros_like(t)
    for i, nm in enumerate(["F5", "E5", "D5"]):
        s = int((0.04 + i * 0.11) * SR)
        seg = t_arr(dur - (0.04 + i * 0.11))
        glints[s:s + len(seg)] += bell_tone(seg, NOTE[nm], decay=0.22, bright=0.55) * (0.42 - i * 0.08)
    return normalize(flut * env_f * 0.55 + glints, -4.5)


def sfx_release_catch() -> np.ndarray:
    """Soft warm cloth catch + quiet tender D-minor cradle dyad (D4 + F4)."""
    dur = 0.65
    t = t_arr(dur)
    cloth = filtered_noise(len(t), 120.0, 950.0, seed=132) * env_ad(len(t), 0.018, 0.16, 2.2) * 0.58
    dyad = warm_pad_chord(t, [NOTE["D4"], NOTE["F4"], NOTE["A4"]], 0.04, 0.55) * 0.52
    chime = bell_tone(t, NOTE["D5"], decay=0.35, bright=0.30) * 0.24
    return normalize(cloth + dyad + chime, -5.0)


def sfx_release_pulse() -> np.ndarray:
    """One small, quiet living heartbeat + warm lime-cream celesta glint in Wick's hands."""
    dur = 0.85
    t = t_arr(dur)
    hb = np.sin(2.0 * math.pi * 68.0 * t) * np.exp(-((t - 0.12) / 0.07) ** 2) * 0.42
    hb += np.sin(2.0 * math.pi * 58.0 * t) * np.exp(-((t - 0.30) / 0.09) ** 2) * 0.32
    glint = np.zeros_like(t)
    s1 = int(0.10 * SR)
    seg1 = t_arr(dur - 0.10)
    glint[s1:s1 + len(seg1)] += bell_tone(seg1, NOTE["A5"], decay=0.55, bright=0.45) * 0.42
    glint[s1:s1 + len(seg1)] += warm_pad_chord(seg1, [NOTE["D4"], NOTE["A4"]], 0.06, 0.62) * 0.35
    return normalize(hb + glint, -5.0)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    builders = [
        ("fusion_look", sfx_fusion_look),
        ("fusion_dive", sfx_fusion_dive),
        ("fusion_crack", sfx_fusion_crack),
        ("fusion_heartbeat", sfx_fusion_heartbeat),
        ("fusion_rebirth", sfx_fusion_rebirth),
        ("fusion_gutter", sfx_fusion_gutter),
        ("fusion_flash", sfx_fusion_flash),
        ("fusion_shutter", sfx_fusion_shutter),
        ("fusion_heat_push", sfx_fusion_heat_push),
        ("fusion_burst_scatter", sfx_fusion_burst_scatter),
        ("release_dim", sfx_release_dim),
        ("release_tumble", sfx_release_tumble),
        ("release_catch", sfx_release_catch),
        ("release_pulse", sfx_release_pulse),
        ("super_bolt", sfx_super_bolt),
        ("super_explode", sfx_super_explode),
        ("sun_throw", sfx_sun_throw),
        ("sun_detonate", sfx_sun_detonate),
        ("sun_swallow_boom", sfx_sun_swallow_boom),
        ("dash_fire", sfx_dash_fire),
        ("nova_charge", sfx_nova_charge),
        ("nova_release", sfx_nova_release),
        ("comet_launch", sfx_comet_launch),
        ("pickup_knock", sfx_pickup_knock),
        ("beam_loop", sfx_beam_loop),
    ]
    new_names = {
        "fusion_gutter", "fusion_flash", "fusion_shutter", "fusion_heat_push",
        "fusion_burst_scatter", "release_dim", "release_tumble", "release_catch", "release_pulse",
    }
    reel_parts: list[np.ndarray] = []
    gap = np.zeros(int(0.32 * SR), dtype=np.float64)
    print(f"{'name':22s} {'dur_s':>6s} {'peak_dBFS':>10s} {'rms_dBFS':>10s}")
    for name, fn in builders:
        x = fn()
        wav_path = os.path.join(OUT_DIR, f"{name}.wav")
        pk, rms = save_wav(wav_path, x)
        print(f"{name:22s} {len(x)/SR:6.2f} {pk:10.2f} {rms:10.2f}")
        assert pk <= -1.0, f"{name} clips/too hot: {pk:.2f} dBFS"
        if name in new_names:
            reel_parts.append(x)
            reel_parts.append(gap)

    # Render audition .m4a of the 9 new FUSION2 SFX for ear check
    reel = np.concatenate(reel_parts)
    reel_wav = "/tmp/audition_fusion2.wav"
    reel_m4a = "/tmp/audition_fusion2.m4a"
    save_wav(reel_wav, reel)
    subprocess.run(
        ["afconvert", "-f", "m4af", "-d", "aac", "-b", "192000", reel_wav, reel_m4a],
        check=True,
    )
    os.remove(reel_wav)
    print(f"audition m4a: {reel_m4a} ({len(reel)/SR:.2f}s)")


if __name__ == "__main__":
    main()
