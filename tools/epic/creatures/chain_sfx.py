"""Sounds for Wick's broken lantern chain (CHAIN JUICE, 2026-12-18; his note: "the juice of the chain attacks ... still
feels a bit dull"). The old kit reused round 1's fist sounds (a soft thud and a glassy tick); these give the chain its
own iron: a body thump, a struck link tuned to D harmonic minor, and a rattle of loose links running after it.
Layers: Kenney CC0 foley (impact-sounds, rpg-audio; ~/Developer/archive/jam-sfx/kenney) re-pitched so each metal
partial lands on a scale note, plus synthesized cracks, subs and rattles. Nothing is heard by Claude: levels are
measured (the table printed at the end, and written to docs/fullgame/opengame/work/chain_juice/audio_levels.txt).

Levels: the finale's music sits ~5 dB over the shots (LxFinale.SHOT_TRIM_DB). These ids are not in SHOT_IDS (only the
finale plays them), so the trim is baked into the files: a lash hit lands ~2 dB over a trimmed bolt impact, the
finisher and the slam a little more, all under the music.

Run: uv run --no-project --with numpy --with soundfile python tools/epic/creatures/chain_sfx.py
Writes luxel/audio/sfx/chain_*.ogg and docs/fullgame/opengame/work/chain_juice/chain_audition.wav.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "luxel" / "audio" / "sfx"
WORK = ROOT / "docs" / "fullgame" / "opengame" / "work" / "chain_juice"
KEN = Path.home() / "Developer" / "archive" / "jam-sfx" / "kenney"
RNG = np.random.default_rng(1218)
# D harmonic minor across the useful octaves.
SCALE = [146.83 * 2 ** (k / 12.0) for k in range(-24, 49) if k % 12 in (0, 2, 3, 5, 7, 8, 11)]


def load(rel: str) -> np.ndarray:
    x, sr = sf.read(str(KEN / rel), always_2d=True)
    m = x.mean(1)
    if sr != SR:
        m = np.interp(np.arange(int(len(m) * SR / sr)) * sr / SR, np.arange(len(m)), m)
    return m / (np.abs(m).max() + 1e-9)


def resample(x: np.ndarray, ratio: float) -> np.ndarray:
    """ratio > 1 raises the pitch (and shortens)."""
    n = int(len(x) / ratio)
    return np.interp(np.arange(n) * ratio, np.arange(len(x)), x)


def peak_hz(x: np.ndarray, lo: float = 250.0, hi: float = 5000.0) -> float:
    seg = x[: min(len(x), 8192)] * np.hanning(min(len(x), 8192))
    sp = np.abs(np.fft.rfft(seg, 16384))
    f = np.fft.rfftfreq(16384, 1.0 / SR)
    band = (f > lo) & (f < hi)
    return float(f[band][np.argmax(sp[band])])


def tune(x: np.ndarray, target: float | None = None, lo: float = 250.0, hi: float = 5000.0) -> np.ndarray:
    """Re-pitch so the strongest metal partial sits on a D-harmonic-minor note (the nearest, or `target`)."""
    p = peak_hz(x, lo, hi)
    goal = target if target is not None else min(SCALE, key=lambda s: abs(np.log2(s / p)))
    return resample(x, float(np.clip(goal / p, 0.6, 1.6)))


def t_(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def decay(n: int, secs: float) -> np.ndarray:
    return np.exp(-np.arange(n) / SR / max(1e-4, secs))


def hp(x: np.ndarray, fc: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    prev_x = prev_y = 0.0
    for i, v in enumerate(x):
        prev_y = a * (prev_y + v - prev_x)
        prev_x = v
        y[i] = prev_y
    return y


def lp(x: np.ndarray, fc: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    prev = 0.0
    for i, v in enumerate(x):
        prev = (1 - a) * v + a * prev
        y[i] = prev
    return y


def mix(dur: float, *parts: tuple[np.ndarray, float, float]) -> np.ndarray:
    """parts: (signal, start s, gain)."""
    out = np.zeros(int(dur * SR))
    for sig, at, g in parts:
        i = int(at * SR)
        n = min(len(sig), len(out) - i)
        if n > 0:
            out[i:i + n] += sig[:n] * g
    return out


def fade(x: np.ndarray, secs: float = 0.02) -> np.ndarray:
    n = min(len(x), int(secs * SR))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    x[: 32] *= np.linspace(0, 1, 32)
    return x


def sub(freq: float, dur: float, drop: float, secs: float) -> np.ndarray:
    """A body thump whose pitch falls from freq*drop to freq."""
    tt = t_(dur)
    f = freq * (1 + (drop - 1) * np.exp(-tt / 0.03))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(len(tt), secs)


def crack(dur: float = 0.06, bright: float = 3500.0) -> np.ndarray:
    """A whip crack: a 2-3 ms broadband snap and a fizzing tail."""
    n = int(dur * SR)
    noise = RNG.standard_normal(n)
    snap = hp(noise, bright) * decay(n, 0.004) * 1.6
    fizz = hp(noise, 1800.0) * decay(n, 0.018) * 0.45
    return snap + fizz


def rattle(dur: float, rate: float, base: float, bright: float = 1.0, secs: float = 0.12) -> np.ndarray:
    """Loose links knocking: short tuned ticks at a slowing rate, each a scale note."""
    out = np.zeros(int(dur * SR))
    t = 0.0
    notes = [s for s in SCALE if base <= s <= base * 4]
    k = 0
    while t < dur - 0.02:
        f = notes[int(RNG.integers(0, len(notes)))] * (1.0 + 0.004 * RNG.standard_normal())
        n = int(0.05 * SR)
        tt = t_(0.05)
        tick = (np.sin(2 * np.pi * f * tt) + 0.5 * np.sin(2 * np.pi * f * 2.76 * tt) * bright) * decay(n, 0.008)
        tick += hp(RNG.standard_normal(n), 2500) * decay(n, 0.002) * 0.5 * bright
        g = np.exp(-t / secs) * (0.7 + 0.3 * RNG.random())
        i = int(t * SR)
        m = min(n, len(out) - i)
        out[i:i + m] += tick[:m] * g
        k += 1
        t += (1.0 / rate) * (1.0 + 0.35 * k / 6.0) * (0.75 + 0.5 * RNG.random())
    return out


def norm(x: np.ndarray, rms50_db: float, peak_cap_db: float = -3.0) -> np.ndarray:
    w = int(0.05 * SR)
    r = max(np.sqrt(np.mean(x[i:i + w] ** 2)) for i in range(0, max(1, len(x) - w), w // 4))
    y = x * (10 ** (rms50_db / 20) / (r + 1e-9))
    pk = np.abs(y).max()
    cap = 10 ** (peak_cap_db / 20)
    if pk > cap:
        y = np.tanh(y / cap * 0.9) * cap / np.tanh(0.9)  # soft-clip the transient down to the cap
    return y


def build() -> dict[str, np.ndarray]:
    punch = [load(f"impact-sounds/Audio/impactPunch_heavy_00{i}.ogg") for i in range(5)]
    metal_l = [load(f"impact-sounds/Audio/impactMetal_light_00{i}.ogg") for i in range(5)]
    metal_m = [load(f"impact-sounds/Audio/impactMetal_medium_00{i}.ogg") for i in range(5)]
    metal_h = [load(f"impact-sounds/Audio/impactMetal_heavy_00{i}.ogg") for i in range(5)]
    plate_h = [load(f"impact-sounds/Audio/impactPlate_heavy_00{i}.ogg") for i in range(5)]
    coins = load("rpg-audio/Audio/handleCoins.ogg")
    latch = load("rpg-audio/Audio/metalLatch.ogg")
    click = load("rpg-audio/Audio/metalClick.ogg")
    s: dict[str, np.ndarray] = {}
    # Lash A / B (the combo climbs: D, F, A on the struck link), three takes each kept close.
    for name, note, take in (("chain_hit", 587.33, 0), ("chain_hit_2", 698.46, 1), ("chain_hit_3", 880.0, 2)):
        body = lp(resample(punch[take], 1.25), 2600.0)
        link = tune(metal_l[take + 1], note)
        tail = rattle(0.22, 38.0, 587.33, 0.9, 0.06)
        x = mix(0.26, (sub(110.0, 0.12, 2.2, 0.035), 0.0, 0.8), (body, 0.0, 0.7), (crack(0.03, 4200.0), 0.0, 0.35),
                (link, 0.003, 0.75), (tail, 0.018, 0.35))
        s[name] = norm(fade(x), -21.0, -4.0)
    # Lash C, the finisher: a heavy body, a low struck bell-iron on D, a long rattle and a fizz.
    body = lp(punch[3], 1800.0)
    iron = tune(metal_h[1], 293.66, 150.0, 2000.0)
    ring = tune(metal_m[2], 587.33)
    x = mix(0.6, (sub(73.42, 0.35, 2.6, 0.09), 0.0, 1.0), (body, 0.0, 0.85), (crack(0.05, 3000.0), 0.0, 0.5),
            (iron, 0.002, 0.75), (ring, 0.006, 0.35), (rattle(0.45, 30.0, 293.66, 1.0, 0.13), 0.03, 0.45))
    s["chain_heavy"] = norm(fade(x, 0.08), -17.0, -2.5)
    # The yank's slam: Wick and the foe meet. A plate hit on A, a D sub drop, and the whole chain landing after.
    plate = tune(plate_h[2], 220.0, 120.0, 1500.0)
    x = mix(0.8, (sub(55.0, 0.5, 3.0, 0.14), 0.0, 1.0), (lp(punch[0], 1500.0), 0.0, 0.9), (plate, 0.0, 0.7),
            (tune(metal_h[3], 146.83, 100.0, 1200.0), 0.004, 0.5), (crack(0.06, 2600.0), 0.0, 0.45),
            (rattle(0.6, 26.0, 220.0, 1.0, 0.18), 0.05, 0.55), (tune(coins, 1174.66), 0.08, 0.25))
    s["chain_slam"] = norm(fade(x, 0.12), -15.0, -2.0)
    # The whip's crack at the tip (every lash, hit or miss): small and bright so it stays under the music.
    for k, name in enumerate(("chain_crack", "chain_crack_2", "chain_crack_3")):
        x = mix(0.1, (crack(0.07, 3800.0 + 500.0 * k), 0.0, 1.0), (rattle(0.08, 60.0, 1174.66, 0.6, 0.03), 0.01, 0.3))
        s[name] = norm(fade(x, 0.02), -27.0, -9.0)
    # The thrown end biting (the snag) and the reel: a latch snap, then links running through his hand.
    reel = rattle(0.32, 48.0, 440.0, 0.8, 0.2)
    x = mix(0.36, (tune(latch, 880.0), 0.0, 0.9), (crack(0.04, 4500.0), 0.0, 0.4), (reel, 0.02, 0.6))
    s["chain_snag"] = norm(fade(x, 0.05), -22.0, -5.0)
    # A kill: the hit's iron and a short bright link ring on A over it (the shard climb is wick_juice's).
    x = mix(0.5, (sub(98.0, 0.2, 2.4, 0.05), 0.0, 0.8), (lp(punch[4], 2200.0), 0.0, 0.7),
            (tune(metal_m[4], 880.0), 0.002, 0.6), (tune(click, 1760.0), 0.03, 0.35),
            (rattle(0.4, 34.0, 440.0, 1.0, 0.12), 0.03, 0.4))
    s["chain_kill"] = norm(fade(x, 0.08), -17.5, -3.0)
    # A guarded blow: iron on iron, no body, a dull damped clank on C#.
    x = mix(0.2, (tune(metal_m[0], 277.18, 150.0, 2000.0), 0.0, 0.8), (lp(crack(0.03, 2000.0), 3000.0), 0.0, 0.3),
            (rattle(0.12, 40.0, 277.18, 0.5, 0.05), 0.01, 0.3))
    s["chain_block"] = norm(lp(fade(x), 3500.0), -22.0, -7.0)
    return s


def levels(x: np.ndarray) -> tuple[float, float]:
    w = int(0.05 * SR)
    r = max(np.sqrt(np.mean(x[i:i + w] ** 2)) for i in range(0, max(1, len(x) - w), w // 4))
    return 20 * np.log10(np.abs(x).max() + 1e-9), 20 * np.log10(r + 1e-9)


def main() -> None:
    WORK.mkdir(parents=True, exist_ok=True)
    s = build()
    rows = []
    aud = []
    for name, x in s.items():
        st = np.stack([x, x], 1).astype(np.float32)
        sf.write(str(OUT / f"{name}.ogg"), st, SR, format="OGG", subtype="VORBIS")
        pk, rm = levels(x)
        rows.append(f"{name:16s} peak {pk:6.1f} dBFS  rms50 {rm:6.1f} dBFS  {len(x) / SR:.2f} s")
        aud += [x, np.zeros(int(0.35 * SR))]
    # The combo as it plays: A, B, C, then a haul and slam, then a kill.
    seq = mix(2.6, (s["chain_crack"], 0.0, 1.0), (s["chain_hit"], 0.02, 1.0), (s["chain_crack_2"], 0.30, 1.0),
              (s["chain_hit_2"], 0.32, 1.0), (s["chain_crack_3"], 0.78, 1.0), (s["chain_heavy"], 0.80, 1.0),
              (s["chain_snag"], 1.45, 1.0), (s["chain_slam"], 1.75, 1.0))
    aud += [seq]
    sf.write(str(WORK / "chain_audition.wav"), np.concatenate(aud).astype(np.float32), SR)
    (WORK / "audio_levels.txt").write_text("\n".join(rows) + "\n")
    print("\n".join(rows))


if __name__ == "__main__":
    main()
