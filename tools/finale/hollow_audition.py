"""Hollow sound check. Run with uv run --no-project --with numpy --with soundfile python tools/finale/hollow_audition.py

Rehearse every Hollow alias over the actual room bed. Measures the strongest sustained
partial, not a fundamental estimate for the noisier impacts. No engine bus effects,
spatial attenuation or playback jitter. Use --tune to retune aliases by that partial.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "luxel"
PACK = GAME / "islands/1/packs/i1_hollow.json"
OUT = ROOT / "docs/fullgame/opengame/work/hollow"
HZ = 44100
NOTES = [n for n in range(21, 110) if n % 12 in [2, 4, 5, 7, 9, 10, 1]]
SHEET = [(0.13, "fall_crack"), (.67, "root_snap"), (1.02, "gulp"), (1.40, "fall_wind"),
         (2.20, "far_bell"), (3.78, "land"), (5.6, "breath"), (6.95, "drip"),
         (7.73, "jar_knock"), (8.03, "jar_break"), (8.03, "light_free"),
         (9.2, "root_hit"), (9.6, "root_hit"), (10.0, "root_snap"), (11.0, "eye_slide"),
         (12.0, "far_bell_hi"), (13.1, "bell_punch"), (13.59, "membrane_crack"),
         (13.85, "land"), (14.1, "land"), (14.35, "land"),
         (15.1, "bell_punch"), (15.59, "membrane_burst"), (17.5, "lantern_beat"),
         (19.7, "lantern_beat"), (20.55, "lantern_take")]


def note(n):
    return 440 * 2 ** ((n - 69) / 12)


def db(x):
    return 20 * math.log10(abs(x).max())


def load_mono(name):
    x, rate = sf.read(GAME / "audio" / (name + ".ogg"), always_2d=True)
    return x.mean(axis=-1), rate


def render():
    data = json.loads(PACK.read_text())
    clips = {}
    for name, entry in data["sfx"].items():
        wave, rate = load_mono("sfx/" + entry["id"])
        fft_len = max(rate * 4, len(wave))
        partial = np.argmax(np.abs(np.fft.rfft(wave * np.hanning(len(wave)), fft_len))) * rate / fft_len
        old = partial * entry["pitch"]
        midi = min(NOTES, key=lambda n: abs(math.log2(note(n) / old)))
        if "--tune" in sys.argv:
            entry["pitch"] = round(note(midi) / partial, 5)
        pitch = entry["pitch"]
        out = np.interp(np.arange(0, len(wave), rate * pitch / HZ), np.arange(len(wave)), wave)
        out *= 10 ** (entry["db"] / 20)
        print(f"{name:26s} {len(out)/HZ:5.3f}s  {partial * pitch:7.2f} Hz  peak {db(out):6.2f} dBFS")
        assert db(out) < -2 and abs(note(midi) / (partial * pitch) - 1) < .002
        clips[name.removeprefix("hollow_")] = out
    if "--tune" in sys.argv:
        # Keep the pack's compact one-alias-per-line format.
        lines = PACK.read_text().splitlines()
        for name, entry in data["sfx"].items():
            idx = next(i for i, line in enumerate(lines) if line.strip().startswith('"' + name + '":'))
            lines[idx] = f'    "{name}": ' + json.dumps(entry) + ("," if lines[idx].endswith(",") else "")
        PACK.write_text("\n".join(lines) + "\n")
    assert set(clips) == {name for _, name in SHEET}
    mix = np.zeros(HZ * 23)
    bed, hz = load_mono("ambience/long_night_drone")
    print(f"room bed source {len(bed) / hz:.2f}s  peak {db(bed):.2f} dBFS")
    mix[:] = np.interp(np.arange(len(mix)) * hz / HZ % len(bed), np.arange(len(bed)), bed) * 10 ** (-15 / 20)
    mix[:HZ*3] = 0
    mix[HZ*3:HZ*4] *= np.linspace(0, 1, HZ)
    mix[-HZ:] *= np.linspace(1, 0, HZ)
    for t, name in SHEET:
        at = round(t * HZ)
        mix[at:at+len(clips[name])] += clips[name]
    mix *= 10 ** (-3 / 20)
    print(f"audition peak {db(mix):.2f} dBFS, RMS {db(np.sqrt(np.mean(mix**2))):.2f} dBFS")
    assert db(mix) < -2
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        wav = Path(d) / "audition.wav"
        sf.write(wav, mix, HZ)
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "160000", wav, OUT / "audition_hollow.m4a"], check=True)


if __name__ == "__main__":
    render()
