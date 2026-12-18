#!/usr/bin/env python3
"""Compose and render the original LUXEL FINALE ("The Hollow under the Bell") anime-climax soundtrack (v2).

Musical Arc:
  1. finale_hopeless.ogg  (16 bars, 24.0 s, loop)     - D harmonic minor, half-time oppressive dread, Lantern Gothic shadows
  2. finale_fusion.ogg    ( 5 bars,  7.5 s, one-shot) - D minor held breath -> intense riser -> vacuum cut -> +2 st KEY CHANGE hit at 6.000 s (Em)
  3. finale_battle.ogg    (32 bars, 48.0 s, loop)     - E harmonic minor, 160 BPM tight muscular driving anime power-up theme
  4. finale_sky.ogg       (32 bars, 48.0 s, loop)     - E harmonic minor, bar/phrase-locked to battle, LIFTED airborne with massive choir, sky harp & fanfare brass
  5. finale_clash.ogg     (16 bars, 24.0 s, loop)     - E harmonic minor, bar-locked peak last-stand beam clash anthem
  6. finale_dawn.ogg      ( 9 bars, 13.5 s, one-shot) - Em -> A7 -> D MAJOR radiant sunrise resolution & Lantern Gothic rebirth

Grid: 160 BPM exact (1 beat = 0.375 s, 1 bar = 1.500 s = 66,150 samples at 44,100 Hz).
Outputs Ogg Vorbis files to luxel/finale/music/ and audition assets to docs/fullgame/opengame/work/finale_score/.

Run:
  uv run --no-project --with numpy --with soundfile python tools/finale/compose_finale.py [cue_names...]
"""

from __future__ import annotations

import concurrent.futures
import json
import math
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "luxel" / "finale" / "music"
WORK_DIR = ROOT / "docs" / "fullgame" / "opengame" / "work" / "finale2" / "score"
R1_WORK_DIR = ROOT / "docs" / "fullgame" / "opengame" / "work" / "finale_score"

SF2_CANDIDATES = [
    Path("/Users/marwanmohamed/Developer/archive/jam-sfx/soundfonts/musescore-general/MuseScore_General.sf2"),
    Path.home() / "Developer/archive/jam-sfx/soundfonts/musescore-general/MuseScore_General.sf2",
]

SR = 44100
BPM = 160.0
BEAT_S = 60.0 / BPM                     # 0.375 s exact
BAR_S = BEAT_S * 4.0                    # 1.500 s exact
BAR_SAMPLES = int(round(BAR_S * SR))    # 66,150 samples exact

TARGET_LUFS = {
    "finale_pull":       -16.8,
    "finale_hollow":     -17.4,
    "finale_reunite":    -16.2,
    "finale_hopeless":   -16.4,
    "finale_fusion":     -15.8,
    "finale_battle":     -15.8,
    "finale_escape":     -15.6,
    "finale_sky":        -15.5,
    "finale_clash":      -15.4,
    "finale_cost":       -18.2,
    "finale_afterimage": -18.0,
    "finale_home":       -16.8,
    "finale_dawn_roam":  -17.8,
    "finale_dawn":       -16.1,
}
MAX_TRUE_PEAK_DB = -1.3

SWIFT_RENDERER = r"""
import AVFoundation
import Foundation

struct Ev: Decodable {
    let t: Double
    let d: Double
    let p: Int
    let v: Int
}

let args = CommandLine.arguments
guard args.count >= 7 else {
    fputs("usage: sf2_render events.json sf2 out.f32 total_sec program bank\n", stderr)
    exit(1)
}
let evs = try JSONDecoder().decode([Ev].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let sf2Url = URL(fileURLWithPath: args[2])
let outUrl = URL(fileURLWithPath: args[3])
let totalSec = Double(args[4])!
let program = UInt8(args[5])!
let bankMSB = args[6] == "drums"
    ? UInt8(kAUSampler_DefaultPercussionBankMSB)
    : UInt8(kAUSampler_DefaultMelodicBankMSB)

let sr = 44100.0
let engine = AVAudioEngine()
let sampler = AVAudioUnitSampler()
engine.attach(sampler)
let fmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)!
engine.connect(sampler, to: engine.mainMixerNode, format: fmt)
try engine.enableManualRenderingMode(.offline, format: fmt, maximumFrameCount: 512)
try sampler.loadSoundBankInstrument(
    at: sf2Url,
    program: program,
    bankMSB: bankMSB,
    bankLSB: UInt8(kAUSampler_DefaultBankLSB)
)
try engine.start()

var events: [(f: AVAudioFramePosition, p: UInt8, v: UInt8, on: Bool)] = []
events.reserveCapacity(evs.count * 2)
for e in evs {
    let fOn = max(0, AVAudioFramePosition(round(e.t * sr)))
    let fOff = max(fOn + 1, AVAudioFramePosition(round((e.t + e.d) * sr)))
    let pitch = UInt8(max(0, min(127, e.p)))
    let vel = UInt8(max(1, min(127, e.v)))
    events.append((fOn, pitch, vel, true))
    events.append((fOff, pitch, 0, false))
}
events.sort { $0.f != $1.f ? $0.f < $1.f : (!$0.on && $1.on) }

let totalFrames = AVAudioFramePosition(round(totalSec * sr))
let buf = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 512)!
var out = [Float]()
out.reserveCapacity(Int(totalFrames) * 2)

var idx = 0
while engine.manualRenderingSampleTime < totalFrames {
    let now = engine.manualRenderingSampleTime
    while idx < events.count && events[idx].f <= now {
        let ev = events[idx]
        if ev.on {
            sampler.startNote(ev.p, withVelocity: ev.v, onChannel: 0)
        } else {
            sampler.stopNote(ev.p, onChannel: 0)
        }
        idx += 1
    }
    var n = AVAudioFramePosition(256)
    if idx < events.count {
        n = min(n, max(1, events[idx].f - now))
    }
    n = min(n, totalFrames - now)
    let st = try engine.renderOffline(AVAudioFrameCount(n), to: buf)
    guard st == .success else {
        fputs("render failed: \(st.rawValue)\n", stderr)
        exit(2)
    }
    let l = buf.floatChannelData![0]
    let r = buf.floatChannelData![1]
    let count = Int(buf.frameLength)
    for k in 0..<count {
        out.append(l[k])
        out.append(r[k])
    }
}
try out.withUnsafeBufferPointer { Data(buffer: $0) }.write(to: outUrl)
"""


def find_sf2() -> Path:
    for p in SF2_CANDIDATES:
        if p.exists():
            return p
    raise FileNotFoundError("MuseScore_General.sf2 not found")


def ensure_renderer() -> Path:
    bin_path = Path("/tmp/finale_score_sf2_render_v1")
    src_path = Path("/tmp/finale_score_sf2_render_v1.swift")
    if not bin_path.exists() or not src_path.exists() or src_path.read_text() != SWIFT_RENDERER:
        src_path.write_text(SWIFT_RENDERER)
        subprocess.run(["swiftc", "-O", str(src_path), "-o", str(bin_path)], check=True)
    return bin_path


# ---------------------------------------------------------------------------
# Music Theory & Note Helpers
# ---------------------------------------------------------------------------

NOTE_MAP = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
    "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9,
    "A#": 10, "Bb": 10, "B": 11,
}


def n(name: str) -> int:
    if len(name) >= 2 and name[1] in ("#", "b"):
        pc = NOTE_MAP[name[:2]]
        octv = int(name[2:])
    else:
        pc = NOTE_MAP[name[0]]
        octv = int(name[1:])
    return (octv + 1) * 12 + pc


def ev(beat: float, dur_beats: float, pitch: int, vel: int) -> Dict:
    return {
        "t": round(beat * BEAT_S, 6),
        "d": round(max(0.025, dur_beats * BEAT_S), 6),
        "p": int(max(0, min(127, pitch))),
        "v": int(max(1, min(127, vel))),
    }


def add_mel(
    events: List[Dict],
    start_beat: float,
    notes: List[Tuple[str | None, float, int]],
    gate: float = 0.90,
    shift: int = 0,
) -> float:
    t = start_beat
    for name, dur, vel in notes:
        if name is not None:
            events.append(ev(t, dur * gate, n(name) + shift, vel))
        t += dur
    return t


# Chords: (bass_root, low_mid_ostinato[4], choir_voicing[3], brass_stab[3])
CHORDS: Dict[str, Tuple[str, List[str], List[str], List[str]]] = {
    # D harmonic minor (pull, hollow, reunite, hopeless, fusion start, afterimage)
    "Dm":     ("D2",  ["D3", "F3", "A3", "D4"],   ["D4", "F4", "A4"],   ["D4", "F4", "A4"]),
    "Dm9":    ("D2",  ["D3", "F3", "A3", "E4"],   ["F4", "A4", "E5"],   ["D4", "F4", "A4"]),
    "Dm/F":   ("F2",  ["F3", "A3", "D4", "F4"],   ["F4", "A4", "D5"],   ["F4", "A4", "D5"]),
    "Bb":     ("Bb1", ["Bb2", "D3", "F3", "Bb3"], ["D4", "F4", "Bb4"],  ["D4", "F4", "Bb4"]),
    "BbMaj7": ("Bb1", ["Bb2", "D3", "F3", "A3"],  ["D4", "F4", "A4"],   ["D4", "F4", "A4"]),
    "Gm":     ("G2",  ["G3", "Bb3", "D4", "G4"],  ["G4", "Bb4", "D5"],  ["D4", "G4", "Bb4"]),
    "A":      ("A1",  ["A2", "C#3", "E3", "A3"],  ["E4", "A4", "C#5"],  ["C#4", "E4", "A4"]),
    "A7":     ("A1",  ["A2", "C#3", "G3", "A3"],  ["E4", "G4", "C#5"],  ["C#4", "G4", "A4"]),
    "A7sus4": ("A1",  ["A2", "D3", "E3", "G3"],   ["D4", "E4", "A4"],   ["D4", "E4", "A4"]),
    "Eb":     ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"],["Eb4", "G4", "Bb4"], ["Eb4", "G4", "Bb4"]),
    "C":      ("C2",  ["C3", "E3", "G3", "C4"],   ["E4", "G4", "C5"],   ["E4", "G4", "C5"]),
    "Csus4":  ("C2",  ["C3", "F3", "G3", "C4"],   ["F4", "G4", "C5"],   ["C4", "F4", "G4"]),
    "Cmaj7":  ("C2",  ["C3", "E3", "G3", "B3"],   ["E4", "G4", "B4"],   ["C4", "E4", "G4"]),
    "D":      ("D2",  ["D3", "F#3", "A3", "D4"],  ["F#4", "A4", "D5"],  ["D4", "F#4", "A4"]),

    # E harmonic minor (battle, escape, sky/first_flight, clash, cost start)
    "Em":     ("E2",  ["E3", "G3", "B3", "E4"],   ["E4", "G4", "B4"],   ["E4", "G4", "B4"]),
    "Em9":    ("E2",  ["E3", "G3", "B3", "F#4"],  ["G4", "B4", "F#5"],  ["E4", "G4", "B4"]),
    "Em7":    ("E2",  ["E3", "G3", "B3", "D4"],   ["G4", "B4", "D5"],   ["E4", "G4", "B4"]),
    "Em/D":   ("D2",  ["D3", "G3", "B3", "E4"],   ["E4", "G4", "B4"],   ["E4", "G4", "B4"]),
    "Em/G":   ("G2",  ["G3", "B3", "E4", "G4"],   ["G4", "B4", "E5"],   ["G4", "B4", "E5"]),
    "Am":     ("A1",  ["A2", "C3", "E3", "A3"],   ["E4", "A4", "C5"],   ["E4", "A4", "C5"]),
    "Am9":    ("A1",  ["A2", "C3", "E3", "B3"],   ["E4", "B4", "C5"],   ["E4", "A4", "C5"]),
    "G":      ("G2",  ["G3", "B3", "D4", "G4"],   ["G4", "B4", "D5"],   ["D4", "G4", "B4"]),
    "B7":     ("B1",  ["B2", "D#3", "F#3", "A3"], ["F#4", "B4", "D#5"], ["D#4", "F#4", "B4"]),
    "B":      ("B1",  ["B2", "D#3", "F#3", "B3"], ["F#4", "B4", "D#5"], ["D#4", "F#4", "B4"]),
    "Bsus4":  ("B1",  ["B2", "E3", "F#3", "B3"],  ["E4", "F#4", "B4"],  ["B3", "E4", "F#4"]),

    # D major (dawn, home, dawn_roam!)
    "Dmaj":   ("D2",  ["D4", "F#4", "A4", "D5"],  ["F#4", "A4", "D5"],  ["D4", "F#4", "A4"]),
    "Dmaj9":  ("D2",  ["D4", "F#4", "A4", "E5"],  ["F#4", "A4", "E5"],  ["D4", "F#4", "A4"]),
    "D/F#":   ("F#2", ["D4", "F#4", "A4", "D5"],  ["F#4", "A4", "D5"],  ["D4", "F#4", "A4"]),
    "G/D":    ("D2",  ["D4", "G4", "B4", "D5"],   ["G4", "B4", "D5"],   ["D4", "G4", "B4"]),
    "A/C#":   ("C#2", ["E4", "A4", "C#5", "E5"],  ["E4", "A4", "C#5"],  ["E4", "A4", "C#5"]),
    "Bm7":    ("B1",  ["D4", "F#4", "A4", "B4"],  ["F#4", "A4", "D5"],  ["D4", "F#4", "B4"]),
    "Gmaj7":  ("G2",  ["D4", "F#4", "G4", "B4"],  ["G4", "B4", "D5"],   ["D4", "G4", "B4"]),
    "A6":     ("A1",  ["E4", "F#4", "A4", "C#5"], ["E4", "A4", "C#5"],  ["E4", "A4", "C#5"]),
}


def bass_midi(chord_name: str) -> int:
    r = n(CHORDS[chord_name][0])
    while r < 35:
        r += 12
    return r


# ---------------------------------------------------------------------------
# Pattern Builders (Muscular Anime Orchestration — clear register separation!)
# ---------------------------------------------------------------------------

def add_string_ostinato(
    viola_ost: List[Dict],
    cello_ost: List[Dict],
    pizz_ost: List[Dict],
    bar: int,
    ch1: str,
    ch2: str | None = None,
    style: str = "anime16",
    vel: int = 92,
) -> None:
    """Crisp, muscular low-mid spiccato string ostinato (Viola + Cello + Pizzicato bite).
    Lives cleanly in E3-B4 so the upper register stays wide open for heroic leads & choir!"""
    b0 = bar * 4.0
    for half in range(2):
        ch = ch1 if (half == 0 or ch2 is None) else ch2
        tones = [n(x) for x in CHORDS[ch][1]]
        r = bass_midi(ch)
        hb = b0 + half * 2.0
        if style == "anime16":
            # Crisp 3+3+2 anime spiccato engine: punchy accents on 0, 3, 6!
            seq = [0, 2, 1, 3, 2, 1, 3, 2]
            for i, idx in enumerate(seq):
                is_acc = i in (0, 3, 6)
                v = vel + (14 if is_acc else -10)
                p = tones[idx] + (12 if tones[idx] < 50 else 0)
                viola_ost.append(ev(hb + i * 0.25, 0.15, p, v))
                if is_acc:
                    pizz_ost.append(ev(hb + i * 0.25, 0.16, p + 12, v))
            # Muscular cello gallop underneath
            for off, dur, acc in [(0.0, 0.34, 12), (0.5, 0.18, -4), (0.75, 0.18, 4), (1.0, 0.34, 8), (1.5, 0.34, 6)]:
                cello_ost.append(ev(hb + off, dur, r + (12 if off == 1.5 else 0), vel + acc))
        elif style == "gallop":
            for beat in range(2):
                bt = hb + beat
                p0 = tones[0] + (12 if tones[0] < 50 else 0)
                p2 = tones[2] + (12 if tones[2] < 50 else 0)
                viola_ost.append(ev(bt + 0.00, 0.28, p0, vel + 10))
                viola_ost.append(ev(bt + 0.50, 0.15, p2, vel - 4))
                viola_ost.append(ev(bt + 0.75, 0.15, p0 + 12, vel + 4))
                pizz_ost.append(ev(bt + 0.00, 0.18, p2 + 12, vel + 4))
                cello_ost.append(ev(bt + 0.00, 0.36, r, vel + 10))
                cello_ost.append(ev(bt + 0.50, 0.18, r, vel - 6))
                cello_ost.append(ev(bt + 0.75, 0.18, r + 7, vel + 2))
        elif style == "clash16":
            # Relentless double-bowed 16th engine!
            seq = [0, 1, 2, 3, 2, 3, 1, 2]
            for i, idx in enumerate(seq):
                is_acc = i % 2 == 0
                v = vel + (14 if i in (0, 4) else (4 if is_acc else -8))
                p = tones[idx] + (12 if tones[idx] < 50 else 0)
                viola_ost.append(ev(hb + i * 0.25, 0.15, p, v))
                if is_acc:
                    pizz_ost.append(ev(hb + i * 0.25, 0.14, p + 12, v))
            for i in range(8):
                cello_ost.append(ev(hb + i * 0.25, 0.16, r + (12 if i in (3, 7) else 0), vel + (10 if i % 4 == 0 else -6)))


def add_brass_stabs(
    brass: List[Dict],
    bar: int,
    ch1: str,
    ch2: str | None = None,
    pattern: str = "syncopated",
    vel: int = 104,
) -> None:
    """Punchy anime brass power-stabs!"""
    b0 = bar * 4.0
    t1 = [n(x) for x in CHORDS[ch1][3]]
    t2 = [n(x) for x in CHORDS[ch2 or ch1][3]]
    if pattern == "syncopated":
        # Punchy call-and-response brass stabs (beats 1, 2&, 4)
        hits = [(0.0, 0.42, t1, 10), (1.5, 0.30, t1, 4), (3.0, 0.36, t2, 8)]
    elif pattern == "drive":
        hits = [(0.0, 0.34, t1, 12), (0.75, 0.24, t1, 4), (2.0, 0.34, t2, 10), (3.0, 0.32, t2, 8), (3.5, 0.28, t2, 10)]
    elif pattern == "down":
        hits = [(0.0, 0.85, t1, 10), (2.0, 0.85, t2, 8)]
    elif pattern == "clash":
        hits = [(0.0, 0.36, t1, 14), (0.75, 0.22, t1, 6), (1.5, 0.34, t1, 10), (2.5, 0.34, t2, 12), (3.5, 0.30, t2, 10)]
    else:
        return
    for off, dur, tones, acc in hits:
        for p in tones:
            brass.append(ev(b0 + off, dur, p, vel + acc))
            brass.append(ev(b0 + off, dur, p - 12, vel + acc - 10))


def add_bass_drive(
    bass: List[Dict],
    gtr: List[Dict],
    bar: int,
    ch1: str,
    ch2: str | None = None,
    style: str = "anime_rock",
    vel: int = 108,
) -> None:
    b0 = bar * 4.0
    for half in range(2):
        ch = ch1 if (half == 0 or ch2 is None) else ch2
        r = bass_midi(ch)
        hb = b0 + half * 2.0
        if style == "anime_rock":
            for i in range(4):
                p = r if i % 2 == 0 else r + 12
                bass.append(ev(hb + i * 0.5, 0.40, p, vel if i % 2 == 0 else vel - 10))
            bass.append(ev(hb + 1.75, 0.20, r + 7, vel - 6))
            # Tight anime rock power-chord chug
            for off, dur, acc in [(0.0, 0.38, 8), (0.5, 0.20, -6), (0.75, 0.20, 0), (1.0, 0.38, 6), (1.5, 0.32, 4)]:
                gtr.append(ev(hb + off, dur, r + 12, vel - 14 + acc))
                gtr.append(ev(hb + off, dur, r + 19, vel - 18 + acc))
        elif style == "clash":
            for i in range(8):
                p = r + (12 if i in (2, 6) else 0)
                bass.append(ev(hb + i * 0.25, 0.21, p, vel + (6 if i % 4 == 0 else -8)))
            for i in range(4):
                gtr.append(ev(hb + i * 0.5, 0.36, r + 12, vel - 8))
                gtr.append(ev(hb + i * 0.5, 0.36, r + 19, vel - 12))
                gtr.append(ev(hb + i * 0.5, 0.36, r + 24, vel - 18))
        elif style == "bridge":
            for i in range(4):
                bass.append(ev(hb + i * 0.5, 0.44, r + (12 if i == 3 else 0), vel - 2))
            gtr.append(ev(hb, 1.85, r + 12, vel - 20))
            gtr.append(ev(hb, 1.85, r + 19, vel - 24))


def add_anime_drums(
    drums: List[Dict],
    taiko: List[Dict],
    timpani: List[Dict],
    kicks: List[float],
    snares: List[float],
    toms: List[Tuple[float, float]],
    bar: int,
    root_midi: int,
    style: str = "battle",
    fill: str = "none",
    crash: bool = False,
) -> None:
    """Fast driving anime drums + thunderous taiko & floor-tom accents."""
    b0 = bar * 4.0
    KICK, SNARE, CHH, OHH, CRASH, RIDE = 36, 38, 42, 46, 49, 51
    TOM_HI, TOM_MID, TOM_LO = 48, 45, 43
    TAIKO_LO, TAIKO_HI = 45, 52

    if crash:
        drums.append(ev(b0, 1.8, CRASH, 108))
        timpani.append(ev(b0, 1.2, root_midi + 12, 112))

    if style == "battle":
        # Tight, punchy shonen rock-taiko beat (clean 8th hats so toms & snare POP!)
        k_pos = [0.0, 0.75, 1.5, 2.0, 2.5, 3.25] if bar % 2 == 1 else [0.0, 0.75, 2.0, 2.5]
        s_pos = [1.0, 3.0]
        # Tribal driving anime taiko + floor tom groove!
        for off, pitch, vel in [
            (0.0, TAIKO_LO, 114), (0.75, TAIKO_HI, 92), (1.5, TAIKO_LO, 100),
            (2.0, TAIKO_LO, 112), (2.5, TAIKO_HI, 96), (3.5, TAIKO_LO, 106),
        ]:
            taiko.append(ev(b0 + off, 0.28, pitch, vel))
        for tb, freq in [(0.0, 82.0), (1.5, 100.0), (2.0, 82.0), (3.5, 92.0)]:
            toms.append((b0 + tb, freq))
        for i in range(8):
            if fill != "none" and i >= 5:
                break
            drums.append(ev(b0 + i * 0.5, 0.14, OHH if i in (2, 6) else CHH, 68 if i % 2 == 0 else 50))

    elif style == "sky":
        # Expansive soaring aerial double-time ride + massive taiko & timpani!
        k_pos = [0.0, 0.5, 1.5, 2.0, 2.5, 3.25, 3.5]
        s_pos = [1.0, 3.0]
        for off, pitch, vel in [
            (0.0, TAIKO_LO, 120), (0.5, TAIKO_HI, 98), (1.5, TAIKO_LO, 106),
            (2.0, TAIKO_LO, 118), (2.5, TAIKO_HI, 100), (3.25, TAIKO_HI, 96), (3.5, TAIKO_LO, 112),
        ]:
            taiko.append(ev(b0 + off, 0.28, pitch, vel))
        for tb, freq in [(0.0, 78.0), (1.5, 98.0), (2.0, 78.0), (3.5, 88.0)]:
            toms.append((b0 + tb, freq))
        for i in range(8):
            if fill != "none" and i >= 5:
                break
            drums.append(ev(b0 + i * 0.5, 0.22, RIDE, 76 if i % 2 == 0 else 56))
        if bar % 2 == 0:
            timpani.append(ev(b0, 1.0, root_midi + 12, 110))

    elif style == "clash":
        # Relentless double-kick + thunderous 8th taiko/tom war barrage!
        k_pos = [0.0, 0.25, 0.5, 1.25, 1.5, 2.0, 2.25, 2.5, 3.25, 3.5]
        s_pos = [1.0, 2.75, 3.0] if bar % 2 == 1 else [1.0, 3.0]
        for i in range(8):
            taiko.append(ev(b0 + i * 0.5, 0.24, TAIKO_LO if i % 2 == 0 else TAIKO_HI, 120 if i % 4 == 0 else 102))
        for tb, freq in [(0.0, 76.0), (0.5, 96.0), (1.5, 112.0), (2.0, 76.0), (2.5, 96.0), (3.5, 84.0)]:
            toms.append((b0 + tb, freq))
        for i in range(8):
            if fill != "none" and i >= 6:
                break
            drums.append(ev(b0 + i * 0.5, 0.24, CRASH if i == 0 and bar % 2 == 0 else OHH, 82 if i % 2 == 0 else 62))
        timpani.append(ev(b0, 0.8, root_midi + 12, 116))
        timpani.append(ev(b0 + 2.0, 0.8, root_midi + 12, 110))
    else:
        k_pos, s_pos = [], []

    for kb in k_pos:
        drums.append(ev(b0 + kb, 0.18, KICK, 118))
        kicks.append(b0 + kb)
    for sb in s_pos:
        if fill != "none" and sb >= 3.0:
            continue
        drums.append(ev(b0 + sb, 0.18, SNARE, 116))
        snares.append(b0 + sb)

    if fill == "tom_run":
        seq = [(2.5, TOM_HI, 134.0, 102), (2.75, TOM_HI, 126.0, 106),
               (3.0, SNARE, 0.0, 118), (3.25, TOM_MID, 106.0, 112),
               (3.5, TOM_LO, 84.0, 118), (3.75, TOM_LO, 74.0, 124)]
        for off, p, tf, v in seq:
            drums.append(ev(b0 + off, 0.20, p, v))
            if p == SNARE:
                snares.append(b0 + off)
            else:
                taiko.append(ev(b0 + off, 0.22, TAIKO_LO if tf < 95 else TAIKO_HI, v))
                toms.append((b0 + off, tf))
    elif fill == "big_turn":
        for i in range(8):
            off = 2.0 + i * 0.25
            v = 86 + i * 5
            drums.append(ev(b0 + off, 0.16, SNARE if i < 4 else (TOM_MID if i < 6 else TOM_LO), v))
            taiko.append(ev(b0 + off, 0.18, TAIKO_HI if i % 2 == 0 else TAIKO_LO, v + 6))
            if i < 4:
                snares.append(b0 + off)
            else:
                toms.append((b0 + off, 122.0 - (i - 4) * 14.0))
        timpani.append(ev(b0 + 3.5, 0.45, root_midi + 12, 120))


# ---------------------------------------------------------------------------
# Cue 1: HOPELESS (D harmonic minor, 16 bars = 24.0 s, seamless loop)
# ---------------------------------------------------------------------------

def compose_hopeless() -> Dict:
    """Oppressive half-time dread in D harmonic minor while the Keeper is unbeatable."""
    bars = 16
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        "Dm", "Dm", "Bb", "A",
        "Dm", "Gm", "Eb", "A7",
        "Dm", "Dm/F", "Bb", "A",
        "Gm", "Dm", "Eb", "A7",
    ]
    assert len(prog) == bars

    for bar, ch in enumerate(prog):
        b0 = bar * 4.0
        r = bass_midi(ch)
        tones = [n(x) for x in CHORDS[ch][1]]
        choir_t = [n(x) for x in CHORDS[ch][2]]

        stems["contrabass"].append(ev(b0, 3.85, r, 108))
        stems["cello_ost"].append(ev(b0, 1.80, r + 12, 96))
        stems["cello_ost"].append(ev(b0 + 2.0, 1.75, r + 12, 88))
        if bar % 2 == 1:
            stems["cello_ost"].append(ev(b0 + 3.5, 0.42, r + 12, 94))

        for p in tones[:3]:
            stems["tremolo"].append(ev(b0, 3.90, p + 12, 70 + (12 if bar >= 8 else 0)))

        if bar >= 4:
            for p in choir_t:
                stems["oohs"].append(ev(b0, 3.85, p - 12, 68 + (10 if bar >= 12 else 0)))

        # Heavy half-time Keeper weight + ominous timpani pulse
        if bar % 2 == 0:
            stems["timpani"].append(ev(b0, 1.8, r + 12, 108))
            stems["taiko"].append(ev(b0, 0.8, 43, 102))
            toms.append((b0, 66.0))
        else:
            stems["taiko"].append(ev(b0 + 2.0, 0.6, 45, 88))
            stems["timpani"].append(ev(b0 + 3.5, 0.45, r + 12, 96))
            toms.append((b0 + 2.0, 72.0))
            toms.append((b0 + 3.5, 64.0))
            if bar in (7, 15):
                # Coiling low timpani rumble into phrase turnaround
                for i in range(4):
                    stems["timpani"].append(ev(b0 + 2.5 + i * 0.375, 0.32, n("A2"), 76 + i * 10))

        if bar % 4 == 0:
            stems["bells"].append(ev(b0, 3.8, n("D4"), 92))
            stems["bells"].append(ev(b0, 3.8, n("D5"), 68))

        if bar in (2, 6, 10, 14, 15):
            for p in CHORDS[ch][3]:
                stems["brass"].append(ev(b0, 3.6, n(p) - 12, 88))

    horn_lines = [
        (0.0,  [("D4", 3.0, 90), ("Eb4", 1.0, 86), ("D4", 3.0, 88), (None, 1.0, 0),
                ("Bb3", 2.0, 92), ("F4", 2.0, 88), ("E4", 2.5, 90), ("C#4", 1.5, 86)]),
        (16.0, [("D4", 2.0, 92), ("A4", 2.0, 96), ("G4", 2.0, 90), ("F4", 2.0, 88),
                ("Eb4", 3.0, 94), ("D4", 1.0, 88), ("C#4", 3.5, 96), (None, 0.5, 0)]),
        (32.0, [("D4", 2.0, 96), ("F4", 1.5, 92), ("A4", 2.5, 100), ("G4", 2.0, 94),
                ("Bb4", 2.5, 100), ("A4", 1.5, 94), ("E4", 2.5, 96), ("C#4", 1.5, 90)]),
        (48.0, [("G4", 2.5, 98), ("F4", 1.5, 92), ("D4", 3.0, 94), (None, 1.0, 0),
                ("Eb4", 2.0, 98), ("D4", 2.0, 94), ("C#4", 3.0, 102), ("A3", 1.0, 92)]),
    ]
    for st_b, phrase in horn_lines:
        add_mel(stems["horn"], st_b, phrase, gate=0.94)

    cel_lines = [
        (4.0,  [("D6", 1.0, 64), ("A5", 0.5, 58), ("G5", 0.5, 56), ("F5", 1.5, 60), (None, 0.5, 0)]),
        (20.0, [("D6", 1.0, 66), ("A5", 0.5, 60), ("G5", 0.5, 58), ("F5", 1.0, 60), ("E5", 1.0, 54)]),
        (36.0, [("F5", 0.5, 60), ("A5", 0.5, 64), ("D6", 1.5, 70), ("C#6", 1.5, 62)]),
        (52.0, [("A5", 1.0, 62), ("G5", 1.0, 58), ("F5", 1.5, 60), (None, 0.5, 0)]),
    ]
    for st_b, phrase in cel_lines:
        add_mel(stems["celesta"], st_b, phrase, gate=0.95)

    return {
        "name": "finale_hopeless",
        "bars": bars,
        "loop": True,
        "reverb_decay": 1.50,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": prog,
        "sub_style": "dread",
        "fx": [],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# Cue 2 (FINALE2 Re-timed): FUSION (D minor -> +2 st KEY CHANGE -> E minor, 7 bars = 10.500 s)
# Synced to FINALE2_FUSION.md:
#   0.000 (Bar 0): Pip's choice, flashes at 0.450 & 1.050
#   1.500 (Bar 1): Close-up in, brass shutters open (1.875), Pip drops inside
#   3.000 (Bar 2): Shutters snap shut; heat throw #1 (3.500) & #2 (4.650); Pip folds wings (5.625)
#   6.000 (Bar 4): Pulses match #1 (6.000) & #2 (6.750) -> vacuum implosion (7.200-7.492)
#   7.500 (Bar 5): REBIRTH FLASH (+2 st Dm -> Em key change!)
#   9.000 (Bar 6): BROOD-SCATTER BURST + anime battle pickup -> 10.500 (Bar 7) Battle downbeat!
# ---------------------------------------------------------------------------

def compose_fusion() -> Dict:
    """FINALE2 7-bar (10.500 s) Pip Fusion cinematic locked to FINALE2_FUSION.md."""
    bars = 7
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []
    SNARE, TOM_LO, CRASH = 38, 43, 49

    # --- BAR 0 (0.000 - 1.500 s, beats 0..4): PIP'S CHOICE (guttering flame, two lime flashes) ---
    for p in ["D3", "A3", "D4"]:
        stems["strings"].append(ev(0.0, 4.0, n(p), 54))
    stems["contrabass"].append(ev(0.0, 3.8, n("D2"), 62))
    # Flash #1 at 0.450 s (= beat 1.20) & Flash #2 at 1.050 s (= beat 2.80)
    add_mel(stems["celesta"], 1.20, [("D6", 0.45, 86), ("A5", 0.55, 80)], gate=0.96)
    add_mel(stems["celesta"], 2.80, [("F6", 0.45, 94), ("D6", 0.70, 90)], gate=0.96)
    add_mel(stems["harp"], 1.20, [("D5", 0.6, 76), ("A5", 0.8, 82)], gate=0.98)
    add_mel(stems["harp"], 2.80, [("F5", 0.6, 84), ("A5", 0.6, 88)], gate=0.98)

    # --- BAR 1 (1.500 - 3.000 s, beats 4..8): CLOSE-UP & BRASS SHUTTERS OPEN ---
    for p in ["D4", "A4", "E5", "F5"]:
        stems["oohs"].append(ev(4.0, 4.0, n(p), 74))
    for p in ["D4", "F4", "A4"]:
        stems["strings"].append(ev(4.0, 4.0, n(p), 68))
    stems["contrabass"].append(ev(4.0, 3.9, n("Bb1"), 72))
    harp_open = [
        ("D4", 0.4, 78), ("F4", 0.4, 80), ("A4", 0.4, 84), ("D5", 0.4, 86),
        ("E5", 0.4, 88), ("F5", 0.4, 92), ("A5", 0.6, 94), ("D6", 1.0, 96),
    ]
    add_mel(stems["harp"], 4.0, harp_open, gate=0.98)
    add_mel(stems["celesta"], 5.0, [("A5", 0.5, 84), ("D6", 0.5, 88), ("E6", 0.5, 92), ("F6", 1.2, 96)], gate=0.96)
    stems["horn"].append(ev(4.5, 3.2, n("F4"), 76))

    # --- BARS 2-3 (3.000 - 6.000 s, beats 8..16): INSIDE — SHUTTERS SNAP & TWO HEAT THROWS ---
    # 3.000 s (beat 8.0): Brass shutters snap shut
    stems["timpani"].append(ev(8.0, 0.8, n("D3"), 96))
    stems["bells"].append(ev(8.0, 1.5, n("D5"), 76))

    inside_chords = [
        (8.0,  2.0, "Dm", 86),
        (10.0, 2.0, "Gm", 96),   # Heat throw #1 (3.500 s = beat 9.33)
        (12.0, 2.0, "Eb", 104),  # Heat throw #2 (4.650 s = beat 12.40)
        (14.0, 2.0, "A7", 112),  # Pip pushes in & folds wings (5.625 s = beat 15.0)
    ]
    for bt, dur, ch, v in inside_chords:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        stems["cello_ost"].append(ev(bt, dur, r + 12, v - 4))
        for p in CHORDS[ch][1]:
            stems["tremolo"].append(ev(bt, dur, n(p) + 12, v))
        for p in CHORDS[ch][2]:
            stems["oohs"].append(ev(bt, dur, n(p), v - 8))
        for p in CHORDS[ch][3]:
            stems["horn"].append(ev(bt, dur, n(p), v - 4))

    # Heat throw flare stabs at beat 9.33 (3.50 s) & beat 12.40 (4.65 s)
    for flare_b, ch in [(9.33, "Gm"), (12.40, "Eb")]:
        stems["timpani"].append(ev(flare_b, 0.65, bass_midi(ch) + 12, 112))
        stems["taiko"].append(ev(flare_b, 0.45, 45, 108))
        toms.append((flare_b, 74.0))
        for p in CHORDS[ch][3]:
            stems["brass"].append(ev(flare_b, 0.9, n(p), 106))

    inside_mel = [
        ("A4", 1.0, 86), ("D5", 0.75, 92), ("F5", 1.25, 98),
        ("G5", 1.0, 102), ("Bb5", 1.5, 108), ("A5", 0.5, 104),
        ("G5", 0.75, 106), ("C#6", 1.25, 114),
    ]
    add_mel(stems["lead_vln"], 8.0, inside_mel, gate=0.95)
    add_mel(stems["lead_str"], 8.0, inside_mel, gate=0.95)

    # --- BAR 4 (6.000 - 7.500 s, beats 16..20): PULSES MATCH -> BREATHLESS VACUUM CUT ---
    # Beat 16.0 (6.000 s) Pulse #1 & Beat 18.0 (6.750 s) Pulse #2 -> Vacuum at 7.200-7.492 s!
    pulse_chords = [
        (16.0, 1.0, "C",  112),
        (17.0, 1.0, "D",  118),
        (18.0, 1.2, "B7", 126),  # Dominant pivot into E minor!
    ]
    for bt, dur, ch, v in pulse_chords:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        for p in CHORDS[ch][1]:
            stems["tremolo"].append(ev(bt, dur, n(p) + 12, v))
            stems["strings"].append(ev(bt, dur, n(p) + 12, v - 4))
        for p in CHORDS[ch][2]:
            stems["choir"].append(ev(bt, dur, n(p), v + 2))
            stems["choir"].append(ev(bt, dur, n(p) + 12, v - 4))
        for p in CHORDS[ch][3]:
            stems["brass"].append(ev(bt, dur, n(p), v))
            stems["horn"].append(ev(bt, dur, n(p), v + 2))

    add_mel(
        stems["lead_vln"],
        16.0,
        [("E6", 1.0, 116), ("F#6", 1.0, 122), ("D#6", 0.5, 124), ("F#6", 0.70, 127)],
        gate=0.95,
    )
    add_mel(
        stems["celesta"],
        16.0,
        [("E6", 0.5, 102), ("B5", 0.5, 104), ("F#6", 0.5, 110), ("D#6", 0.5, 114), ("F#6", 1.1, 120)],
        gate=0.95,
    )

    # Accelerating roll across beats 16.0 .. 19.15 (6.00 .. 7.18 s) into vacuum cut
    roll_pts = [16.0 + i * 0.25 for i in range(8)] + [18.0 + i * 0.125 for i in range(9)]
    for idx, bt in enumerate(roll_pts):
        frac = idx / max(1, len(roll_pts) - 1)
        v = int(80 + 46 * frac)
        stems["taiko"].append(ev(bt, 0.14, 45 if idx % 2 == 0 else 52, v))
        stems["drums"].append(ev(bt, 0.10, SNARE if frac > 0.3 else TOM_LO, v))
        stems["timpani"].append(ev(bt, 0.16, n("B2") if bt >= 18.0 else n("D3"), v))
        if idx % 2 == 0:
            snares.append(bt)
        if idx % 3 == 0:
            toms.append((bt, 82.0 + 42.0 * frac))

    # --- BAR 5 (7.500 - 9.000 s, beats 20..24): REBIRTH FLASH (+2 st E MINOR DETONATION!) ---
    stems["drums"].append(ev(20.0, 2.5, CRASH, 127))
    stems["drums"].append(ev(20.0, 0.3, 36, 127))
    kicks.append(20.0)
    stems["taiko"].append(ev(20.0, 0.8, 45, 127))
    stems["timpani"].append(ev(20.0, 1.8, n("E3"), 127))
    toms.append((20.0, 68.0))

    stems["bells"].append(ev(20.0, 3.8, n("E5"), 124))
    stems["bells"].append(ev(20.0, 3.8, n("B5"), 102))
    stems["contrabass"].append(ev(20.0, 3.9, n("E2"), 124))
    stems["bass"].append(ev(20.0, 3.9, n("E2"), 122))
    stems["gtr"].append(ev(20.0, 3.9, n("E3"), 116))
    stems["gtr"].append(ev(20.0, 3.9, n("B3"), 112))
    stems["gtr"].append(ev(20.0, 3.9, n("E4"), 108))

    for p in ["E4", "G4", "B4", "F#5", "E5"]:
        stems["strings"].append(ev(20.0, 3.9, n(p), 120))
    for p in ["E4", "B4", "E5", "G5", "B5"]:
        stems["choir"].append(ev(20.0, 3.9, n(p), 124))
    for p in ["E4", "G4", "B4", "E5"]:
        stems["brass"].append(ev(20.0, 2.4, n(p), 124))
        stems["horn"].append(ev(20.0, 3.6, n(p), 124))
    stems["trumpet"].append(ev(20.0, 2.2, n("E5"), 118))
    stems["trumpet"].append(ev(20.0, 2.2, n("B5"), 114))

    add_mel(
        stems["lead_vln"],
        20.0,
        [("E6", 2.0, 124), ("D6", 0.5, 118), ("E6", 0.5, 120), ("F#6", 1.0, 126)],
        gate=0.94,
    )
    add_mel(
        stems["lead_str"],
        20.0,
        [("E6", 2.0, 118), ("D6", 0.5, 112), ("E6", 0.5, 116), ("F#6", 1.0, 122)],
        gate=0.94,
    )
    harp_rebirth = ["E4", "G4", "B4", "E5", "F#5", "G5", "B5", "E6"]
    for i, nm in enumerate(harp_rebirth):
        stems["harp"].append(ev(20.25 + i * 0.35, 1.4, n(nm), 94 + i * 3))

    # --- BAR 6 (9.000 - 10.500 s, beats 24..28): BROOD-SCATTER BURST + BATTLE PICKUP ---
    stems["drums"].append(ev(24.0, 2.0, CRASH, 124))
    stems["drums"].append(ev(24.0, 0.3, 36, 126))
    kicks.append(24.0)
    stems["taiko"].append(ev(24.0, 0.6, 45, 126))
    stems["timpani"].append(ev(24.0, 1.4, n("E3"), 124))
    toms.append((24.0, 72.0))

    # Em (beats 24-26) -> B7 fanfare drive (beats 26-28) right into Battle Bar 0!
    for bt, dur, ch in [(24.0, 2.0, "Em"), (26.0, 1.95, "B7")]:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, 122))
        stems["bass"].append(ev(bt, dur, r, 120))
        for p in CHORDS[ch][2]:
            stems["choir"].append(ev(bt, dur, n(p), 120))
            stems["strings"].append(ev(bt, dur, n(p), 116))
        for p in CHORDS[ch][3]:
            stems["brass"].append(ev(bt, dur, n(p), 120))
            stems["horn"].append(ev(bt, dur, n(p), 122))

    pickup = [
        ("G6", 1.5, 124), ("F#6", 0.5, 120),
        ("E5", 0.5, 114), ("F#5", 0.5, 118), ("G5", 0.5, 122), ("B5", 0.5, 126),
    ]
    add_mel(stems["lead_vln"], 24.0, pickup, gate=0.92)
    add_mel(stems["horn"], 24.0, pickup, gate=0.90, shift=-12)
    add_mel(stems["celesta"], 24.0, [("G6", 0.5, 108), ("E6", 0.5, 104), ("B5", 0.5, 100), ("E6", 0.5, 110)], gate=0.95)
    for i, off in enumerate([27.0, 27.25, 27.5, 27.75]):
        stems["taiko"].append(ev(off, 0.20, 52 if i < 2 else 45, 108 + i * 6))
        stems["drums"].append(ev(off, 0.16, 48 if i == 0 else (45 if i == 1 else 43), 106 + i * 6))
        toms.append((off, 128.0 - i * 16.0))

    return {
        "name": "finale_fusion",
        "bars": bars,
        "loop": False,
        "end_fade_s": 0.015,
        "reverb_decay": 1.40,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("single_hb", 6.000, 6.600),
            ("single_hb", 6.750, 7.180),
            ("riser", 4.800, 7.190),
            ("sub_boom", 7.500, 8.850),
            ("sub_boom", 9.000, 10.100),
        ],
        # True 292 ms post-reverb vacuum silence right before Rebirth Flash (7.500 s)!
        "vacuum_cut": (7.200, 7.492),
    }


# ---------------------------------------------------------------------------
# Shared 32-bar Heroic Anime Theme Architecture (BATTLE & SKY — bar/phrase locked!)
# ---------------------------------------------------------------------------

BATTLE_PROG: List[Tuple[str, str | None]] = [
    # Section A (bars 0..7): Driving Heroic Main Theme
    ("Em", None), ("C", None),  ("D", None),  ("B7", None),
    ("Em", None), ("Am", None), ("C", "D"),   ("Em", None),
    # Section A' (bars 8..15): Theme Lifted + Counter-Fire
    ("Em", None), ("C", None),  ("D", None),  ("G", "B7"),
    ("C", None),  ("D", None),  ("Am", "B7"), ("Em", None),
    # Section B (bars 16..23): Soaring Bridge + Lantern Gothic Tribute (G major lift -> B7)
    ("G", None),  ("D", None),  ("Em", None), ("C", None),
    ("Am", None), ("B7", None), ("C", None),  ("B7", None),
    # Section C (bars 24..31): Blazing Anime Climax Chorus (IV - V - vi - V!)
    ("C", None),  ("D", None),  ("Em", None), ("Em/D", None),
    ("C", None),  ("D", None),  ("B7", None), ("B7", None),
]
assert len(BATTLE_PROG) == 32


def build_battle_or_sky(is_sky: bool) -> Dict:
    """Compose either finale_battle (grounded fierce heroic rock-orchestra) or finale_sky
    (massive airborne choir + lifted soaring melody + sky harp + fanfare brass) on the EXACT
    same 32-bar harmonic & phrase grid."""
    bars = 32
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    # ---- THE HEROIC ANIME MAIN MELODY (128 beats exact = 32 bars) ----
    # Stays strictly in the rich heroic power register (E5..F#6) with punchy anime phrasing & breathing rests!
    mel_A: List[Tuple[str | None, float, int]] = [
        ("E5", 0.75, 114), ("G5", 0.25, 104), ("B5", 1.5, 120), ("A5", 0.5, 110), ("G5", 0.5, 108), ("F#5", 0.5, 106),
        ("G5", 1.0, 114), ("E5", 0.5, 104), ("G5", 0.5, 108), ("C6", 1.5, 120), ("B5", 0.5, 112),
        ("A5", 1.0, 114), ("F#5", 0.5, 104), ("A5", 0.5, 108), ("D6", 1.5, 122), ("C6", 0.5, 114),
        ("B5", 1.5, 120), ("A5", 0.5, 110), ("F#5", 1.0, 112), ("D#5", 0.5, 110), ("F#5", 0.5, 114),
        # Bar 4 (Em): Lantern Gothic CALL reborn heroically in Em! (E-B-A-G-F#-G!)
        ("E5", 1.0, 118), ("B5", 0.5, 116), ("A5", 0.5, 112), ("G5", 1.0, 114), ("F#5", 0.5, 108), ("G5", 0.5, 110),
        ("A5", 1.5, 118), ("C6", 0.5, 114), ("E6", 1.5, 124), ("D6", 0.5, 116),
        ("C6", 1.0, 120), ("B5", 0.5, 112), ("C6", 0.5, 116), ("D6", 1.0, 122), ("F#6", 1.0, 124),
        ("E6", 2.0, 126), (None, 1.0, 0), ("B5", 0.5, 110), ("D6", 0.5, 114),
    ]

    mel_A2: List[Tuple[str | None, float, int]] = [
        ("E6", 1.0, 124), ("B5", 0.5, 112), ("G5", 0.5, 110), ("B5", 1.0, 116), ("E6", 1.0, 124),
        ("C6", 1.5, 120), ("B5", 0.5, 112), ("G5", 1.0, 114), ("C6", 0.5, 116), ("D6", 0.5, 118),
        ("D6", 1.5, 122), ("C6", 0.5, 114), ("A5", 1.0, 116), ("F#5", 0.5, 110), ("A5", 0.5, 114),
        ("B5", 1.5, 120), ("D6", 0.5, 118), ("D#6", 1.5, 124), ("B5", 0.5, 116),
        ("E6", 1.5, 126), ("D6", 0.5, 118), ("C6", 1.0, 120), ("G5", 0.5, 110), ("C6", 0.5, 116),
        ("D6", 1.5, 124), ("C6", 0.5, 116), ("A5", 1.0, 116), ("D6", 1.0, 122),
        ("C6", 1.0, 120), ("A5", 1.0, 114), ("B5", 1.0, 120), ("D#6", 1.0, 124),
        ("E6", 2.0, 126), (None, 2.0, 0),
    ]

    mel_B: List[Tuple[str | None, float, int]] = [
        ("D6", 2.0, 120), ("B5", 1.0, 114), ("G5", 1.0, 110),
        ("A5", 2.5, 116), ("F#5", 0.5, 108), ("G5", 0.5, 110), ("A5", 0.5, 112),
        ("B5", 2.0, 120), ("G5", 1.0, 112), ("E5", 1.0, 108),
        ("G5", 2.0, 114), ("C6", 1.0, 118), ("D6", 1.0, 120),
        ("E6", 2.0, 124), ("C6", 1.0, 118), ("A5", 1.0, 114),
        ("B5", 2.5, 120), ("D#6", 1.5, 124),
        ("E6", 1.5, 126), ("D6", 0.5, 118), ("C6", 1.0, 120), ("E6", 1.0, 124),
        ("D#6", 2.0, 126), ("F#6", 1.0, 126), ("B5", 1.0, 120),
    ]

    mel_C: List[Tuple[str | None, float, int]] = [
        ("E6", 1.5, 126), ("D6", 0.5, 118), ("C6", 1.0, 122), ("B5", 0.5, 116), ("C6", 0.5, 118),
        ("D6", 1.5, 126), ("E6", 0.5, 120), ("F#6", 1.5, 126), ("D6", 0.5, 118),
        ("E6", 2.0, 126), ("B5", 1.0, 120), ("G5", 0.5, 114), ("A5", 0.5, 116),
        ("B5", 2.5, 124), ("G5", 0.5, 114), ("A5", 0.5, 116), ("B5", 0.5, 120),
        ("C6", 1.5, 124), ("B5", 0.5, 116), ("C6", 1.0, 120), ("E6", 1.0, 126),
        ("D6", 1.5, 126), ("C6", 0.5, 118), ("D6", 1.0, 122), ("F#6", 1.0, 126),
        ("F#6", 1.5, 126), ("E6", 0.5, 120), ("D#6", 1.5, 126), ("B5", 0.5, 118),
        ("B5", 1.5, 124), (None, 1.0, 0), ("F#5", 0.5, 114), ("G5", 0.5, 118), ("B5", 0.5, 122),
    ]

    full_mel = mel_A + mel_A2 + mel_B + mel_C
    assert abs(sum(x[1] for x in full_mel) - 128.0) < 1e-4

    # Lead voice crafting:
    # - BATTLE: Bold French Horn + Warmed Violin Ensemble + Orchestra Strings doubling -> muscular & heroic!
    #           Trumpet enters ONLY in Chorus C (bars 24-31) for a genuine climax build!
    # - SKY:    Full lifted lead! Warmed Violin + Bright Trumpet + French Horn + SOARING SOPRANO CHOIR
    #           singing the main hook & chorus in blazing cathedral octaves!
    add_mel(stems["horn"], 0.0, full_mel, gate=0.90, shift=-12)
    add_mel(stems["lead_vln"], 0.0, full_mel, gate=0.90, shift=0)
    add_mel(stems["lead_str"], 0.0, full_mel, gate=0.92, shift=0)  # Lush ensemble body behind solo violin!

    if is_sky:
        # Sky lifts dramatically: Trumpet fanfare doubling across A/A'/C + MASSIVE CHOIR singing the anthem!
        add_mel(stems["trumpet"], 0.0, mel_A + mel_A2, gate=0.84, shift=0)
        add_mel(stems["trumpet"], 96.0, mel_C, gate=0.86, shift=0)
        # Soaring high choir singing the entire melody in A', B, and C!
        add_mel(stems["choir"], 0.0, mel_A, gate=0.94, shift=0)
        add_mel(stems["choir"], 32.0, mel_A2, gate=0.94, shift=0)
        add_mel(stems["choir"], 64.0, mel_B + mel_C, gate=0.95, shift=0)
    else:
        # Battle keeps A & A' grounded and fierce; brings Trumpet in for Chorus C build!
        add_mel(stems["trumpet"], 96.0, mel_C, gate=0.84, shift=0)

    # Bar-by-bar orchestration
    for bar, (ch1, ch2) in enumerate(BATTLE_PROG):
        b0 = bar * 4.0
        sec = "A" if bar < 8 else ("A2" if bar < 16 else ("B" if bar < 24 else "C"))
        r = bass_midi(ch1)

        # 1. Muscular low-mid spiccato string ostinato (Viola + Cello + Pizzicato)
        ost_style = "gallop" if sec == "B" else "anime16"
        add_string_ostinato(
            stems["viola_ost"], stems["cello_ost"], stems["pizz_ost"], bar, ch1, ch2,
            style=ost_style, vel=98 if is_sky else 92,
        )

        # 2. Wide orchestral string chords (B & C in Battle; ALL 32 bars in Sky!)
        if is_sky or sec in ("B", "C") or bar >= 12:
            for half, ch in enumerate([ch1, ch2 or ch1]):
                if half == 1 and ch2 is None:
                    continue
                dur = 1.90 if ch2 is not None else 3.85
                hb = b0 + half * 2.0
                for p in CHORDS[ch][2]:
                    stems["strings"].append(ev(hb, dur, n(p), 88 if is_sky else 74))

        # 3. Punchy Brass Stabs!
        if sec in ("A", "A2"):
            add_brass_stabs(stems["brass"], bar, ch1, ch2, pattern="drive" if is_sky else "syncopated", vel=106 if is_sky else 98)
        elif sec == "B":
            if is_sky or bar in (16, 20, 21, 22, 23):
                add_brass_stabs(stems["brass"], bar, ch1, ch2, pattern="down", vel=102 if is_sky else 90)
        else:
            add_brass_stabs(stems["brass"], bar, ch1, ch2, pattern="drive", vel=112 if is_sky else 104)

        # 4. Choir: Battle holds choir back until late B / Chorus C; SKY blasts FULL CATHEDRAL CHOIR on EVERY bar!
        if is_sky:
            for half, ch in enumerate([ch1, ch2 or ch1]):
                if half == 1 and ch2 is None:
                    continue
                dur = 1.92 if ch2 is not None else 3.88
                hb = b0 + half * 2.0
                v_ch = 112 if sec in ("A", "A2") else (106 if sec == "B" else 120)
                for p in CHORDS[ch][2]:
                    stems["choir"].append(ev(hb, dur, n(p), v_ch))
                    stems["choir"].append(ev(hb, dur, n(p) + 12, v_ch - 6))
                stems["oohs"].append(ev(hb, dur, n(CHORDS[ch][2][2]) + 12, 92))
        elif sec == "C" or (sec == "B" and bar >= 21):
            for half, ch in enumerate([ch1, ch2 or ch1]):
                if half == 1 and ch2 is None:
                    continue
                dur = 1.90 if ch2 is not None else 3.85
                hb = b0 + half * 2.0
                v_ch = 92 if sec == "C" else 76
                for p in CHORDS[ch][2]:
                    stems["choir"].append(ev(hb, dur, n(p), v_ch))

        # 5. Lantern Gothic texture + Airborne Sky Harp/Celesta!
        if sec == "B":
            tones = [n(x) for x in CHORDS[ch1][2]]
            seq = [0, 1, 2, 1, 2, 0, 1, 2]
            for i in range(16):
                stems["harp"].append(ev(b0 + i * 0.25, 0.30, tones[seq[i % 8]] + (12 if is_sky else 0), 86 if is_sky else 74))
                if not is_sky:
                    stems["harpsichord"].append(ev(b0 + i * 0.25, 0.22, tones[seq[i % 8]], 68))
        elif is_sky:
            # Radiant sky harp + celesta cascades floating through the clouds!
            tones = [n(x) for x in CHORDS[ch1][2]]
            ext = tones + [tones[0] + 12, tones[1] + 12, tones[2] + 12, tones[1] + 12, tones[0] + 12]
            for i in range(8):
                stems["harp"].append(ev(b0 + i * 0.5, 0.60, ext[i], 90))
            if bar % 2 == 0:
                stems["celesta"].append(ev(b0, 1.5, tones[2] + 12, 78))

        # 6. Bell Isle Tubular Bells!
        bell_bars = {0, 8, 16, 24, 28} if not is_sky else {0, 4, 8, 12, 16, 20, 24, 26, 28, 30}
        if bar in bell_bars:
            bell_note = "E5" if ch1.startswith("Em") else ("G5" if ch1 == "G" else ("B5" if ch1 == "B7" else "E5"))
            stems["bells"].append(ev(b0, 2.8, n(bell_note), 108 if is_sky else 92))
            if is_sky:
                stems["bells"].append(ev(b0, 2.8, n(bell_note) + 12, 82))

        # 7. Driving Bass + Rock Guitar + Contrabass weight
        add_bass_drive(
            stems["bass"], stems["gtr"], bar, ch1, ch2,
            style="bridge" if (sec == "B" and not is_sky) else "anime_rock",
            vel=112 if is_sky else 108,
        )
        stems["contrabass"].append(ev(b0, 3.85, r, 98 if is_sky else 88))

        # 8. Fast driving anime drums, taiko & toms!
        fill = "none"
        if bar in (7, 15, 23):
            fill = "tom_run"
        elif bar == 31:
            fill = "big_turn"
        elif is_sky and bar in (3, 11, 19, 27):
            fill = "tom_run"
        crash = bar in (0, 8, 16, 24) or (is_sky and bar in (4, 12, 20, 28))
        add_anime_drums(
            stems["drums"], stems["taiko"], stems["timpani"],
            kicks, snares, toms, bar, r,
            style="sky" if is_sky else "battle",
            fill=fill, crash=crash,
        )

    return {
        "name": "finale_sky" if is_sky else "finale_battle",
        "bars": bars,
        "loop": True,
        "reverb_decay": 1.48 if is_sky else 1.12,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": [c[0] for c in BATTLE_PROG],
        "sub_style": "sky" if is_sky else "battle",
        "fx": [],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# Cue 5: CLASH (E harmonic minor, 16 bars = 24.0 s, seamless loop — PEAK!)
# ---------------------------------------------------------------------------

def compose_clash() -> Dict:
    """Last-stand beam clash: unstoppable surging anime anthem! Strictly in golden power register (B4-F#6)."""
    bars = 16
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog: List[Tuple[str, str | None]] = [
        ("Em", None), ("C", None),  ("D", None),  ("B7", None),
        ("Em", None), ("Am", None), ("C", "D"),   ("B7", None),
        ("C", None),  ("D", None),  ("Em", None), ("G", "D"),
        ("Am", None), ("C", None),  ("B7", None), ("B7", None),
    ]
    assert len(prog) == bars

    # Purpose-built surging beam-clash anthem (zero octave-clamping jumps; pure unstoppable upward drive!)
    clash_mel: List[Tuple[str | None, float, int]] = [
        # Wave 1 (Bars 0-3): Pushing back the dark!
        ("B5", 0.5, 118), ("E6", 1.5, 126), ("D6", 0.5, 118), ("E6", 0.5, 122), ("B5", 1.0, 118),
        ("C6", 0.5, 118), ("E6", 1.5, 126), ("D6", 0.5, 118), ("C6", 0.5, 116), ("B5", 1.0, 118),
        ("A5", 0.5, 116), ("D6", 1.5, 126), ("E6", 0.5, 122), ("F#6", 1.5, 126),
        ("D#6", 1.5, 126), ("B5", 0.5, 118), ("F#6", 1.5, 126), ("D#6", 0.5, 120),
        # Wave 2 (Bars 4-7): Pip's lime surging through the beam!
        ("E6", 1.0, 126), ("B5", 0.5, 118), ("A5", 0.5, 114), ("G5", 1.0, 118), ("B5", 0.5, 118), ("E6", 0.5, 124),
        ("E6", 1.5, 126), ("C6", 0.5, 118), ("A5", 1.0, 118), ("C6", 0.5, 120), ("E6", 0.5, 124),
        ("E6", 1.0, 126), ("C6", 1.0, 120), ("D6", 1.0, 124), ("F#6", 1.0, 126),
        ("D#6", 2.0, 126), ("F#6", 1.5, 126), ("B5", 0.5, 120),
        # Wave 3 (Bars 8-11): All-out heroic climax!
        ("E6", 1.5, 126), ("D6", 0.5, 120), ("C6", 1.0, 122), ("E6", 1.0, 126),
        ("F#6", 1.5, 126), ("E6", 0.5, 120), ("D6", 1.0, 122), ("F#6", 1.0, 126),
        ("E6", 2.0, 126), ("B5", 1.0, 120), ("E6", 1.0, 126),
        ("D6", 1.5, 124), ("B5", 0.5, 118), ("A5", 1.0, 118), ("D6", 1.0, 124),
        # Wave 4 (Bars 12-15): Final desperate surge -> turnaround!
        ("E6", 1.0, 126), ("C6", 0.5, 120), ("A5", 0.5, 116), ("C6", 1.0, 120), ("E6", 1.0, 126),
        ("E6", 1.5, 126), ("D6", 0.5, 120), ("C6", 1.0, 122), ("E6", 1.0, 126),
        ("D#6", 1.5, 126), ("B5", 0.5, 120), ("D#6", 1.0, 124), ("F#6", 1.0, 126),
        ("F#6", 2.0, 126), ("B5", 0.5, 118), ("C6", 0.5, 120), ("D#6", 1.0, 126),
    ]
    assert abs(sum(x[1] for x in clash_mel) - 64.0) < 1e-4

    # Massive blazing unison anthem: Choir Soprano + French Horn + Trumpet + Lead Strings + Violin!
    add_mel(stems["lead_vln"], 0.0, clash_mel, gate=0.90, shift=0)
    add_mel(stems["lead_str"], 0.0, clash_mel, gate=0.92, shift=0)
    add_mel(stems["trumpet"],  0.0, clash_mel, gate=0.86, shift=0)
    add_mel(stems["horn"],     0.0, clash_mel, gate=0.90, shift=-12)
    add_mel(stems["choir"],    0.0, clash_mel, gate=0.94, shift=0)

    for bar, (ch1, ch2) in enumerate(prog):
        b0 = bar * 4.0
        r = bass_midi(ch1)
        add_string_ostinato(stems["viola_ost"], stems["cello_ost"], stems["pizz_ost"], bar, ch1, ch2, style="clash16", vel=104)
        add_brass_stabs(stems["brass"], bar, ch1, ch2, pattern="clash", vel=114)
        add_bass_drive(stems["bass"], stems["gtr"], bar, ch1, ch2, style="clash", vel=116)
        stems["contrabass"].append(ev(b0, 3.85, r, 108))

        for half, ch in enumerate([ch1, ch2 or ch1]):
            if half == 1 and ch2 is None:
                continue
            dur = 1.92 if ch2 is not None else 3.88
            hb = b0 + half * 2.0
            for p in CHORDS[ch][2]:
                stems["tremolo"].append(ev(hb, dur, n(p), 98))
                stems["strings"].append(ev(hb, dur, n(p), 94))
                stems["choir"].append(ev(hb, dur, n(p), 118))
                stems["choir"].append(ev(hb, dur, n(p) + 12, 108))

        if bar % 2 == 0:
            stems["bells"].append(ev(b0, 2.4, n("E5") if bar % 4 == 0 else n("B5"), 114))

        fill = "big_turn" if bar in (7, 15) else ("tom_run" if bar in (3, 11) else "none")
        add_anime_drums(
            stems["drums"], stems["taiko"], stems["timpani"],
            kicks, snares, toms, bar, r,
            style="clash", fill=fill, crash=(bar % 4 == 0),
        )

    return {
        "name": "finale_clash",
        "bars": bars,
        "loop": True,
        "reverb_decay": 1.30,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": [c[0] for c in prog],
        "sub_style": "clash",
        "fx": [],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# Cue 6: DAWN (Em -> A7 -> D MAJOR!, 9 bars = 13.500 s, one-shot resolution)
# ---------------------------------------------------------------------------

def compose_dawn() -> Dict:
    """The Curfew Keeper bursts -> stolen lights return -> radiant D MAJOR sunrise!"""
    bars = 9
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        ("Em", "A7"),     # Bar 0: ii -> V7 of D major! (the Keeper bursts!)
        ("Dmaj", None),   # Bar 1: FIRST DAWN! (t = 1.500 s)
        ("G/D", None),    # Bar 2
        ("A/C#", None),   # Bar 3
        ("Bm7", None),    # Bar 4
        ("Gmaj7", None),  # Bar 5
        ("A6", None),     # Bar 6
        ("Dmaj9", None),  # Bar 7: radiant bloom
        ("Dmaj9", None),  # Bar 8: natural decay tail to silence
    ]
    assert len(prog) == bars

    stems["drums"].append(ev(0.0, 2.5, 49, 108))
    stems["timpani"].append(ev(0.0, 1.4, n("E3"), 102))
    stems["timpani"].append(ev(2.0, 1.4, n("A2"), 108))
    stems["timpani"].append(ev(4.0, 2.4, n("D3"), 106))
    stems["drums"].append(ev(4.0, 3.2, 49, 98))

    gliss = ["E4", "G4", "B4", "C#5", "E5", "G5", "A5", "C#6", "D6"]
    for i, nm in enumerate(gliss):
        stems["harp"].append(ev(0.25 + i * 0.44, 1.4, n(nm), 88 + i * 3))

    for bar, (ch1, ch2) in enumerate(prog):
        b0 = bar * 4.0
        if bar == 8:
            stems["celesta"].append(ev(b0, 3.4, n("D6"), 66))
            stems["bells"].append(ev(b0, 3.6, n("D5"), 58))
            continue

        if bar == 0:
            for half, ch in enumerate(["Em", "A7"]):
                hb = b0 + half * 2.0
                r = bass_midi(ch)
                stems["contrabass"].append(ev(hb, 1.95, r, 100))
                for p in CHORDS[ch][2]:
                    stems["strings"].append(ev(hb, 1.95, n(p), 102))
                    stems["choir"].append(ev(hb, 1.95, n(p), 104))
                for p in CHORDS[ch][3]:
                    stems["brass"].append(ev(hb, 1.90, n(p), 98))
                    stems["horn"].append(ev(hb, 1.95, n(p), 104))
            continue

        r = bass_midi(ch1)
        dur = 5.8 if bar == 7 else 3.92
        vel_fade = 1.0 if bar <= 5 else (0.86 if bar == 6 else 0.72)

        stems["contrabass"].append(ev(b0, dur, r, int(90 * vel_fade)))
        for p in CHORDS[ch1][1]:
            stems["strings"].append(ev(b0, dur, n(p), int(98 * vel_fade)))
            stems["strings"].append(ev(b0, dur, n(p) - 12, int(80 * vel_fade)))
        for p in CHORDS[ch1][2]:
            stems["choir"].append(ev(b0, dur, n(p), int(96 * vel_fade)))
            stems["oohs"].append(ev(b0, dur, n(p) + 12, int(80 * vel_fade)))

        if bar <= 5:
            for p in CHORDS[ch1][3]:
                stems["horn"].append(ev(b0, 3.85, n(p), int(88 * vel_fade)))

        tones = [n(x) for x in CHORDS[ch1][1]]
        arp_seq = [0, 1, 2, 3, 2, 3, 1, 2]
        n_steps = 4 if bar == 7 else 8
        for i in range(n_steps):
            stems["harp"].append(ev(b0 + i * 0.5, 1.1, tones[arp_seq[i]], int((84 - i * 2) * vel_fade)))
            if i in (0, 2, 4, 6):
                stems["celesta"].append(ev(b0 + i * 0.5, 1.0, tones[arp_seq[i]] + 12, int(74 * vel_fade)))

        if bar in (1, 3, 5, 7):
            bell_p = "D5" if bar in (1, 7) else ("A5" if bar == 3 else "G5")
            stems["bells"].append(ev(b0, 3.8, n(bell_p), int(96 * vel_fade)))

    # Silky solo violin + lush ensemble singing Lantern Gothic CALL reborn in golden D MAJOR!
    dawn_mel: List[Tuple[str | None, float, int]] = [
        ("B5", 1.5, 102), ("A5", 0.5, 98), ("C#6", 1.5, 108), ("E6", 0.5, 110),
        ("D6", 1.5, 112), ("A5", 0.5, 102), ("G5", 0.5, 100), ("F#5", 1.5, 104),
        ("G5", 1.0, 104), ("A5", 0.5, 100), ("B5", 1.5, 108), ("D6", 1.0, 108),
        ("C#6", 1.5, 106), ("B5", 0.5, 100), ("A5", 1.5, 102), ("F#5", 0.5, 96),
        ("F#5", 1.5, 102), ("A5", 0.5, 100), ("D6", 2.0, 108),
        ("B5", 1.5, 102), ("A5", 0.5, 96), ("G5", 1.0, 96), ("F#5", 1.0, 94),
        ("E5", 1.5, 94), ("F#5", 0.5, 92), ("A5", 2.0, 98),
        ("F#5", 1.5, 90), ("E5", 0.5, 84), ("D5", 4.0, 88),
    ]
    add_mel(stems["lead_vln"], 0.0, dawn_mel, gate=0.96)
    add_mel(stems["lead_str"], 0.0, dawn_mel, gate=0.96)

    return {
        "name": "finale_dawn",
        "bars": bars,
        "loop": False,
        "reverb_decay": 1.90,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("dawn_burst", 0.0, 2.2),
        ],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue A: PULL (The pull + Last link + Fall, 7 bars = 10.500 s, D harmonic minor)
# ---------------------------------------------------------------------------

def compose_pull() -> Dict:
    """Held breath that strains to breaking point, snaps at 7.500 s, and drops into shaft silence."""
    bars = 7
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    # Bars 0-2 (0.0 - 4.5 s, beats 0..12): Wick braces; chain goes taut; cracks spread
    pull_chords = [
        (0.0, 4.0, "Dm",   84),
        (4.0, 4.0, "Dm/F", 96),
        (8.0, 4.0, "Eb",  108),  # Dark Phrygian strain as lantern disappears into mouth!
    ]
    for bt, dur, ch, v in pull_chords:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        for i in range(4):
            stems["cello_ost"].append(ev(bt + i * 1.0, 0.72, r + 12, v - 6 + i * 3))
        for p in CHORDS[ch][1]:
            stems["tremolo"].append(ev(bt, dur, n(p) + 12, v))
        for p in CHORDS[ch][3]:
            stems["brass"].append(ev(bt, dur, n(p) - 12, v - 8))

    # Straining French horn climbing against the pull
    add_mel(
        stems["horn"],
        0.5,
        [("D4", 3.5, 86), ("F4", 3.5, 96), ("G4", 2.0, 106), ("Bb4", 2.5, 114)],
        gate=0.96,
    )
    # Tight tension hits aligned to HOLLOW2's three jerks (1.00, 2.20, 3.40 s) & lantern-in-mouth (4.30 s)!
    for bt in [0.0, 2.67, 5.87, 9.07, 11.47]:
        stems["timpani"].append(ev(bt, 0.65, n("D3"), int(86 + bt * 2.8)))
        toms.append((bt, 68.0))
    stems["bells"].append(ev(11.47, 1.8, n("D4"), 92))  # 4.30 s: lantern swallowed into mouth!

    # Bar 3 (4.5 - 6.0 s, beats 12..16): Floor gives at 5.250 s (beat 14.0) -> Wick HANGS!
    stems["contrabass"].append(ev(12.0, 2.0, n("Eb2"), 112))
    stems["timpani"].append(ev(14.0, 1.4, n("D3"), 122))
    stems["taiko"].append(ev(14.0, 0.7, 43, 120))
    toms.append((14.0, 62.0))
    # Floor vanishes at beat 14 -> bass drops out, leaving high suspended A/Bb cluster!
    for p in ["A4", "Bb4", "E5", "A5", "Bb5"]:
        stems["tremolo"].append(ev(14.0, 5.7, n(p), 112))
    for p in ["C#4", "G4", "A4"]:
        stems["brass"].append(ev(14.0, 5.7, n(p), 114))
        stems["oohs"].append(ev(14.0, 5.7, n(p) + 12, 96))

    # Bar 4 (6.0 - 7.5 s, beats 16..20): Last link strains to snapping point right before 7.500 s!
    stems["horn"].append(ev(14.0, 5.65, n("A4"), 116))
    stems["lead_vln"].append(ev(16.0, 3.65, n("Bb5"), 108))
    add_mel(
        stems["celesta"],
        16.0,
        [("D6", 0.5, 86), ("C#6", 0.5, 92), ("A5", 0.5, 96), ("Bb5", 0.5, 102), ("D6", 0.5, 108), ("C#6", 1.1, 114)],
        gate=0.90,
    )
    for idx, bt in enumerate([16.0, 16.5, 17.0, 17.5, 18.0, 18.25, 18.5, 18.75, 19.0, 19.25, 19.5]):
        v = int(84 + idx * 4)
        stems["timpani"].append(ev(bt, 0.16, n("A2"), v))
        stems["taiko"].append(ev(bt, 0.15, 45 if idx % 2 == 0 else 52, v))

    # Bars 5-6 (7.5 - 10.5 s, beats 20..28): SNAP & TOTAL DROP-OUT INTO SHAFT FALL!
    # Zero orchestra! Only shaft_drop FX + lonely fading lantern ledge bounce at 8.10 s (beat 21.6, HOLLOW2)!
    add_mel(
        stems["celesta"],
        21.6,
        [("F5", 0.5, 62), ("D5", 0.9, 48), ("A4", 1.4, 34)],
        gate=0.98,
    )

    return {
        "name": "finale_pull",
        "bars": bars,
        "loop": False,
        "end_fade_s": 0.90,
        "reverb_decay": 1.60,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("chain_strain", 1.500, 7.380),
            ("shaft_drop",   7.500, 10.450),
        ],
        # Crisp 110 ms breath right before the 7.500 s link snap!
        "vacuum_cut": (7.385, 7.495),
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue B: HOLLOW (Sparse subterranean dread under chain fights, 16 bars = 24.000 s, loop)
# ---------------------------------------------------------------------------

def compose_hollow() -> Dict:
    """Sparse, tense subterranean dread in D harmonic minor for the 5 Hollow chain-fight rooms."""
    bars = 16
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        "Dm", "Dm", "Bb", "A",
        "Dm", "Gm", "Eb", "A7",
        "Dm", "Dm/F", "Bb", "Gm",
        "Dm", "Eb", "Gm", "A7",
    ]
    assert len(prog) == bars

    for bar, ch in enumerate(prog):
        b0 = bar * 4.0
        r = bass_midi(ch)
        tones = [n(x) for x in CHORDS[ch][1]]
        choir_t = [n(x) for x in CHORDS[ch][2]]

        # Deep subterranean contrabass anchor
        stems["contrabass"].append(ev(b0, 2.4, r, 84))

        # Tight, skeletal 3+3+2 low pizzicato & muted cello shadow pulse (dark subterranean dread!)
        pizz_seq = [(0.0, 0, 70), (0.75, 2, 58), (1.5, 1, 64), (2.5, 2, 56), (3.25, 3, 62)]
        for off, ti, v in pizz_seq:
            p = tones[ti]
            stems["pizz_ost"].append(ev(b0 + off, 0.22, p, v))
        stems["cello_ost"].append(ev(b0, 1.40, r + 12, 78))
        stems["cello_ost"].append(ev(b0 + 2.0, 1.35, r + 12, 70))
        if bar % 2 == 1:
            stems["cello_ost"].append(ev(b0 + 3.5, 0.42, r + 12, 74))

        # Subtle dark sustained viola/string shadow drone from bar 0 (tense, never playful!)
        stems["tremolo"].append(ev(b0, 3.88, tones[0] + 12, 46 + (12 if bar >= 8 else 0)))
        if bar in (2, 3, 6, 7, 10, 13, 14, 15):
            stems["tremolo"].append(ev(b0, 3.88, tones[1] + 12, 50 + (8 if bar >= 8 else 0)))

        # Sparse muffled subterranean taiko heartbeat (no rock kit!)
        if bar % 2 == 0:
            stems["taiko"].append(ev(b0, 0.55, 43, 82))
            toms.append((b0, 62.0))
        else:
            stems["taiko"].append(ev(b0 + 2.5, 0.45, 45, 70))
            stems["taiko"].append(ev(b0 + 3.5, 0.35, 43, 74))
            toms.append((b0 + 3.5, 58.0))

        # Ghostly low oohs swell
        if bar in (4, 6, 8, 10, 13, 15):
            for p in choir_t[:2]:
                stems["oohs"].append(ev(b0, 3.80, p - 12, 58))

        # Distant subterranean bell resonance every 8 bars
        if bar in (0, 8):
            stems["bells"].append(ev(b0, 3.8, n("D4"), 64))

    # Pip's flickering lone spark in the dark (water-drop celesta fragments)
    pip_sparks = [
        (2.0,  [("D6", 0.5, 68), ("A5", 0.5, 60), ("F5", 1.0, 56)]),
        (10.5, [("Bb5", 0.5, 66), ("A5", 0.5, 62), ("E5", 1.0, 54)]),
        (18.0, [("D6", 0.5, 70), ("F6", 0.5, 64), ("A5", 1.0, 58)]),
        (26.0, [("G5", 0.5, 64), ("Eb5", 0.5, 60), ("C#5", 1.2, 58)]),
        (34.0, [("A5", 0.5, 68), ("F5", 0.5, 62), ("D6", 1.0, 72)]),
        (46.0, [("Bb5", 0.5, 66), ("G5", 0.5, 60), ("F5", 1.0, 56)]),
        (54.0, [("Eb6", 0.5, 68), ("D6", 0.5, 64), ("C#6", 1.2, 66)]),
    ]
    for st_b, phrase in pip_sparks:
        add_mel(stems["celesta"], st_b, phrase, gate=0.95)

    # Mournful shadow horn/viola fragments in bars 8..15
    shadow_horn = [
        (32.0, [("D4", 2.0, 72), ("F4", 1.5, 68), ("E4", 2.5, 74), ("D4", 2.0, 68)]),
        (48.0, [("G4", 2.0, 74), ("F4", 1.5, 70), ("Eb4", 2.5, 76), ("C#4", 2.0, 74)]),
    ]
    for st_b, phrase in shadow_horn:
        add_mel(stems["horn"], st_b, phrase, gate=0.94)

    return {
        "name": "finale_hollow",
        "bars": bars,
        "loop": True,
        "reverb_decay": 1.65,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": prog,
        "sub_style": "hollow",
        "fx": [],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue C: REUNITE (Lantern found -> link hooked -> warm heroic lift, 4 bars = 6.000 s)
# ---------------------------------------------------------------------------

def compose_reunite() -> Dict:
    """Wick finds the lantern, hooks the split link (2.250 s), pulls tight -> light returns (3.000 s)!"""
    bars = 4
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    # Bar 0 (0.0 - 1.5 s, beats 0..4): Seeing the lantern in the dark (Dm9)
    stems["contrabass"].append(ev(0.0, 3.9, n("D2"), 76))
    for p in ["D4", "F4", "A4", "E5"]:
        stems["strings"].append(ev(0.0, 3.9, n(p), 66))
    add_mel(stems["harp"], 0.0, [("D4", 0.5, 76), ("A4", 0.5, 80), ("D5", 0.5, 84), ("E5", 0.5, 86), ("F5", 1.0, 88), ("A5", 1.0, 90)], gate=0.98)
    add_mel(stems["celesta"], 0.5, [("A5", 0.5, 80), ("D6", 1.0, 86), ("E6", 1.5, 90)], gate=0.96)

    # Bar 1 (1.5 - 3.0 s, beats 4..8): Threading link (BbMaj7 -> Csus4) + LOCK CLICK at 2.250 s (beat 6.0)!
    for bt, dur, ch, v in [(4.0, 2.0, "BbMaj7", 88), (6.0, 2.0, "Csus4", 100)]:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        for p in CHORDS[ch][1]:
            stems["strings"].append(ev(bt, dur, n(p) + 12, v - 4))
        for p in CHORDS[ch][2]:
            stems["oohs"].append(ev(bt, dur, n(p), v - 6))
        for p in CHORDS[ch][3]:
            stems["horn"].append(ev(bt, dur, n(p), v))
    # Metallic link lock chime right on beat 6.0 (2.250 s)
    stems["bells"].append(ev(6.0, 1.8, n("A5"), 94))
    stems["celesta"].append(ev(6.0, 1.0, n("E6"), 102))
    stems["timpani"].append(ev(6.0, 0.8, n("C3"), 92))
    add_mel(stems["harp"], 4.0, [("Bb4", 0.5, 84), ("D5", 0.5, 86), ("F5", 0.5, 90), ("A5", 0.5, 94), ("G5", 0.5, 96), ("C6", 0.5, 100), ("D6", 0.5, 104), ("E6", 0.5, 108)], gate=0.98)

    # Bars 2-3 (3.0 - 6.0 s, beats 8..16): LIGHT RETURNS! Warm heroic bloom (Dmaj9 -> A/C# -> Dm9)
    stems["drums"].append(ev(8.0, 2.5, 49, 98))
    stems["timpani"].append(ev(8.0, 1.8, n("D3"), 108))
    stems["bells"].append(ev(8.0, 3.8, n("D5"), 106))
    stems["bells"].append(ev(8.0, 3.8, n("A5"), 88))
    for bt, dur, ch, v in [(8.0, 4.0, "Dmaj9", 106), (12.0, 2.0, "A/C#", 96), (14.0, 1.95, "Dm9", 92)]:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        for p in CHORDS[ch][1]:
            stems["strings"].append(ev(bt, dur, n(p), v))
        for p in CHORDS[ch][2]:
            stems["choir"].append(ev(bt, dur, n(p), v - 4))
            stems["oohs"].append(ev(bt, dur, n(p) + 12, v - 14))
        for p in CHORDS[ch][3]:
            stems["horn"].append(ev(bt, dur, n(p), v))

    lift_mel = [
        ("F#5", 1.5, 108), ("A5", 0.5, 104), ("D6", 2.0, 114),
        ("C#6", 1.0, 106), ("A5", 1.0, 100), ("F5", 1.9, 98),
    ]
    add_mel(stems["lead_vln"], 8.0, lift_mel, gate=0.96)
    add_mel(stems["lead_str"], 8.0, lift_mel, gate=0.96)
    for i, nm in enumerate(["D4", "F#4", "A4", "D5", "E5", "F#5", "A5", "D6"]):
        stems["harp"].append(ev(8.0 + i * 0.35, 1.4, n(nm), 92 + i * 2))

    return {
        "name": "finale_reunite",
        "bars": bars,
        "loop": False,
        "end_fade_s": 0.04,
        "reverb_decay": 1.65,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("dawn_burst", 2.250, 4.200),
        ],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue D: ESCAPE (Second bite -> Shaft riser -> Sky reveal -> Pulses -> Cough -> Wingbeat)
# 8 bars = 12.000 s, E harmonic minor, locked to FINALE2_ESCAPE.md!
# ---------------------------------------------------------------------------

def compose_escape() -> Dict:
    """Intense anime riser up the shaft (0-7.5 s), Sky Reveal burst (7.5 s), 3 Pip pulses, Cough (10.5 s) -> Wingbeat (12.0 s)!"""
    bars = 8
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []
    KICK, SNARE, TOM_LO, TOM_MID, TOM_HI, CRASH = 36, 38, 43, 45, 48, 49

    # --- BARS 0-1 (0.0 - 3.0 s, beats 0..8): SECOND BITE & CHAIN HOLDS ---
    # 0.000 s: Ominous Em swallow dread; 1.720 s (beat 4.58): Jaws clamp & link HOLDS!
    for bt, dur, ch, v in [(0.0, 4.0, "Em", 94), (4.0, 4.0, "B7", 110)]:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        stems["bass"].append(ev(bt, dur, r, v - 4))
        for p in CHORDS[ch][1]:
            stems["tremolo"].append(ev(bt, dur, n(p) + 12, v))
        for p in CHORDS[ch][3]:
            stems["brass"].append(ev(bt, dur, n(p) - 12, v))
            stems["horn"].append(ev(bt, dur, n(p), v))
    # Jaws clamp impact at 1.720 s (~beat 4.58)
    stems["timpani"].append(ev(4.58, 1.0, n("E3"), 120))
    stems["taiko"].append(ev(4.58, 0.6, 45, 118))
    toms.append((4.58, 66.0))
    # Rapid buildup to launch at beat 8.0 (3.000 s)
    for i, bt in enumerate([6.0, 6.5, 7.0, 7.25, 7.5, 7.75]):
        stems["taiko"].append(ev(bt, 0.18, 45 if i % 2 == 0 else 52, 92 + i * 6))
        stems["drums"].append(ev(bt, 0.14, SNARE if i >= 3 else TOM_LO, 90 + i * 6))
        if i >= 3:
            snares.append(bt)

    # --- BARS 2-4 (3.0 - 7.5 s, beats 8..20): VIOLENT SHAFT ASCENT RISER! ---
    # Climbing harmonic progression: Em -> G -> Am -> B7 -> C -> D -> B7 -> SKY REVEAL!
    shaft_bars = [
        (2, "Em", "G"),
        (3, "Am", "B7"),
        (4, "C",  "D"),
    ]
    for bar, ch1, ch2 in shaft_bars:
        add_string_ostinato(stems["viola_ost"], stems["cello_ost"], stems["pizz_ost"], bar, ch1, ch2, style="clash16", vel=96 + (bar - 2) * 8)
        add_bass_drive(stems["bass"], stems["gtr"], bar, ch1, ch2, style="anime_rock", vel=110)
        add_anime_drums(stems["drums"], stems["taiko"], stems["timpani"], kicks, snares, toms, bar, bass_midi(ch1), style="battle", fill="big_turn" if bar == 4 else "none", crash=(bar == 2))
        b0 = bar * 4.0
        for half, ch in enumerate([ch1, ch2]):
            hb = b0 + half * 2.0
            stems["contrabass"].append(ev(hb, 1.95, bass_midi(ch), 114))
            v = 104 + (bar - 2) * 8 + half * 4
            for p in CHORDS[ch][2]:
                stems["choir"].append(ev(hb, 1.95, n(p), v))
            for p in CHORDS[ch][3]:
                stems["brass"].append(ev(hb, 1.90, n(p), v))
                stems["horn"].append(ev(hb, 1.90, n(p), v + 2))

    # Soaring climbing anime violin/trumpet line up the shaft!
    shaft_mel = [
        ("E5", 0.5, 104), ("G5", 0.5, 108), ("B5", 1.0, 112),
        ("G5", 0.5, 108), ("B5", 0.5, 112), ("D6", 1.0, 116),
        ("C6", 0.5, 114), ("E6", 0.5, 118), ("D#6", 1.0, 120),
        ("B5", 0.5, 116), ("D#6", 0.5, 120), ("F#6", 1.0, 124),
        ("E6", 0.5, 120), ("G6", 1.5, 126), ("F#6", 0.5, 124), ("G6", 0.5, 126), ("A6", 1.0, 127),
    ]
    add_mel(stems["lead_vln"], 8.0, shaft_mel, gate=0.92)
    add_mel(stems["lead_str"], 8.0, shaft_mel, gate=0.92)
    add_mel(stems["trumpet"], 12.0, shaft_mel[6:], gate=0.90, shift=-12)

    # Exact 4 shaft smash accents: 3.790 (10.11), 4.780 (12.75), 5.770 (15.39), 6.730 (17.95 Belfry gate!)
    for idx, sm_b in enumerate([10.11, 12.75, 15.39, 17.95]):
        stems["drums"].append(ev(sm_b, 0.8 if idx < 3 else 1.8, CRASH, 114 + idx * 4))
        stems["timpani"].append(ev(sm_b, 0.5, n("E3") if idx % 2 == 0 else n("B2"), 120))
        if idx == 1:  # Glass shelves shatter!
            add_mel(stems["celesta"], sm_b, [("B6", 0.25, 112), ("G6", 0.25, 108), ("E6", 0.35, 104)], gate=0.90)
        if idx == 3:  # Belfry gate bursts open!
            stems["bells"].append(ev(sm_b, 2.0, n("E5"), 120))
            stems["bells"].append(ev(sm_b, 2.0, n("B5"), 108))

    # --- BAR 5 (7.5 - 9.0 s, beats 20..24): FULL SKY REVEAL BURST! ---
    stems["drums"].append(ev(20.0, 2.6, CRASH, 127))
    stems["drums"].append(ev(20.0, 0.3, KICK, 127))
    kicks.append(20.0)
    stems["taiko"].append(ev(20.0, 0.9, 45, 127))
    stems["timpani"].append(ev(20.0, 2.0, n("E3"), 127))
    toms.append((20.0, 68.0))
    stems["bells"].append(ev(20.0, 3.8, n("E5"), 124))
    stems["bells"].append(ev(20.0, 3.8, n("B5"), 110))
    stems["contrabass"].append(ev(20.0, 3.9, n("E2"), 124))
    stems["bass"].append(ev(20.0, 3.9, n("E2"), 120))
    for p in ["E4", "G4", "B4", "F#5", "E5"]:
        stems["strings"].append(ev(20.0, 3.9, n(p), 122))
    for p in ["E4", "B4", "E5", "G5", "B5"]:
        stems["choir"].append(ev(20.0, 3.9, n(p), 126))
        stems["oohs"].append(ev(20.0, 3.9, n(p), 104))
    for p in ["E4", "G4", "B4", "E5"]:
        stems["brass"].append(ev(20.0, 2.6, n(p), 124))
        stems["horn"].append(ev(20.0, 3.8, n(p), 124))
    stems["trumpet"].append(ev(20.0, 2.6, n("E5"), 120))
    stems["trumpet"].append(ev(20.0, 2.6, n("B5"), 116))
    for i, nm in enumerate(["E4", "G4", "B4", "E5", "F#5", "G5", "B5", "E6"]):
        stems["harp"].append(ev(20.0 + i * 0.25, 1.6, n(nm), 96 + i * 3))
    add_mel(stems["lead_vln"], 20.0, [("E6", 2.0, 126), ("B5", 1.0, 118), ("G5", 1.0, 114)], gate=0.95)
    add_mel(stems["lead_str"], 20.0, [("E6", 2.0, 122), ("B5", 1.0, 114), ("G5", 1.0, 110)], gate=0.95)

    # --- BAR 6 (9.0 - 10.5 s, beats 24..28): TOO BRIGHT — THREE BURNING PIP PULSES! ---
    # Pulses at 8.310 s (22.16), 9.160 s (24.43), 9.900 s (26.40) -> swelling pressure!
    for bt, dur, ch, v in [(24.0, 2.0, "Am", 112), (26.0, 2.0, "B7", 122)]:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v))
        for p in CHORDS[ch][1]:
            stems["tremolo"].append(ev(bt, dur, n(p) + 12, v))
        for p in CHORDS[ch][2]:
            stems["choir"].append(ev(bt, dur, n(p), v))
        for p in CHORDS[ch][3]:
            stems["horn"].append(ev(bt, dur, n(p), v))
    for idx, pb in enumerate([22.16, 24.43, 26.40]):
        stems["timpani"].append(ev(pb, 0.5, n("B2") if idx == 2 else n("E3"), 114 + idx * 6))
        stems["taiko"].append(ev(pb, 0.4, 45, 112 + idx * 6))
        toms.append((pb, 76.0 + idx * 10.0))
        stems["celesta"].append(ev(pb, 0.65, n(["E6", "G6", "B6"][idx]), 114 + idx * 6))
        stems["brass"].append(ev(pb, 0.55, n(["B4", "C5", "D#5"][idx]), 114 + idx * 6))
        stems["bells"].append(ev(pb, 0.9, n(["B5", "C6", "D#6"][idx]), 102 + idx * 8))

    # --- BAR 7 (10.5 - 12.0 s, beats 28..32): THE COUGH (10.500 s) -> REEL-IN -> FIRST WINGBEAT! ---
    stems["drums"].append(ev(28.0, 1.8, CRASH, 127))
    stems["drums"].append(ev(28.0, 0.3, KICK, 127))
    kicks.append(28.0)
    stems["taiko"].append(ev(28.0, 0.7, 45, 127))
    stems["timpani"].append(ev(28.0, 1.4, n("E3"), 126))
    toms.append((28.0, 66.0))
    stems["contrabass"].append(ev(28.0, 3.55, n("C2"), 122))
    for p in CHORDS["C"][2]:
        stems["choir"].append(ev(28.0, 2.0, n(p), 124))
        stems["strings"].append(ev(28.0, 2.0, n(p), 120))
    for p in CHORDS["D"][2]:
        stems["choir"].append(ev(30.0, 1.55, n(p), 126))
        stems["strings"].append(ev(30.0, 1.55, n(p), 124))
    for p in CHORDS["D"][3]:
        stems["brass"].append(ev(30.0, 1.55, n(p), 126))
        stems["horn"].append(ev(30.0, 1.55, n(p), 126))

    # Ecstatic upward reel-in & catch sweep right into 11.84 s breath cut -> FIRST FLIGHT at 12.000 s!
    catch_mel = [
        ("E5", 0.5, 114), ("G5", 0.5, 118), ("B5", 0.5, 122), ("C6", 0.5, 124),
        ("D6", 0.5, 126), ("E6", 0.5, 127), ("F#6", 0.55, 127),
    ]
    add_mel(stems["lead_vln"], 28.0, catch_mel, gate=0.92)
    add_mel(stems["lead_str"], 28.0, catch_mel, gate=0.92)
    for i, nm in enumerate(["C5", "E5", "G5", "B5", "D6", "F#6", "G6"]):
        stems["harp"].append(ev(28.5 + i * 0.42, 0.9, n(nm), 98 + i * 4))
    for i, off in enumerate([30.25, 30.50, 30.75, 31.00, 31.25]):
        stems["taiko"].append(ev(off, 0.16, 52 if i < 3 else 45, 110 + i * 4))
        stems["drums"].append(ev(off, 0.14, TOM_HI if i < 2 else (TOM_MID if i < 4 else TOM_LO), 108 + i * 4))
        toms.append((off, 134.0 - i * 12.0))

    return {
        "name": "finale_escape",
        "bars": bars,
        "loop": False,
        "end_fade_s": 0.015,
        "reverb_decay": 1.45,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("chain_strain", 1.720, 3.000),
            ("riser",        3.000, 7.480),
            ("smash",        3.790, 4.150),
            ("smash",        4.780, 5.140),
            ("smash",        5.770, 6.130),
            ("smash",        6.730, 7.250),
            ("sub_boom",     7.500, 8.900),
            ("wind_sky",     7.500, 10.400),
            ("sub_boom",    10.500, 11.750),
        ],
        # Crisp 150 ms anime breath before Bar 8 (12.000 s) so FIRST FLIGHT explodes on wingbeat!
        "vacuum_cut": (11.840, 11.992),
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue E: COST (Quiet, tender; Pip hurt, Wick catches him, 5 bars = 7.500 s, Em -> Dm)
# Synced to FINALE2_FUSION.md: tumble 2.250 s, catch 3.375 s, single living pulse 5.250 s!
# ---------------------------------------------------------------------------

def compose_cost() -> Dict:
    """Quiet, tender chamber heartbreak after the beam clash (zero drums, zero brass)."""
    bars = 5
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        (0.0,  4.0, "Em9",    62),  # Bar 0 (0.0-1.5 s): clash fades, lantern dims
        (4.0,  4.0, "Cmaj7",  66),  # Bar 1 (1.5-3.0 s): wings dissolve, Pip tumbles (2.250 s = beat 6.0)
        (8.0,  2.0, "Am9",    68),  # Bar 2a (3.0-3.75 s): Wick catches Pip (3.375 s = beat 9.0)
        (10.0, 2.0, "Bsus4",  64),  # Bar 2b (3.75-4.5 s): gentle slip home toward D minor
        (12.0, 4.0, "BbMaj7", 62),  # Bar 3 (4.5-6.0 s): dim glow -> ONE SMALL LIVING PULSE (5.250 s = beat 14.0!)
        (16.0, 3.8, "Dm9",    54),  # Bar 4 (6.0-7.5 s): ordinary warm lantern, quiet resolve
    ]
    for bt, dur, ch, v in prog:
        r = bass_midi(ch)
        stems["contrabass"].append(ev(bt, dur, r, v - 6))
        for p in CHORDS[ch][1][:3]:
            stems["strings"].append(ev(bt, dur, n(p), v))
        for p in CHORDS[ch][2]:
            stems["oohs"].append(ev(bt, dur, n(p), v - 10))

    # Fragile fingered harp accompaniment
    harp_notes = [
        ("B4", 1.0, 62), ("G4", 1.0, 58), ("F#4", 1.0, 56), ("E4", 1.0, 54),
        ("E5", 1.0, 64), ("B4", 1.0, 60), ("G4", 1.0, 58), ("E4", 1.0, 56),
        ("C5", 1.0, 64), ("A4", 1.0, 60), ("F#4", 1.0, 58), ("E4", 1.0, 56),
        ("D5", 1.0, 60), ("A4", 1.0, 56), ("F4", 1.0, 62), ("A4", 1.0, 64),
        ("F4", 1.5, 54), ("A4", 2.0, 50),
    ]
    add_mel(stems["harp"], 0.0, harp_notes, gate=0.98)

    # Delicate celesta: lantern wings dissolving + Pip tumbling (beat 6.0 = 2.250 s) + living pulse (beat 14.0 = 5.250 s)!
    add_mel(
        stems["celesta"],
        5.5,
        [("E6", 0.5, 62), ("D6", 0.5, 58), ("B5", 0.5, 54), ("A5", 1.0, 50)],
        gate=0.96,
    )
    # Single warm living pulse right on beat 14.0 (5.250 s)!
    stems["celesta"].append(ev(14.0, 2.2, n("D6"), 72))
    stems["celesta"].append(ev(14.0, 2.2, n("A5"), 64))
    stems["harp"].append(ev(14.0, 2.2, n("F5"), 68))

    # Intimate aching solo violin + cello sigh cradling Pip
    cost_mel = [
        (None, 1.0, 0), ("B4", 2.5, 68), ("A4", 0.5, 64),
        ("G4", 2.0, 68), ("F#4", 1.0, 64), ("E4", 1.0, 62),
        ("C5", 1.0, 74), ("B4", 1.5, 72), ("A4", 1.5, 68),
        ("F4", 2.0, 66), ("A4", 2.0, 70),
        ("E4", 1.5, 60), ("D4", 2.0, 54),
    ]
    add_mel(stems["lead_vln"], 0.0, cost_mel, gate=0.96)
    add_mel(stems["cello_ost"], 8.0, [("A3", 2.0, 66), ("F#3", 2.0, 62), ("F3", 4.0, 60), ("D3", 3.5, 52)], gate=0.96)

    return {
        "name": "finale_cost",
        "bars": bars,
        "loop": False,
        "end_fade_s": 1.10,
        "reverb_decay": 1.95,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("soft_hb", 5.250, 5.950),
        ],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue F: AFTERIMAGE (Empty cloak, cold blue eye slips away, DISTANT TOLL at 6.000 s)
# 6 bars = 9.000 s, D harmonic minor (cold open stillness)
# ---------------------------------------------------------------------------

def compose_afterimage() -> Dict:
    """Eerie weightless stillness -> cold eye glint -> THE DISTANT TOLL at 6.000 s."""
    bars = 6
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    # Bars 0-2 (0.0 - 4.5 s, beats 0..12): Empty cloak hangs in cold night air
    stems["contrabass"].append(ev(0.0, 11.2, n("D2"), 56))
    for p in ["D5", "A5"]:
        stems["tremolo"].append(ev(0.0, 11.2, n(p), 50))
    stems["strings"].append(ev(4.0, 7.2, n("Eb5"), 42))  # Cold eerie half-step mist
    stems["oohs"].append(ev(2.0, 9.0, n("D4"), 44))
    stems["oohs"].append(ev(2.0, 9.0, n("A4"), 40))

    # Bar 3 (4.5 - 6.0 s, beats 12..16): Cold blue eye slips away -> fragile icy celesta glint -> pure night hush
    add_mel(
        stems["celesta"],
        12.0,
        [("C#6", 0.65, 58), ("Bb5", 0.65, 50), ("A5", 1.15, 42)],
        gate=0.94,
    )

    # Bars 4-5 (6.0 - 9.0 s, beats 16..24): THE DISTANT TOLL (6.000 s = beat 16.0)!
    stems["bells"].append(ev(16.0, 7.5, n("D4"), 102))
    stems["bells"].append(ev(16.0, 7.5, n("D5"), 74))
    stems["bells"].append(ev(16.05, 6.0, n("F4"), 46))   # Haunted minor-third bell overtone
    stems["contrabass"].append(ev(16.0, 7.2, n("D2"), 76))
    stems["horn"].append(ev(16.2, 6.5, n("D3"), 56))
    stems["oohs"].append(ev(16.5, 6.2, n("F4"), 42))

    return {
        "name": "finale_afterimage",
        "bars": bars,
        "loop": False,
        "end_fade_s": 1.35,
        "reverb_decay": 2.30,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("distant_toll", 6.000, 8.950),
        ],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue G: HOME (The way home — first dawn, D MAJOR resolving, 10 bars = 15.000 s)
# ---------------------------------------------------------------------------

def compose_home() -> Dict:
    """Wick (holding Pip) drifts down through the first golden D major dawn clouds to Bell Isle."""
    bars = 10
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        "A7sus4",  # Bar 0 (0.0-1.5 s): soft golden mist breaking out of afterimage
        "Dmaj9",   # Bar 1 (1.5-3.0 s): FIRST DAWN opens!
        "G/D",     # Bar 2
        "A/C#",    # Bar 3
        "Bm7",     # Bar 4
        "Gmaj7",   # Bar 5
        "D/F#",    # Bar 6
        "Em7",     # Bar 7
        "A6",      # Bar 8
        "Dmaj9",   # Bar 9 (13.5-15.0 s): gentle touchdown on Bell Isle -> chains into dawn_roam!
    ]
    assert len(prog) == bars

    # Bar 0 gentle rising sunrise breath (no crash!)
    for p in CHORDS["A7sus4"][2]:
        stems["oohs"].append(ev(0.0, 3.9, n(p), 64))
        stems["strings"].append(ev(0.0, 3.9, n(p), 58))
    for i, nm in enumerate(["A4", "D5", "E5", "G5", "A5", "C#6", "D6"]):
        stems["harp"].append(ev(0.25 + i * 0.50, 1.4, n(nm), 70 + i * 4))

    for bar in range(1, bars):
        ch = prog[bar]
        b0 = bar * 4.0
        r = bass_midi(ch)
        vel_scale = 1.0 if bar <= 7 else (0.90 if bar == 8 else 0.80)
        dur = 3.94

        stems["contrabass"].append(ev(b0, dur, r, int(80 * vel_scale)))
        for p in CHORDS[ch][1]:
            stems["strings"].append(ev(b0, dur, n(p), int(88 * vel_scale)))
            stems["strings"].append(ev(b0, dur, n(p) - 12, int(72 * vel_scale)))
        for p in CHORDS[ch][2]:
            stems["oohs"].append(ev(b0, dur, n(p), int(84 * vel_scale)))
            if bar in (1, 2, 3, 4, 5):
                stems["choir"].append(ev(b0, dur, n(p), int(76 * vel_scale)))
        if bar <= 8:
            for p in CHORDS[ch][3]:
                stems["horn"].append(ev(b0, 3.85, n(p), int(76 * vel_scale)))

        # Airy floating harp & morning dew celesta
        tones = [n(x) for x in CHORDS[ch][1]]
        arp = [0, 1, 2, 3, 2, 3, 1, 2]
        steps = 4 if bar == 9 else 8
        for i in range(steps):
            stems["harp"].append(ev(b0 + i * 0.5, 1.2, tones[arp[i]], int((78 - i * 2) * vel_scale)))
            if i in (0, 4):
                stems["celesta"].append(ev(b0 + i * 0.5, 1.2, tones[arp[i]] + 12, int(68 * vel_scale)))

        # Gentle sunlit Bell Isle morning bells
        if bar in (1, 5, 9):
            bell_n = "D5" if bar in (1, 9) else "G5"
            stems["bells"].append(ev(b0, 3.8, n(bell_n), int(84 * vel_scale)))

    # Radiant Lantern Gothic CALL melody completely healed in golden D major!
    home_mel = [
        ("A5", 1.5, 86), ("B5", 0.5, 90), ("C#6", 2.0, 96),               # Bar 0 pickup
        ("D6", 1.5, 104), ("A5", 0.5, 96), ("G5", 0.5, 94), ("F#5", 1.5, 98),  # Bar 1: Dmaj9
        ("G5", 1.0, 98), ("A5", 0.5, 96), ("B5", 1.5, 104), ("D6", 1.0, 106),  # Bar 2: G/D
        ("C#6", 1.5, 104), ("B5", 0.5, 98), ("A5", 1.5, 100), ("E5", 0.5, 92), # Bar 3: A/C#
        ("F#5", 1.5, 100), ("A5", 0.5, 98), ("D6", 2.0, 106),                  # Bar 4: Bm7
        ("B5", 1.5, 102), ("A5", 0.5, 96), ("G5", 1.0, 96), ("F#5", 1.0, 94),  # Bar 5: Gmaj7
        ("A5", 1.5, 98), ("F#5", 0.5, 92), ("D5", 2.0, 94),                    # Bar 6: D/F#
        ("E5", 1.5, 92), ("F#5", 0.5, 90), ("G5", 1.0, 94), ("B5", 1.0, 96),   # Bar 7: Em7
        ("A5", 2.0, 94), ("F#5", 1.0, 88), ("E5", 1.0, 84),                    # Bar 8: A6
        ("F#5", 1.5, 84), ("E5", 0.5, 80), ("D5", 2.0, 82),                    # Bar 9: Dmaj9
    ]
    add_mel(stems["lead_vln"], 0.0, home_mel, gate=0.96)
    add_mel(stems["lead_str"], 4.0, home_mel[3:], gate=0.96)

    return {
        "name": "finale_home",
        "bars": bars,
        "loop": False,
        "end_fade_s": 0.14,
        "reverb_decay": 1.95,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": None,
        "sub_style": "none",
        "fx": [
            ("dawn_burst", 0.500, 2.500),
        ],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# FINALE2 Cue H: DAWN_ROAM (Calm Bell Isle dawn loop in D major, 16 bars = 24.000 s, loop)
# ---------------------------------------------------------------------------

def compose_dawn_roam() -> Dict:
    """Peaceful, sunlit Bell Isle morning loop in D major for roaming in the Keeper's cloak."""
    bars = 16
    stems: Dict[str, List[Dict]] = {k: [] for k in STEM_SPEC}
    kicks: List[float] = []
    snares: List[float] = []
    toms: List[Tuple[float, float]] = []

    prog = [
        "Dmaj9", "Gmaj7", "Bm7",   "A6",
        "Gmaj7", "D/F#",  "Em7",   "A7sus4",
        "Dmaj9", "G/D",   "A/C#",  "Bm7",
        "Gmaj7", "A6",    "Dmaj9", "A7sus4",
    ]
    assert len(prog) == bars

    for bar, ch in enumerate(prog):
        b0 = bar * 4.0
        r = bass_midi(ch)
        tones = [n(x) for x in CHORDS[ch][1]]

        # Soft warm bass & floating chamber strings
        stems["contrabass"].append(ev(b0, 3.85, r, 66))
        for p in CHORDS[ch][1][:3]:
            stems["strings"].append(ev(b0, 3.88, n(p), 64))
        for p in CHORDS[ch][2]:
            stems["oohs"].append(ev(b0, 3.88, n(p), 58 + (8 if bar >= 8 else 0)))

        # Flowing acoustic harp morning breeze
        arp = [0, 1, 2, 3, 2, 1, 3, 2]
        for i in range(8):
            stems["harp"].append(ev(b0 + i * 0.5, 1.25, tones[arp[i]], 72 if i % 4 == 0 else 60))

        # Sunlit celesta dew sparkles (Pip safe and resting!)
        if bar % 2 == 0:
            stems["celesta"].append(ev(b0 + 1.0, 1.3, tones[3] + 12, 62))
            stems["celesta"].append(ev(b0 + 3.0, 1.3, tones[2] + 12, 56))
        else:
            stems["celesta"].append(ev(b0 + 2.0, 1.4, tones[1] + 12, 58))

        # Gentle distant morning Bell Isle chimes
        if bar in (0, 8):
            stems["bells"].append(ev(b0, 3.8, n("D5" if bar == 0 else "A5"), 66))

    # Calm nostalgic melody trading between warm horn (A section) and silky violin (B section)
    horn_roam = [
        (0.0,  [("F#4", 2.0, 72), ("A4", 1.0, 74), ("B4", 1.0, 76),
                ("A4", 1.5, 74), ("G4", 0.5, 70), ("F#4", 2.0, 72),
                ("D4", 2.0, 70), ("F#4", 1.5, 72), ("E4", 0.5, 68),
                ("E4", 3.0, 72), (None, 1.0, 0)]),
        (16.0, [("G4", 2.0, 74), ("B4", 1.0, 76), ("A4", 1.0, 74),
                ("F#4", 2.0, 72), ("D4", 2.0, 68),
                ("E4", 1.5, 70), ("F#4", 0.5, 72), ("G4", 2.0, 74),
                ("A4", 3.0, 74), (None, 1.0, 0)]),
    ]
    for st_b, phrase in horn_roam:
        add_mel(stems["horn"], st_b, phrase, gate=0.95)

    vln_roam = [
        (32.0, [("D5", 1.5, 74), ("A5", 0.5, 72), ("G5", 0.5, 70), ("F#5", 1.5, 74),
                ("G5", 1.5, 74), ("A5", 0.5, 72), ("B5", 2.0, 78),
                ("A5", 1.5, 74), ("F#5", 0.5, 70), ("E5", 2.0, 72),
                ("F#5", 1.5, 72), ("A5", 0.5, 74), ("D6", 2.0, 78)]),
        (48.0, [("B5", 1.5, 76), ("A5", 0.5, 72), ("G5", 1.0, 70), ("F#5", 1.0, 70),
                ("E5", 1.5, 70), ("F#5", 0.5, 68), ("A5", 2.0, 74),
                ("F#5", 1.5, 70), ("E5", 0.5, 66), ("D5", 2.0, 70),
                ("E5", 2.0, 66), ("A4", 1.5, 62), (None, 0.5, 0)]),
    ]
    for st_b, phrase in vln_roam:
        add_mel(stems["lead_vln"], st_b, phrase, gate=0.96)

    return {
        "name": "finale_dawn_roam",
        "bars": bars,
        "loop": True,
        "reverb_decay": 2.00,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "toms": toms,
        "sub_prog": prog,
        "sub_style": "gentle",
        "fx": [],
        "vacuum_cut": None,
    }


# ---------------------------------------------------------------------------
# DSP & Mixing Engine
# ---------------------------------------------------------------------------

def fft_eq(
    stereo: np.ndarray,
    hp_hz: float = 0.0,
    lp_hz: float = 0.0,
    shelf_hz: float = 0.0,
    shelf_db: float = 0.0,
    peak_hz: float = 0.0,
    peak_db: float = 0.0,
    peak_q: float = 1.4,
) -> np.ndarray:
    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp - 1).bit_length()
    f = np.fft.rfftfreq(n_fft, 1.0 / SR)
    gain = np.ones_like(f, dtype=np.float64)
    if hp_hz > 0.0:
        gain /= np.sqrt(1.0 + (hp_hz / np.maximum(f, 1e-3)) ** 4)
        gain[0] = 0.0
    if lp_hz > 0.0:
        gain /= np.sqrt(1.0 + (f / lp_hz) ** 4)
    if shelf_hz > 0.0 and abs(shelf_db) > 0.01:
        g_lin = 10.0 ** (shelf_db / 20.0)
        w = 1.0 / (1.0 + (shelf_hz / np.maximum(f, 1e-3)) ** 2)
        gain *= 1.0 + (g_lin - 1.0) * w
    if peak_hz > 0.0 and abs(peak_db) > 0.01:
        g_lin = 10.0 ** (peak_db / 20.0)
        bw = peak_hz / max(peak_q, 0.3)
        bell = np.exp(-0.5 * ((f - peak_hz) / (bw * 0.6)) ** 2)
        gain *= 1.0 + (g_lin - 1.0) * bell
    out = np.empty_like(stereo, dtype=np.float64)
    for ch in range(2):
        spec = np.fft.rfft(stereo[:, ch], n=n_fft)
        out[:, ch] = np.fft.irfft(spec * gain, n=n_fft)[:n_samp]
    return out


def pan_stereo(stereo: np.ndarray, pan: float = 0.0, width: float = 1.0) -> np.ndarray:
    mid = 0.5 * (stereo[:, 0] + stereo[:, 1])
    side = 0.5 * (stereo[:, 0] - stereo[:, 1]) * width
    l = mid + side
    r = mid - side
    ang = (pan + 1.0) * (math.pi * 0.25)
    g_l = math.cos(ang) * math.sqrt(2.0)
    g_r = math.sin(ang) * math.sqrt(2.0)
    return np.column_stack([l * g_l, r * g_r])


def orchestral_reverb(stereo: np.ndarray, decay_s: float = 1.30) -> np.ndarray:
    ir_len = int(SR * (decay_s * 1.7))
    rng = np.random.default_rng(20261217)
    t = np.arange(ir_len, dtype=np.float64) / SR
    env = np.exp(-t * (6.9 / decay_s))
    pre = int(0.022 * SR)
    ir = np.zeros((ir_len, 2), dtype=np.float64)
    for ch in range(2):
        noise = rng.standard_normal(ir_len - pre)
        ir[pre:, ch] = noise * env[:ir_len - pre]
    for ms, gl, gr in [(23, 0.42, 0.24), (37, 0.22, 0.40), (53, 0.32, 0.26), (79, 0.18, 0.28)]:
        idx = int(ms * 0.001 * SR)
        if idx < ir_len:
            ir[idx, 0] += gl
            ir[idx, 1] += gr
    ir = fft_eq(ir, hp_hz=180.0, lp_hz=5000.0)
    ir /= np.sqrt(np.mean(ir ** 2) * ir_len) + 1e-12

    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp + ir_len - 1).bit_length()
    out = np.empty_like(stereo, dtype=np.float64)
    for ch in range(2):
        s_f = np.fft.rfft(stereo[:, ch], n=n_fft)
        h_f = np.fft.rfft(ir[:, ch], n=n_fft)
        out[:, ch] = np.fft.irfft(s_f * h_f, n=n_fft)[:n_samp]
    return out


def synth_anime_perc(
    total_samples: int,
    kicks: List[float],
    snares: List[float],
    toms: List[Tuple[float, float]],
) -> np.ndarray:
    """Punchy cinematic anime kick, snare crack, and booming taiko/floor-tom body."""
    buf = np.zeros((total_samples, 2), dtype=np.float64)

    # Punchy chest kick (155 ms)
    k_len = int(0.155 * SR)
    kt = np.arange(k_len, dtype=np.float64) / SR
    k_freq = 48.0 + 110.0 * np.exp(-kt * 44.0)
    k_ph = 2.0 * math.pi * np.cumsum(k_freq) / SR
    k_body = np.sin(k_ph) * np.exp(-kt * 18.0)
    k_click = np.sin(2.0 * math.pi * 2200.0 * kt) * np.exp(-kt * 165.0) * 0.28
    kick_w = np.tanh((k_body + k_click) * 1.45) * 0.72

    # Crisp anime snare crack (150 ms)
    s_len = int(0.150 * SR)
    st = np.arange(s_len, dtype=np.float64) / SR
    rng = np.random.default_rng(91217)
    s_body = np.sin(2.0 * math.pi * (195.0 + 75.0 * np.exp(-st * 58.0)) * st) * np.exp(-st * 25.0) * 0.60
    s_noise = rng.standard_normal(s_len) * np.exp(-st * 26.0) * 0.52
    sn_st = fft_eq(np.column_stack([s_body + s_noise, s_body + s_noise]), hp_hz=150.0, lp_hz=8600.0) * 0.52

    for kb in kicks:
        i0 = int(round(kb * BEAT_S * SR))
        i1 = min(total_samples, i0 + k_len)
        if 0 <= i0 < i1:
            w = kick_w[:i1 - i0]
            buf[i0:i1, 0] += w
            buf[i0:i1, 1] += w

    for sb in snares:
        i0 = int(round(sb * BEAT_S * SR))
        i1 = min(total_samples, i0 + s_len)
        if 0 <= i0 < i1:
            buf[i0:i1] += sn_st[:i1 - i0]

    # Resonant booming anime taiko / floor tom reinforcement
    t_len = int(0.25 * SR)
    tt = np.arange(t_len, dtype=np.float64) / SR
    for tb, base_f in toms:
        i0 = int(round(tb * BEAT_S * SR))
        i1 = min(total_samples, i0 + t_len)
        if 0 <= i0 < i1:
            n_h = i1 - i0
            tf = base_f + (base_f * 0.70) * np.exp(-tt[:n_h] * 25.0)
            ph = 2.0 * math.pi * np.cumsum(tf) / SR
            tw = np.tanh((np.sin(ph) * 0.86 + np.sin(2.0 * ph) * 0.22) * np.exp(-tt[:n_h] * 10.5) * 1.25) * 0.44
            pan = np.clip((base_f - 95.0) / 55.0, -0.45, 0.45)
            ang = (pan + 1.0) * math.pi * 0.25
            buf[i0:i1, 0] += tw * math.cos(ang) * math.sqrt(2.0)
            buf[i0:i1, 1] += tw * math.sin(ang) * math.sqrt(2.0)

    return buf


def synth_sub_bass(total_samples: int, prog: List[str] | None, style: str) -> np.ndarray:
    buf = np.zeros((total_samples, 2), dtype=np.float64)
    if not prog or style == "none":
        return buf
    for bar, ch in enumerate(prog):
        r_m = bass_midi(ch)
        freq = 440.0 * (2.0 ** ((r_m - 69) / 12.0))
        b0 = bar * 4.0
        if style == "dread":
            hits = [(0.0, 3.6)]
            amp = 0.25
        elif style == "hollow":
            hits = [(0.0, 2.2)]
            amp = 0.14
        elif style == "gentle":
            hits = [(0.0, 3.8)]
            amp = 0.08
        elif style == "battle":
            hits = [(i * 0.5, 0.36) for i in range(8) if i % 2 == 0]
            amp = 0.24
        elif style == "sky":
            hits = [(i * 0.5, 0.38) for i in range(8)]
            amp = 0.22
        else:  # clash
            hits = [(i * 0.25, 0.20) for i in range(16) if i % 2 == 0]
            amp = 0.24
        for off, dur_b in hits:
            i0 = int(round((b0 + off) * BEAT_S * SR))
            i1 = min(total_samples, i0 + int(round(dur_b * BEAT_S * SR)))
            if i1 <= i0:
                continue
            t = np.arange(i1 - i0, dtype=np.float64) / SR
            att = np.minimum(1.0, t / 0.008)
            rel = np.minimum(1.0, (t[-1] - t) / 0.018) if len(t) > 1 else 1.0
            w = (0.88 * np.sin(2.0 * math.pi * freq * t) + 0.12 * np.sin(4.0 * math.pi * freq * t)) * att * rel * amp
            buf[i0:i1, 0] += w
            buf[i0:i1, 1] += w
    return buf


def synth_cinematic_fx(total_samples: int, fx_list: List[Tuple[str, float, float]]) -> np.ndarray:
    buf = np.zeros((total_samples, 2), dtype=np.float64)
    rng = np.random.default_rng(160555)
    for kind, t0, t1 in fx_list:
        i0 = max(0, int(round(t0 * SR)))
        i1 = min(total_samples, int(round(t1 * SR)))
        if i1 <= i0:
            continue
        n_s = i1 - i0
        t = np.arange(n_s, dtype=np.float64) / SR

        if kind == "heartbeat":
            for hit_t, amp, f0 in [(0.05, 0.42, 54.0), (0.38, 0.28, 46.0), (1.50, 0.46, 56.0), (1.82, 0.30, 48.0)]:
                h0 = int(round((t0 + hit_t) * SR))
                hl = int(0.30 * SR)
                h1 = min(total_samples, h0 + hl)
                if h1 > h0:
                    ht = np.arange(h1 - h0, dtype=np.float64) / SR
                    f = f0 * 0.70 + f0 * 0.48 * np.exp(-ht * 15.0)
                    ph = 2.0 * math.pi * np.cumsum(f) / SR
                    w = np.sin(ph) * np.minimum(1.0, ht / 0.012) * np.exp(-ht * 10.5) * amp
                    buf[h0:h1, 0] += w
                    buf[h0:h1, 1] += w

        elif kind == "riser":
            u = t / max(t[-1], 1e-4)
            env = (u ** 2.2) * np.minimum(1.0, (t[-1] - t) / 0.020)
            noise_l = rng.standard_normal(n_s)
            noise_r = rng.standard_normal(n_s)
            f_sweep = 140.0 * (2.0 ** (3.5 * u))
            ph = 2.0 * math.pi * np.cumsum(f_sweep) / SR
            tone = (0.58 * np.sin(ph) + 0.28 * np.sin(2.0 * ph) + 0.14 * np.sin(3.0 * ph)) * env * 0.20
            air_st = fft_eq(np.column_stack([noise_l * env, noise_r * env]), hp_hz=450.0, lp_hz=6800.0) * 0.24
            buf[i0:i1, 0] += tone + air_st[:, 0]
            buf[i0:i1, 1] += tone + air_st[:, 1]

        elif kind == "sub_boom":
            f = 34.0 + 78.0 * np.exp(-t * 8.5)
            ph = 2.0 * math.pi * np.cumsum(f) / SR
            env = np.minimum(1.0, t / 0.003) * np.exp(-t * 2.2)
            w = np.tanh(np.sin(ph) * 1.55) * env * 0.72
            sh = rng.standard_normal(n_s) * np.exp(-t * 4.2) * 0.20
            sh_st = fft_eq(np.column_stack([sh, -sh * 0.8 + rng.standard_normal(n_s) * np.exp(-t * 4.2) * 0.16]), hp_hz=1800.0, lp_hz=9200.0)
            buf[i0:i1, 0] += w + sh_st[:, 0]
            buf[i0:i1, 1] += w + sh_st[:, 1]

        elif kind == "dawn_burst":
            u = np.clip(t / 1.50, 0.0, 1.0)
            env = (u ** 1.8) * np.where(t < 1.50, 1.0, np.exp(-(t - 1.50) * 3.2))
            sh_l = rng.standard_normal(n_s) * env * 0.18
            sh_r = rng.standard_normal(n_s) * env * 0.18
            sh_st = fft_eq(np.column_stack([sh_l, sh_r]), hp_hz=900.0, lp_hz=8200.0)
            buf[i0:i1] += sh_st

        elif kind in ("single_hb", "soft_hb"):
            scale = 0.42 if kind == "soft_hb" else 1.15
            for hit_t, amp, f0 in [(0.00, 0.44 * scale, 54.0), (0.28, 0.28 * scale, 46.0)]:
                h0 = int(round((t0 + hit_t) * SR))
                hl = int(0.32 * SR)
                h1 = min(total_samples, h0 + hl)
                if h1 > h0:
                    ht = np.arange(h1 - h0, dtype=np.float64) / SR
                    f = f0 * 0.72 + f0 * 0.45 * np.exp(-ht * 15.0)
                    ph = 2.0 * math.pi * np.cumsum(f) / SR
                    w = np.sin(ph) * np.minimum(1.0, ht / 0.012) * np.exp(-ht * 10.0) * amp
                    buf[h0:h1, 0] += w
                    buf[h0:h1, 1] += w

        elif kind == "chain_strain":
            u = t / max(t[-1], 1e-4)
            env = (u ** 2.0) * np.minimum(1.0, (t[-1] - t) / 0.025)
            # Organic bowed rumble + restrained taut iron-wire overtone
            f_low = 73.42 * (2.0 ** (0.45 * u))
            ph_l = 2.0 * math.pi * np.cumsum(f_low) / SR
            f1 = 220.0 * (2.0 ** (1.15 * u))
            ph1 = 2.0 * math.pi * np.cumsum(f1) / SR
            ph2 = 2.0 * math.pi * np.cumsum(f1 * 1.498) / SR
            rumble = np.sin(ph_l) * env * 0.14
            metal = (0.48 * np.sin(ph1) + 0.34 * np.sin(ph2) + 0.18 * np.sin(2.0 * ph1)) * env * 0.08
            grit = fft_eq(
                np.column_stack([rng.standard_normal(n_s) * env, rng.standard_normal(n_s) * env]),
                hp_hz=900.0, lp_hz=4600.0,
            ) * 0.12
            buf[i0:i1, 0] += rumble + metal + grit[:, 0]
            buf[i0:i1, 1] += rumble + metal + grit[:, 1]

        elif kind == "shaft_drop":
            # Crisp metallic link snap at t=0 + falling sub-drop + hollow dark shaft wind
            snap_env = np.minimum(1.0, t / 0.0012) * np.exp(-t * 46.0)
            snap = (np.sin(2.0 * math.pi * 1950.0 * t) * 0.50 + np.sin(2.0 * math.pi * 3420.0 * t) * 0.38 + rng.standard_normal(n_s) * 0.52) * snap_env * 0.54
            f_sub = 28.0 + 96.0 * np.exp(-t * 3.8)
            ph_sub = 2.0 * math.pi * np.cumsum(f_sub) / SR
            sub = np.tanh(np.sin(ph_sub) * 1.4) * np.minimum(1.0, t / 0.004) * np.exp(-t * 1.85) * 0.56
            w_env = np.minimum(1.0, t / 0.18) * np.exp(-t * 0.85)
            wind = fft_eq(
                np.column_stack([rng.standard_normal(n_s) * w_env, rng.standard_normal(n_s) * w_env]),
                hp_hz=180.0, lp_hz=1350.0, peak_hz=520.0, peak_db=3.5,
            ) * 0.22
            buf[i0:i1, 0] += snap + sub + wind[:, 0]
            buf[i0:i1, 1] += snap + sub + wind[:, 1]

        elif kind == "smash":
            f_s = 42.0 + 115.0 * np.exp(-t * 22.0)
            ph_s = 2.0 * math.pi * np.cumsum(f_s) / SR
            thump = np.tanh(np.sin(ph_s) * 1.6) * np.minimum(1.0, t / 0.002) * np.exp(-t * 9.0) * 0.48
            cr = rng.standard_normal(n_s) * np.exp(-t * 11.0) * 0.34
            cr_st = fft_eq(np.column_stack([cr, rng.standard_normal(n_s) * np.exp(-t * 11.0) * 0.34]), hp_hz=900.0, lp_hz=7800.0)
            buf[i0:i1, 0] += thump + cr_st[:, 0]
            buf[i0:i1, 1] += thump + cr_st[:, 1]

        elif kind == "wind_sky":
            env = np.minimum(1.0, t / 0.08) * np.exp(-t * 0.72)
            air = fft_eq(
                np.column_stack([rng.standard_normal(n_s) * env, rng.standard_normal(n_s) * env]),
                hp_hz=420.0, lp_hz=6400.0, peak_hz=1600.0, peak_db=2.5,
            ) * 0.20
            buf[i0:i1] += air

        elif kind == "distant_toll":
            # Haunting distant cathedral bronze bell partials in D minor (softened attack for true distance!)
            partials = [
                (73.42,  0.34, 0.68),   # Hum D2
                (146.83, 0.42, 0.90),   # Prime D3
                (174.61, 0.24, 1.12),   # Haunted minor-3rd F3
                (220.00, 0.18, 1.38),   # Fifth A3
                (293.66, 0.20, 1.75),   # Nominal D4
                (440.00, 0.09, 2.60),   # Upper A4
                (587.33, 0.06, 3.40),   # Metallic D5
            ]
            att = np.minimum(1.0, t / 0.018)
            bell_l = np.zeros(n_s, dtype=np.float64)
            bell_r = np.zeros(n_s, dtype=np.float64)
            for idx_p, (fp, amp_p, dec_p) in enumerate(partials):
                det = 1.0 + (0.0018 if idx_p % 2 == 0 else -0.0016)
                e = att * np.exp(-t * dec_p) * amp_p
                bell_l += np.sin(2.0 * math.pi * fp * t) * e
                bell_r += np.sin(2.0 * math.pi * (fp * det) * t + 0.35) * e
            strike = rng.standard_normal(n_s) * np.exp(-t * 36.0) * 0.08
            strike_st = fft_eq(np.column_stack([strike, strike]), hp_hz=260.0, lp_hz=2400.0)
            buf[i0:i1, 0] += bell_l * 0.44 + strike_st[:, 0]
            buf[i0:i1, 1] += bell_r * 0.44 + strike_st[:, 1]
    return buf


def kick_duck_envelope(total_samples: int, kicks: List[float], depth_db: float = -2.8, release_s: float = 0.11) -> np.ndarray:
    if not kicks:
        return np.ones(total_samples, dtype=np.float64)
    gain = np.ones(total_samples, dtype=np.float64)
    dip = 10.0 ** (depth_db / 20.0)
    att_n = max(1, int(0.004 * SR))
    rel_n = max(1, int(release_s * SR))
    for kb in kicks:
        i0 = int(round(kb * BEAT_S * SR))
        if i0 < 0 or i0 >= total_samples:
            continue
        ia = min(total_samples, i0 + att_n)
        ir = min(total_samples, ia + rel_n)
        if ia > i0:
            gain[i0:ia] = np.minimum(gain[i0:ia], np.linspace(1.0, dip, ia - i0))
        if ir > ia:
            gain[ia:ir] = np.minimum(gain[ia:ir], np.linspace(dip, 1.0, ir - ia))
    return gain


def measure_lufs(stereo: np.ndarray) -> float:
    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp - 1).bit_length()
    f = np.fft.rfftfreq(n_fft, 1.0 / SR)
    w = 2.0 * math.pi * f / SR
    z1 = np.exp(-1j * w)
    z2 = np.exp(-2j * w)
    b_s1 = np.array([1.5308412300503478, -2.6509799951547297, 1.1690790799215869])
    a_s1 = np.array([1.0, -1.6636551132560204, 0.7125954280732254])
    b_s2 = np.array([1.0, -2.0, 1.0])
    a_s2 = np.array([1.0, -1.9891696736297957, 0.9891990357870394])
    Hk = ((b_s1[0] + b_s1[1] * z1 + b_s1[2] * z2) / (a_s1[0] + a_s1[1] * z1 + a_s1[2] * z2)) * (
        (b_s2[0] + b_s2[1] * z1 + b_s2[2] * z2) / (a_s2[0] + a_s2[1] * z1 + a_s2[2] * z2)
    )
    kw = np.empty_like(stereo, dtype=np.float64)
    for ch in range(2):
        kw[:, ch] = np.fft.irfft(np.fft.rfft(stereo[:, ch], n=n_fft) * Hk, n=n_fft)[:n_samp]

    block = int(round(0.4 * SR))
    step = int(round(0.1 * SR))
    if n_samp < block:
        ms = np.mean(kw[:, 0] ** 2 + kw[:, 1] ** 2)
        return float(-0.691 + 10.0 * math.log10(max(ms, 1e-12)))

    energies = []
    for i0 in range(0, n_samp - block + 1, step):
        seg = kw[i0:i0 + block]
        e = float(np.mean(seg[:, 0] ** 2) + np.mean(seg[:, 1] ** 2))
        if -0.691 + 10.0 * math.log10(max(e, 1e-12)) > -70.0:
            energies.append(e)
    if not energies:
        return -70.0
    l_abs = -0.691 + 10.0 * math.log10(float(np.mean(energies)))
    gated = [e for e in energies if (-0.691 + 10.0 * math.log10(max(e, 1e-12))) >= l_abs - 10.0]
    return float(-0.691 + 10.0 * math.log10(float(np.mean(gated or energies))))


def measure_true_peak_db(stereo: np.ndarray) -> float:
    n_samp = stereo.shape[0]
    blk, hop = 65536, 61440
    pk = 0.0
    for i0 in range(0, n_samp, hop):
        seg = stereo[i0:min(n_samp, i0 + blk)]
        if seg.shape[0] < 16:
            pk = max(pk, float(np.max(np.abs(seg))))
            continue
        n_fft = 1 << (seg.shape[0] - 1).bit_length()
        for ch in range(2):
            spec = np.fft.rfft(seg[:, ch], n=n_fft)
            over = np.fft.irfft(spec, n=n_fft * 4)[:seg.shape[0] * 4] * 4.0
            pk = max(pk, float(np.max(np.abs(over))))
    return 20.0 * math.log10(max(pk, 1e-12))


def soft_limit(stereo: np.ndarray, ceiling_db: float = MAX_TRUE_PEAK_DB) -> np.ndarray:
    ceil = 10.0 ** (ceiling_db / 20.0)
    knee = ceil * 0.78
    mag = np.max(np.abs(stereo), axis=1)
    win = int(0.003 * SR)
    if win > 1:
        excess = np.maximum(0.0, mag - knee)
        kernel = np.hanning(win * 2 + 1)
        kernel /= np.sum(kernel)
        smooth_mag = np.maximum(mag, knee + np.convolve(excess, kernel, mode="same") * 1.45)
    else:
        smooth_mag = mag
    gain = np.ones_like(smooth_mag)
    over = smooth_mag > knee
    if np.any(over):
        x = (smooth_mag[over] - knee) / (ceil - knee)
        gain[over] = (knee + (ceil - knee) * np.tanh(x)) / smooth_mag[over]
    out = stereo * gain[:, None]
    tp = measure_true_peak_db(out)
    if tp > ceiling_db:
        out *= 10.0 ** ((ceiling_db - tp - 0.05) / 20.0)
    return out


# ---------------------------------------------------------------------------
# SF2 Stem Specification (v2: Silky warmed violin, huge choir, punchy taiko/brass!)
# ---------------------------------------------------------------------------

STEM_SPEC: Dict[str, Tuple[int, str, Dict]] = {
    # Warmed silky violin (3.4 kHz scratch tamed, paired with lush lead_str & heroic horn!)
    "lead_vln":    (40,  "melodic", {"gain": 0.78, "pan":  0.06, "width": 0.85, "hp": 240, "lp": 6400,  "peak_hz": 3400, "peak_db": -3.2, "rev": 0.30, "duck": False}),
    "lead_str":    (48,  "melodic", {"gain": 0.88, "pan": -0.06, "width": 1.05, "hp": 240, "lp": 7200,  "peak_hz": 2100, "peak_db":  1.5, "rev": 0.32, "duck": False}),
    "trumpet":     (56,  "melodic", {"gain": 0.62, "pan": -0.14, "width": 0.85, "hp": 260, "lp": 6600,  "peak_hz": 3200, "peak_db": -1.8, "rev": 0.28, "duck": False}),
    "horn":        (60,  "melodic", {"gain": 1.12, "pan": -0.12, "width": 0.95, "hp": 140, "lp": 5400,  "peak_hz": 850,  "peak_db":  2.2, "rev": 0.30, "duck": False}),
    "brass":       (61,  "melodic", {"gain": 0.86, "pan":  0.22, "width": 1.02, "hp": 160, "lp": 6400,  "peak_hz": 1200, "peak_db":  1.4, "rev": 0.26, "duck": True}),
    "viola_ost":   (41,  "melodic", {"gain": 0.74, "pan": -0.32, "width": 0.90, "hp": 220, "lp": 5200,  "peak_hz": 1800, "peak_db": -1.5, "rev": 0.16, "duck": True}),
    "cello_ost":   (42,  "melodic", {"gain": 0.92, "pan":  0.28, "width": 0.80, "hp": 80,  "lp": 3200,  "rev": 0.14, "duck": True}),
    "pizz_ost":    (45,  "melodic", {"gain": 0.68, "pan": -0.22, "width": 0.90, "hp": 240, "lp": 6200,  "rev": 0.18, "duck": True}),
    "strings":     (48,  "melodic", {"gain": 0.56, "pan":  0.00, "width": 1.26, "hp": 220, "lp": 6400,  "peak_hz": 1800, "peak_db": -2.4, "rev": 0.36, "duck": True}),
    "tremolo":     (44,  "melodic", {"gain": 0.54, "pan":  0.14, "width": 1.22, "hp": 260, "lp": 6800,  "peak_hz": 2200, "peak_db": -2.2, "rev": 0.32, "duck": True}),
    "choir":       (52,  "melodic", {"gain": 1.04, "pan":  0.00, "width": 1.36, "hp": 250, "lp": 6000,  "peak_hz": 1600, "peak_db":  1.0, "rev": 0.44, "duck": True}),
    "oohs":        (53,  "melodic", {"gain": 0.74, "pan":  0.00, "width": 1.32, "hp": 240, "lp": 5400,  "rev": 0.44, "duck": True}),
    "harp":        (46,  "melodic", {"gain": 0.88, "pan": -0.28, "width": 1.04, "hp": 220, "lp": 9400,  "rev": 0.36, "duck": False}),
    "harpsichord": (6,   "melodic", {"gain": 0.42, "pan":  0.34, "width": 0.85, "hp": 340, "lp": 7000,  "rev": 0.16, "duck": True}),
    "bells":       (14,  "melodic", {"gain": 0.92, "pan":  0.26, "width": 1.00, "hp": 240, "lp": 9200,  "rev": 0.42, "duck": False}),
    "celesta":     (8,   "melodic", {"gain": 0.98, "pan": -0.20, "width": 1.00, "hp": 300, "lp": 10200, "rev": 0.38, "duck": False}),
    "gtr":         (29,  "melodic", {"gain": 0.48, "pan": -0.30, "width": 1.05, "hp": 180, "lp": 4200,  "peak_hz": 1600, "peak_db": -2.2, "rev": 0.10, "sat": 1.65, "duck": True}),
    "bass":        (34,  "melodic", {"gain": 1.18, "pan":  0.00, "width": 0.15, "hp": 42,  "lp": 2000,  "peak_hz": 820,  "peak_db":  2.2, "rev": 0.00, "sat": 1.25, "duck": True}),
    "contrabass":  (43,  "melodic", {"gain": 0.96, "pan":  0.00, "width": 0.28, "hp": 38,  "lp": 1100,  "rev": 0.06, "duck": True}),
    "timpani":     (47,  "melodic", {"gain": 1.12, "pan": -0.14, "width": 0.70, "hp": 40,  "lp": 3000,  "rev": 0.24, "duck": False}),
    "taiko":       (116, "melodic", {"gain": 1.22, "pan":  0.12, "width": 0.85, "hp": 42,  "lp": 4000,  "rev": 0.20, "duck": False}),
    "drums":       (0,   "drums",   {"gain": 0.96, "pan":  0.00, "width": 0.95, "hp": 35,  "lp": 10000, "shelf_hz": 6000, "shelf_db": -4.0, "rev": 0.08, "duck": False}),
}


def render_stem_sf2(
    renderer: Path,
    sf2: Path,
    stem_name: str,
    events: List[Dict],
    total_sec: float,
    tmp_dir: Path,
) -> Tuple[str, np.ndarray]:
    total_samples = int(round(total_sec * SR))
    if not events:
        return stem_name, np.zeros((total_samples, 2), dtype=np.float64)
    prog, bank, _ = STEM_SPEC[stem_name]
    ev_path = tmp_dir / f"{stem_name}.json"
    raw_path = tmp_dir / f"{stem_name}.f32"
    ev_path.write_text(json.dumps(events))
    subprocess.run(
        [str(renderer), str(ev_path), str(sf2), str(raw_path), f"{total_sec:.6f}", str(prog), bank],
        check=True,
    )
    data = np.fromfile(raw_path, dtype=np.float32).astype(np.float64)
    n_f = len(data) // 2
    stereo = data[:n_f * 2].reshape((n_f, 2))
    if n_f < total_samples:
        stereo = np.pad(stereo, ((0, total_samples - n_f), (0, 0)))
    elif n_f > total_samples:
        stereo = stereo[:total_samples]
    return stem_name, stereo


def render_piece(piece: Dict, renderer: Path, sf2: Path) -> Tuple[np.ndarray, Dict]:
    name = piece["name"]
    bars = piece["bars"]
    is_loop = piece["loop"]
    piece_samples = bars * BAR_SAMPLES
    tail_sec = 4.5 if is_loop else 0.0
    total_sec = bars * BAR_S + tail_sec
    total_samples = int(round(total_sec * SR))

    with tempfile.TemporaryDirectory(prefix=f"finale_score_{name}_") as td:
        tmp_dir = Path(td)
        rendered: Dict[str, np.ndarray] = {}
        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            futs = [
                pool.submit(render_stem_sf2, renderer, sf2, sname, evs, total_sec, tmp_dir)
                for sname, evs in piece["stems"].items()
                if evs
            ]
            for fut in concurrent.futures.as_completed(futs):
                sname, audio = fut.result()
                rendered[sname] = audio

    duck_env = kick_duck_envelope(total_samples, piece["kicks"])
    dry_mix = np.zeros((total_samples, 2), dtype=np.float64)
    rev_send = np.zeros((total_samples, 2), dtype=np.float64)

    for sname, audio in rendered.items():
        _, _, cfg = STEM_SPEC[sname]
        proc = fft_eq(
            audio,
            hp_hz=cfg.get("hp", 0.0),
            lp_hz=cfg.get("lp", 0.0),
            shelf_hz=cfg.get("shelf_hz", 0.0),
            shelf_db=cfg.get("shelf_db", 0.0),
            peak_hz=cfg.get("peak_hz", 0.0),
            peak_db=cfg.get("peak_db", 0.0),
        )
        proc = pan_stereo(proc, cfg.get("pan", 0.0), cfg.get("width", 1.0)) * cfg.get("gain", 1.0)
        sat = cfg.get("sat", 0.0)
        if sat > 1.0:
            proc = np.tanh(proc * sat) / sat
        if cfg.get("duck", False):
            proc *= duck_env[:, None]
        dry_mix += proc
        rv = cfg.get("rev", 0.0)
        if rv > 0.0:
            rev_send += proc * rv

    dry_mix += synth_anime_perc(total_samples, piece["kicks"], piece["snares"], piece["toms"])
    dry_mix += synth_sub_bass(total_samples, piece.get("sub_prog"), piece.get("sub_style", "none"))
    if piece.get("fx"):
        fx_audio = synth_cinematic_fx(total_samples, piece["fx"])
        dry_mix += fx_audio
        rev_send += fx_audio * 0.22

    wet = orchestral_reverb(rev_send, decay_s=piece.get("reverb_decay", 1.30))
    mix = dry_mix + wet

    # Optional crisp anime vacuum-silence cut (e.g. right before fusion's 6.000 s drop!)
    if piece.get("vacuum_cut") is not None:
        vt0, vt1 = piece["vacuum_cut"]
        vi0 = max(0, int(round(vt0 * SR)))
        vi1 = min(total_samples, int(round(vt1 * SR)))
        ramp = int(0.014 * SR)
        if vi1 > vi0 + ramp:
            mix[vi0:vi0 + ramp] *= np.linspace(1.0, 0.0, ramp)[:, None]
            mix[vi0 + ramp:vi1] = 0.0

    if is_loop:
        tail_samples = total_samples - piece_samples
        looped = mix[:piece_samples].copy()
        if tail_samples > 0:
            wrap_n = min(tail_samples, piece_samples)
            fade_n = min(int(0.18 * SR), wrap_n)
            tail_seg = mix[piece_samples:piece_samples + wrap_n].copy()
            tail_seg[-fade_n:] *= np.linspace(1.0, 0.0, fade_n)[:, None]
            looped[:wrap_n] += tail_seg
        mix = looped
    else:
        mix = mix[:piece_samples].copy()
        fi = int(0.003 * SR)
        mix[:fi] *= np.linspace(0.0, 1.0, fi)[:, None]
        end_fade_s = float(piece.get("end_fade_s", 0.012 if name == "finale_fusion" else 1.25))
        fo = max(1, min(mix.shape[0] - 1, int(round(end_fade_s * SR))))
        mix[-fo:] *= np.linspace(1.0, 0.0, fo)[:, None]

    mix -= np.mean(mix, axis=0, keepdims=True)

    target_lufs = TARGET_LUFS.get(name, -16.0)
    for _ in range(3):
        cur_lufs = measure_lufs(mix)
        mix *= 10.0 ** ((target_lufs - cur_lufs) / 20.0)
        mix = soft_limit(mix, MAX_TRUE_PEAK_DB)

    if is_loop:
        if float(np.max(np.abs(mix[-1] - mix[0]))) > 0.003:
            k = 20
            avg = 0.5 * (mix[-1] + mix[0])
            for j in range(k):
                w = (j + 1) / (k + 1)
                mix[j] = mix[j] * w + avg * (1.0 - w)
                mix[-1 - j] = mix[-1 - j] * w + avg * (1.0 - w)

    final_lufs = measure_lufs(mix)
    final_tp = measure_true_peak_db(mix)
    seam_delta = float(np.max(np.abs(mix[-1] - mix[0])))

    return mix, {
        "name": name,
        "bars": bars,
        "dur_s": round(mix.shape[0] / SR, 4),
        "samples": int(mix.shape[0]),
        "loop": is_loop,
        "lufs": round(final_lufs, 2),
        "true_peak_db": round(final_tp, 2),
        "seam_delta": round(seam_delta, 5),
    }


def write_wav(path: Path, stereo: np.ndarray) -> None:
    pcm = np.round(np.clip(stereo, -1.0, 1.0) * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def encode_ogg(stereo: np.ndarray, ogg_path: Path) -> None:
    clipped = np.ascontiguousarray(np.clip(stereo, -1.0, 1.0), dtype=np.float32)
    with sf.SoundFile(str(ogg_path), mode="w", samplerate=SR, channels=2, format="OGG", subtype="VORBIS") as f:
        chunk = 16384
        for i0 in range(0, clipped.shape[0], chunk):
            f.write(clipped[i0:i0 + chunk])


def encode_m4a(wav_path: Path, m4a_path: Path) -> None:
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-i", str(wav_path), "-c:a", "aac_at", "-b:a", "192k", "-ar", str(SR), str(m4a_path)],
        check=True,
    )


def xfade_concat(a: np.ndarray, b: np.ndarray, xfade_samples: int) -> np.ndarray:
    n_x = min(xfade_samples, a.shape[0], b.shape[0])
    if n_x <= 0:
        return np.vstack([a, b])
    ang = np.linspace(0.0, math.pi * 0.5, n_x)[:, None]
    blend = a[-n_x:] * np.cos(ang) + b[:n_x] * np.sin(ang)
    return np.vstack([a[:-n_x], blend, b[n_x:]])


def _fade_end(a: np.ndarray, fade_s: float) -> np.ndarray:
    out = a.copy()
    fo = min(out.shape[0], int(round(fade_s * SR)))
    if fo > 0:
        out[-fo:] *= np.linspace(1.0, 0.0, fo)[:, None]
    return out


def _fmt_ts(sec: float) -> str:
    m = int(sec // 60)
    s = sec - m * 60.0
    return f"{m}:{s:05.2f}"


def load_existing_audio(name: str) -> np.ndarray | None:
    for cand in [WORK_DIR / f"{name}.wav", R1_WORK_DIR / f"{name}.wav", OUT_DIR / f"{name}.ogg"]:
        if cand.exists():
            data, sr = sf.read(str(cand), dtype="float64", always_2d=True)
            if sr == SR:
                return data
    return None


def build_audition_reel(audios: Dict[str, np.ndarray], out_m4a: Path) -> List[Dict]:
    """Chronological FINALE2 anime-climax audition reel for Marwan with exact cue timestamps:
      1. Pull + Last Link + Fall (full 10.5 s)
      2. Hollow (full 16 bars + 2 bars across loop seam, gentle fade)
      3. Reunite (full 6.0 s) -> Hopeless (8 bars)
      4. Fusion (full 10.5 s: shutters, 2 heat throws, vacuum cut, Rebirth 7.5 s, Burst 9.0 s)
         -> seamless Bar 7 drop into Battle (16 bars)
         -> Escape (full 12.0 s: 2nd bite, shaft riser, 4 smashes, Sky Reveal 7.5 s, 3 pulses, Cough 10.5 s)
         -> seamless Bar 8 drop into First Flight / Sky (16 bars + 2 bars across seam!)
         -> Clash (8 bars)
      5. Cost (full 7.5 s, quiet tender Pip catch & single living pulse)
      6. Afterimage (full 9.0 s, empty cloak, cold eye, Distant Toll at 6.0 s)
      7. The Way Home (full 15.0 s, D major sunrise descent)
         -> seamless Bar 10 handoff into Bell Isle Dawn Roam (full 16 bars + 4 bars across seam!)
    """
    gap_short = np.zeros((int(0.65 * SR), 2), dtype=np.float64)
    xf_beat = int(round(BEAT_S * SR))
    xf_tight = int(round(0.02 * SR))

    segments: List[Tuple[str, np.ndarray, int]] = []  # (label, audio, xfade_before_samples)

    # Act I: The Fall & Hollow
    segments.append(("01. The Pull + Last Link + Fall (pull, 10.5s)", audios["finale_pull"], 0))
    hol = _fade_end(np.vstack([audios["finale_hollow"], audios["finale_hollow"][:2 * BAR_SAMPLES]]), 0.65)
    segments.append(("02. The Hollow — Chain Fights (hollow, 16+2 bars w/ seam)", hol, int(0.15 * SR)))

    # Act II: Reunited & The Brood
    segments.append(("03. Reunited — Light Returns (reunite, 6.0s)", audios["finale_reunite"], -1))  # -1 = gap_short
    hop = _fade_end(audios["finale_hopeless"][:8 * BAR_SAMPLES], 0.65)
    segments.append(("04. The Brood — Unwinnable Dread (hopeless, 8-bar excerpt)", hop, int(0.12 * SR)))

    # Act III: Continuous Anime Climax Suite (Fusion -> Battle -> Escape -> First Flight -> Clash)
    segments.append(("05. Pip's Choice / Inside / Rebirth (fusion, 10.5s)", audios["finale_fusion"], -1))
    bat = audios["finale_battle"][:16 * BAR_SAMPLES]
    segments.append(("06. Super-Lantern Ground Fight (battle, 16-bar excerpt)", bat, xf_tight))
    segments.append(("07. Second Bite -> Shaft Riser -> Sky Reveal -> Cough (escape, 12.0s)", audios["finale_escape"], int(0.12 * SR)))
    sky_ex = np.vstack([audios["finale_sky"][:16 * BAR_SAMPLES], audios["finale_sky"][-2 * BAR_SAMPLES:], audios["finale_sky"][:2 * BAR_SAMPLES]])
    segments.append(("08. First Flight & Sky Fight (first_flight / sky, lifted theme w/ seam)", sky_ex, xf_tight))
    cla = _fade_end(audios["finale_clash"][:8 * BAR_SAMPLES], 0.45)
    segments.append(("09. Beam Clash (clash, 8-bar excerpt)", cla, xf_beat))

    # Act IV: Cost -> Afterimage -> Way Home -> Bell Isle Dawn Roam
    segments.append(("10. The Cost — Hurt Pip & Living Pulse (cost, 7.5s)", audios["finale_cost"], int(0.18 * SR)))
    segments.append(("11. Afterimage — Empty Cloak & Distant Toll (afterimage, 9.0s)", audios["finale_afterimage"], int(0.25 * SR)))
    segments.append(("12. The Way Home — First Dawn in D Major (home, 15.0s)", audios["finale_home"], int(0.25 * SR)))
    roam = _fade_end(np.vstack([audios["finale_dawn_roam"], audios["finale_dawn_roam"][:4 * BAR_SAMPLES]]), 1.10)
    segments.append(("13. Bell Isle Dawn Roam — Wearing the Cloak (dawn_roam, 16+4 bars w/ seam)", roam, int(0.35 * SR)))

    full = np.zeros((0, 2), dtype=np.float64)
    cue_sheet: List[Dict] = []
    for label, seg, xf in segments:
        if full.shape[0] == 0:
            start_s = 0.0
            full = seg
        elif xf < 0:
            full = np.vstack([full, gap_short])
            start_s = full.shape[0] / SR
            full = np.vstack([full, seg])
        elif xf == 0:
            start_s = full.shape[0] / SR
            full = np.vstack([full, seg])
        else:
            start_s = max(0.0, (full.shape[0] - xf) / SR)
            full = xfade_concat(full, seg, xf)
        cue_sheet.append({"label": label, "start_s": round(start_s, 2), "timestamp": _fmt_ts(start_s)})

    tmp_wav = out_m4a.with_suffix(".wav")
    write_wav(tmp_wav, full)
    encode_m4a(tmp_wav, out_m4a)
    tmp_wav.unlink(missing_ok=True)
    return cue_sheet


FINALE2_UPDATED = {
    "finale_pull",
    "finale_hollow",
    "finale_reunite",
    "finale_fusion",
    "finale_escape",
    "finale_cost",
    "finale_afterimage",
    "finale_home",
    "finale_dawn_roam",
}


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    sf2 = find_sf2()
    renderer = ensure_renderer()

    pieces = [
        compose_pull(),
        compose_hollow(),
        compose_reunite(),
        compose_hopeless(),
        compose_fusion(),
        build_battle_or_sky(is_sky=False),
        compose_escape(),
        build_battle_or_sky(is_sky=True),
        compose_clash(),
        compose_cost(),
        compose_afterimage(),
        compose_home(),
        compose_dawn_roam(),
        compose_dawn(),
    ]

    args = sys.argv[1:]
    build_reel = ("--reel" in args) or (not args) or ("--new" in args)
    if "--new" in args:
        only = set(FINALE2_UPDATED)
    else:
        only = {a for a in args if not a.startswith("--")}

    rendered_map: Dict[str, np.ndarray] = {}
    report: List[Dict] = []

    for piece in pieces:
        name = piece["name"]
        if only and name not in only:
            existing = load_existing_audio(name)
            if existing is not None:
                rendered_map[name] = existing
                ogg_path = OUT_DIR / f"{name}.ogg"
                report.append({
                    "name": name,
                    "bars": piece["bars"],
                    "dur_s": round(existing.shape[0] / SR, 4),
                    "samples": int(existing.shape[0]),
                    "loop": piece["loop"],
                    "lufs": round(measure_lufs(existing), 2),
                    "true_peak_db": round(measure_true_peak_db(existing), 2),
                    "seam_delta": round(float(np.max(np.abs(existing[-1] - existing[0]))), 5),
                    "ogg_bytes": ogg_path.stat().st_size if ogg_path.exists() else 0,
                    "reused_r1": True,
                })
            continue
        print(f"Rendering {name} ({piece['bars']} bars, {'loop' if piece['loop'] else 'one-shot'})...")
        audio, stats = render_piece(piece, renderer, sf2)
        wav_path = WORK_DIR / f"{name}.wav"
        m4a_path = WORK_DIR / f"{name}.m4a"
        ogg_path = OUT_DIR / f"{name}.ogg"
        write_wav(wav_path, audio)
        encode_m4a(wav_path, m4a_path)
        encode_ogg(audio, ogg_path)
        stats["ogg_bytes"] = ogg_path.stat().st_size
        print(
            f"  -> {ogg_path.name}: {stats['dur_s']:.3f}s | "
            f"{stats['lufs']:.2f} LUFS | TP {stats['true_peak_db']:.2f} dBTP | "
            f"seam {stats['seam_delta']:.5f} | {stats['ogg_bytes'] // 1024} KB"
        )
        rendered_map[name] = audio
        report.append(stats)

    if build_reel and len(rendered_map) >= 13:
        audition_path = WORK_DIR / "audition.m4a"
        cue_sheet = build_audition_reel(rendered_map, audition_path)
        print(f"Wrote audition reel: {audition_path} ({audition_path.stat().st_size // 1024} KB)")
        for row in cue_sheet:
            print(f"  [{row['timestamp']}] {row['label']}")
        (WORK_DIR / "audition_cues.json").write_text(json.dumps(cue_sheet, indent=2))
        (WORK_DIR / "stats.json").write_text(json.dumps(report, indent=2))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
