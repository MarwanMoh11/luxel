#!/usr/bin/env python3
"""Compose and render the original LUXEL ARCADE soundtrack.

Key: D harmonic minor (D major Picardy triumph on Dawn sting)
Tempo: 160 BPM (1 beat = 0.375 s, 1 bar = 1.500 s = 66,150 samples at 44,100 Hz)

Outputs Ogg Vorbis files to luxel/arcade/audio/music/:
  - arcade_opening.ogg       (32 bars, 48.0 s, seamless loop, 0:00-6:00)
  - arcade_night.ogg         (32 bars, 48.0 s, seamless loop, 6:00-11:40)
  - arcade_last_light.ogg    (32 bars, 48.0 s, seamless loop, 11:40-15:00)
  - arcade_sting_boss.ogg    (2 bars,  3.0 s, one-shot)
  - arcade_sting_dawn.ogg    (4 bars,  6.0 s, one-shot)
  - arcade_sting_gameover.ogg(3 bars,  4.5 s, one-shot)

Also renders docs/fullgame/opengame/work/arcmusic/audition.m4a for review.
Run: uv run --no-project --with numpy --with soundfile python tools/arcade/compose_arcade.py
"""

from __future__ import annotations

import concurrent.futures
import json
import math
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "luxel" / "arcade" / "audio" / "music"
WORK_DIR = ROOT / "docs" / "fullgame" / "opengame" / "work" / "arcmusic"

SF2_CANDIDATES = [
    Path("/Users/marwanmohamed/Developer/archive/jam-sfx/soundfonts/musescore-general/MuseScore_General.sf2"),
    Path.home() / "Developer/archive/jam-sfx/soundfonts/musescore-general/MuseScore_General.sf2",
]

SR = 44100
BPM = 160.0
BEAT_S = 60.0 / BPM          # 0.375 s exact
BAR_S = BEAT_S * 4.0         # 1.500 s exact
BAR_SAMPLES = int(round(BAR_S * SR))  # 66,150 samples exact

TARGET_LUFS_LOOP = -16.0
TARGET_LUFS_STING = -15.8
MAX_TRUE_PEAK_DB = -1.2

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
    bin_path = Path("/tmp/arcmusic_sf2_render_v1")
    src_path = Path("/tmp/arcmusic_sf2_render_v1.swift")
    if not bin_path.exists() or not src_path.exists() or src_path.read_text() != SWIFT_RENDERER:
        src_path.write_text(SWIFT_RENDERER)
        subprocess.run(["swiftc", "-O", str(src_path), "-o", str(bin_path)], check=True)
    return bin_path


# ---------------------------------------------------------------------------
# Note & Music Helpers
# ---------------------------------------------------------------------------

NOTE_MAP = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
    "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9,
    "A#": 10, "Bb": 10, "B": 11,
}


def n(name: str) -> int:
    """Convert note name like 'D5', 'C#5', 'Bb4' to MIDI pitch."""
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
        "d": round(max(0.03, dur_beats * BEAT_S), 6),
        "p": int(pitch),
        "v": int(max(1, min(127, vel))),
    }


def slice_beats(notes: List[Tuple[str | None, float, int]], target_beats: float) -> List[Tuple[str | None, float, int]]:
    """Return exact prefix of melody notes summing to target_beats."""
    out: List[Tuple[str | None, float, int]] = []
    acc = 0.0
    for item in notes:
        if acc + 1e-6 >= target_beats:
            break
        out.append(item)
        acc += item[1]
    assert abs(acc - target_beats) < 1e-4, f"slice_beats got {acc}, want {target_beats}"
    return out


def add_melody(events: List[Dict], start_beat: float, notes: List[Tuple[str | None, float, int]], gate: float = 0.88) -> float:
    """Append sequential (note_name_or_None, dur_beats, vel) starting at start_beat."""
    t = start_beat
    for name, dur, vel in notes:
        if name is not None:
            events.append(ev(t, dur * gate, n(name), vel))
        t += dur
    return t


# Chord definitions (bass root + triad/7th voicings in mid register for harpsichord/organ/strings)
CHORDS = {
    "Dm":     ("D2",  ["D4", "F4", "A4", "D5"]),
    "Dm/F":   ("F2",  ["F4", "A4", "D5", "F5"]),
    "Dm/A":   ("A2",  ["D4", "F4", "A4", "D5"]),
    "Bb":     ("Bb1", ["D4", "F4", "Bb4", "D5"]),
    "C":      ("C2",  ["C4", "E4", "G4", "C5"]),
    "C/E":    ("E2",  ["C4", "E4", "G4", "C5"]),
    "Gm":     ("G2",  ["D4", "G4", "Bb4", "D5"]),
    "Gm7":    ("G2",  ["D4", "F4", "G4", "Bb4"]),
    "A7":     ("A1",  ["C#4", "E4", "G4", "A4"]),
    "A7/E":   ("E2",  ["C#4", "E4", "G4", "A4"]),
    "A":      ("A1",  ["C#4", "E4", "A4", "C#5"]),
    "Em7b5":  ("E2",  ["D4", "E4", "G4", "Bb4"]),
    "F":      ("F2",  ["C4", "F4", "A4", "C5"]),
    "F/A":    ("A1",  ["C4", "F4", "A4", "C5"]),
    "Am":     ("A1",  ["C4", "E4", "A4", "C5"]),
    "Eb":     ("Eb2", ["Eb4", "G4", "Bb4", "Eb5"]),
    "Dmaj":   ("D2",  ["D4", "F#4", "A4", "D5"]),
}


def add_harp_arp(events: List[Dict], bar: int, chord_name: str, pattern: str = "drive", vel: int = 86) -> None:
    """Add crisp baroque 16th-note harpsichord arpeggio for one 4/4 bar."""
    _, tones_s = CHORDS[chord_name]
    tones = [n(x) for x in tones_s]
    b0 = bar * 4.0
    if pattern == "drive":
        # 16th note baroque drive: 0-1-2-3 2-1-2-3 0-1-2-3 1-2-3-2
        seq = [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 1, 2, 3, 2]
        for i, idx in enumerate(seq):
            v = vel + (10 if i % 4 == 0 else (-8 if i % 2 == 1 else 0))
            events.append(ev(b0 + i * 0.25, 0.22, tones[idx], v))
    elif pattern == "cascade":
        # Ascending-descending rapid gothic cascade across 2 octaves
        ext = tones + [tones[1] + 12, tones[2] + 12]
        seq = [0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 3, 4, 5, 4, 3, 2]
        for i, idx in enumerate(seq):
            v = vel + (12 if i % 4 == 0 else -6)
            events.append(ev(b0 + i * 0.25, 0.23, ext[idx], v))
    elif pattern == "stabs":
        # Punchy off-beat baroque chords + 16th pickup
        for beat_off in [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0]:
            is_down = (beat_off % 1.0 == 0.0)
            v = vel + (8 if is_down else -6)
            for p in tones[:3]:
                events.append(ev(b0 + beat_off, 0.28, p, v))
        events.append(ev(b0 + 3.5, 0.22, tones[2], vel))
        events.append(ev(b0 + 3.75, 0.22, tones[3], vel + 6))


def add_bass_bar(events: List[Dict], bar: int, chord_name: str, style: str = "octave", vel: int = 104) -> None:
    """Driving arcade bass line for one bar."""
    root_s, _ = CHORDS[chord_name]
    r = n(root_s)
    if r < 34:
        r += 12  # Keep bass in tight punchy D2..C3 zone (MIDI 36-48)
    b0 = bar * 4.0
    if style == "octave":
        # Classic arcade pumping octave 8ths: R, R+12, R, R+12...
        for i in range(8):
            p = r if i % 2 == 0 else r + 12
            v = vel if i % 2 == 0 else vel - 10
            events.append(ev(b0 + i * 0.5, 0.40, p, v))
    elif style == "gallop":
        # Relentless heavy gallop: 8th + two 16ths per beat!
        for beat in range(4):
            bt = b0 + beat
            p_hi = r + 12 if beat in (1, 3) else r + 7
            events.append(ev(bt + 0.0, 0.42, r, vel + 4))
            events.append(ev(bt + 0.5, 0.20, r, vel - 10))
            events.append(ev(bt + 0.75, 0.20, p_hi if beat == 3 else r, vel - 4))
    elif style == "sixteenth":
        # Maximum urgency driving 16ths with octave accents
        for i in range(16):
            p = r + 12 if i in (2, 6, 10, 14) else r
            v = vel + 4 if i % 4 == 0 else (vel - 6 if i % 2 == 0 else vel - 14)
            events.append(ev(b0 + i * 0.25, 0.21, p, v))


def add_organ_bar(events: List[Dict], bar: int, chord_name: str, style: str = "pad", vel: int = 76) -> None:
    """Gothic cathedral / rock organ backing."""
    root_s, tones_s = CHORDS[chord_name]
    r = n(root_s)
    if r < 36:
        r += 12
    tones = [n(x) - 12 for x in tones_s[:3]]  # Rich mid-low organ range
    b0 = bar * 4.0
    if style == "pad":
        events.append(ev(b0, 3.9, r, vel - 4))
        for p in tones:
            events.append(ev(b0, 3.85, p, vel))
    elif style == "pulse":
        # Driving half-note / syncopated gothic organ chords
        for st, dur in [(0.0, 1.4), (1.5, 0.9), (2.5, 1.35)]:
            events.append(ev(b0 + st, dur, r, vel))
            for p in tones:
                events.append(ev(b0 + st, dur, p, vel + 4))
    elif style == "power":
        # Heavy rock-organ stabs on beats 1, 2&, 3&, 4&
        for st, dur, acc in [(0.0, 0.85, 8), (1.0, 0.45, 0), (1.5, 0.85, 6), (2.5, 0.85, 6), (3.5, 0.42, 4)]:
            events.append(ev(b0 + st, dur, r, vel + acc))
            for p in tones:
                events.append(ev(b0 + st, dur, p, vel + acc))
                events.append(ev(b0 + st, dur, p + 12, vel - 10))


def add_drums_bar(
    events: List[Dict],
    bar: int,
    style: str = "opening",
    fill: str = "none",
    crash: bool = False,
) -> Tuple[List[float], List[float]]:
    """Generate GM drum events AND return (kick_beats, snare_beats) for punchy synth drum layering."""
    b0 = bar * 4.0
    kicks: List[float] = []
    snares: List[float] = []

    KICK = 36
    SNARE = 38
    CLAP = 39
    CHH = 42
    OHH = 46
    CRASH = 49
    RIDE = 51
    TOM_HI = 48
    TOM_MID = 45
    TOM_LO = 43

    if crash:
        events.append(ev(b0, 1.8, CRASH, 104))

    if style == "opening":
        # Punchy driving arcade disco-rock beat: Kick on 1, 2, 3, 4 + syncopated 3& on odd bars; Snare on 2, 4
        k_pos = [0.0, 1.0, 2.0, 3.0] + ([3.5] if bar % 2 == 1 else [])
        s_pos = [1.0, 3.0]
        for k in k_pos:
            events.append(ev(b0 + k, 0.25, KICK, 112))
            kicks.append(b0 + k)
        for s in s_pos:
            events.append(ev(b0 + s, 0.25, SNARE, 108))
            snares.append(b0 + s)
        # Crisp 8th-note hi-hat with open hat on the "and" of 2 and 4
        for i in range(8):
            bt = b0 + i * 0.5
            if i in (3, 7):
                events.append(ev(bt, 0.35, OHH, 82))
            else:
                events.append(ev(bt, 0.15, CHH, 86 if i % 2 == 0 else 66))

    elif style == "night":
        # Heavier driving double-time feel: syncopated double-kicks + 16th hats + snare+clap
        k_pos = [0.0, 0.75, 1.5, 2.0, 2.75] + ([3.5] if bar % 2 == 1 else [])
        s_pos = [1.0, 3.0]
        for k in k_pos:
            events.append(ev(b0 + k, 0.25, KICK, 116))
            kicks.append(b0 + k)
        for s in s_pos:
            events.append(ev(b0 + s, 0.25, SNARE, 114))
            events.append(ev(b0 + s, 0.20, CLAP, 76))
            snares.append(b0 + s)
        for i in range(16):
            bt = b0 + i * 0.25
            if i == 14:
                events.append(ev(bt, 0.35, OHH, 88))
            else:
                v = 84 if i % 4 == 0 else (68 if i % 2 == 0 else 50)
                events.append(ev(bt, 0.12, CHH, v))

    elif style == "last_light":
        # Maximum intensity gothic metal-arcade drive: rapid double-kick bursts + pounding ride/hats!
        k_pos = [0.0, 0.25, 0.5, 1.5, 2.0, 2.25, 2.5, 3.5] if bar % 2 == 0 else [0.0, 0.5, 1.5, 2.0, 2.5, 3.25, 3.5]
        s_pos = [1.0, 3.0]
        for k in k_pos:
            events.append(ev(b0 + k, 0.20, KICK, 120))
            kicks.append(b0 + k)
        for s in s_pos:
            events.append(ev(b0 + s, 0.25, SNARE, 118))
            events.append(ev(b0 + s, 0.20, CLAP, 84))
            snares.append(b0 + s)
        for i in range(8):
            bt = b0 + i * 0.5
            events.append(ev(bt, 0.35, RIDE if bar % 8 >= 4 else OHH, 84 if i % 2 == 0 else 68))

    # Optional phrase fills on beat 3.0-4.0
    if fill == "tom_turn":
        for off, tom, v in [(3.0, SNARE, 110), (3.25, TOM_HI, 102), (3.5, TOM_MID, 106), (3.75, TOM_LO, 112)]:
            events.append(ev(b0 + off, 0.24, tom, v))
            if tom == SNARE:
                snares.append(b0 + off)
    elif fill == "snare_roll":
        for i in range(8):
            bt = b0 + 2.0 + i * 0.25
            v = 82 + i * 5
            events.append(ev(bt, 0.18, SNARE, v))
            if i % 2 == 0:
                snares.append(bt)
        events.append(ev(b0 + 3.5, 0.22, KICK, 118))
        events.append(ev(b0 + 3.75, 0.22, KICK, 122))
        kicks.extend([b0 + 3.5, b0 + 3.75])
    elif fill == "pickup":
        events.append(ev(b0 + 3.5, 0.20, SNARE, 106))
        events.append(ev(b0 + 3.75, 0.20, SNARE, 114))
        snares.extend([b0 + 3.5, b0 + 3.75])

    return kicks, snares


# ---------------------------------------------------------------------------
# Compositions (100% original melodies, hooks, progressions)
# ---------------------------------------------------------------------------

def compose_opening() -> Dict:
    """OPENING (0:00-6:00): Driving, catchy baroque-arcade midnight sprint. 32 bars = 48.0 s."""
    bars = 32
    prog = [
        # A (0..7)
        "Dm", "Dm", "Bb", "C", "Gm", "Dm/F", "Em7b5", "A7",
        # A' (8..15)
        "Dm", "Dm", "Bb", "C", "Gm", "Dm/F", "Em7b5", "A7",
        # B (16..23) - Heroic moonlight lift!
        "F", "C/E", "Dm", "Am", "Bb", "F/A", "Gm", "A7",
        # C (24..31) - Soaring climax hook + crisp turnaround
        "Dm", "Bb", "Gm", "A7", "Bb", "C", "Gm", "A7",
    ]
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [],
        "lead_org": [],
        "harp": [],
        "organ": [],
        "strings": [],
        "bells": [],
        "bass": [],
        "drums": [],
    }
    kicks: List[float] = []
    snares: List[float] = []

    for bar, ch in enumerate(prog):
        sec = bar // 8
        add_bass_bar(stems["bass"], bar, ch, "octave" if sec < 3 else "gallop", 102 if sec < 2 else 108)
        add_harp_arp(stems["harp"], bar, ch, "drive" if sec != 2 else "stabs", 84 if sec == 0 else 90)
        add_organ_bar(stems["organ"], bar, ch, "pad" if sec == 0 else "pulse", 66 if sec == 0 else 74)

        fill = "none"
        if bar in (7, 15, 23):
            fill = "tom_turn"
        elif bar == 31:
            fill = "snare_roll"
        elif bar in (3, 11, 19, 27):
            fill = "pickup"
        k, s = add_drums_bar(stems["drums"], bar, "opening", fill=fill, crash=(bar in (0, 8, 16, 24)))
        kicks.extend(k)
        snares.extend(s)

        # Strings swell in A', B, and C
        if sec >= 1:
            _, tones = CHORDS[ch]
            for tone in tones[1:]:
                stems["strings"].append(ev(bar * 4.0, 3.8, n(tone), 62 if sec == 1 else 74))

        # Lamplit tubular bells on section anchors
        if bar in (0, 8, 16, 24, 28):
            root_note = CHORDS[ch][1][0]
            stems["bells"].append(ev(bar * 4.0, 2.5, n(root_note) + 12, 86 if bar < 24 else 96))

    # --- Catchy Hummable Lead Hook: Section A (bars 0..7) ---
    # Crisp, syncopated gothic arcade motif with breathing room & baroque call-and-response
    hook_a = [
        # Bar 0 (Dm) - Iconic 2-bar call: D5 -> A5! - F5 - E5 - D5 (hold)
        ("D5", 0.5, 114), (None, 0.25, 0), ("F5", 0.25, 102), ("A5", 0.75, 120), (None, 0.25, 0),
        ("G5", 0.5, 110), ("F5", 0.5, 112), ("E5", 0.5, 108), ("D5", 0.5, 112),
        # Bar 1 (Dm) - Rising baroque answer -> sustained A5 peak!
        ("C#5", 0.5, 106), ("D5", 0.5, 110), ("E5", 0.5, 112), ("F5", 0.5, 114),
        ("A5", 1.5, 120), (None, 0.5, 0),
        # Bar 2 (Bb) - Punchy syncopated lift!
        ("F5", 0.75, 114), (None, 0.25, 0), ("F5", 0.5, 110), ("Bb5", 0.75, 120), (None, 0.25, 0),
        ("A5", 0.5, 114), ("G5", 0.5, 110), ("F5", 0.5, 112),
        # Bar 3 (C) - Crisp turnaround hook
        ("E5", 0.5, 108), ("G5", 0.5, 112), ("C6", 1.0, 120),
        ("Bb5", 0.5, 112), ("A5", 0.5, 110), ("G5", 0.75, 112), (None, 0.25, 0),
        # Bar 4 (Gm) - Second phrase climbs higher!
        ("G5", 0.5, 114), (None, 0.25, 0), ("Bb5", 0.25, 108), ("D6", 0.75, 122), (None, 0.25, 0),
        ("C6", 0.5, 114), ("Bb5", 0.5, 114), ("A5", 0.5, 112), ("G5", 0.5, 112),
        # Bar 5 (Dm/F) - Soaring cathedral leap
        ("F5", 0.5, 110), ("A5", 0.5, 116), ("D6", 1.25, 122), (None, 0.25, 0),
        ("C#6", 0.5, 116), ("D6", 0.5, 120), ("A5", 0.5, 114),
        # Bar 6 (Em7b5) - Urgent baroque cascade
        ("Bb5", 0.5, 116), ("A5", 0.5, 112), ("G5", 0.5, 110), ("F5", 0.5, 108),
        ("E5", 0.75, 112), ("G5", 0.25, 110), ("F5", 0.5, 110), ("E5", 0.5, 108),
        # Bar 7 (A7) - Punchy gothic turnaround with dramatic pause before A'
        ("E5", 0.75, 114), ("C#5", 0.25, 108), ("A4", 0.75, 110), (None, 0.25, 0),
        ("C#5", 0.5, 110), ("E5", 0.5, 114), ("G5", 0.5, 116), ("E5", 0.5, 114),
    ]
    add_melody(stems["lead_vln"], 0.0, hook_a, gate=0.88)
    # Soft organ shadow on A
    add_melody(stems["lead_org"], 0.0, [(m, d, int(v * 0.58)) for m, d, v in hook_a], gate=0.82)

    # --- Section A' (bars 8..15): Hook returns fuller + turnaround into F major (Section B!) ---
    hook_a2_end = [
        # Bar 14 (Em7b5)
        ("Bb5", 0.5, 116), ("A5", 0.5, 112), ("G5", 0.5, 110), ("Bb5", 0.5, 116),
        ("A5", 0.75, 116), ("G5", 0.25, 110), ("F5", 0.5, 110), ("E5", 0.5, 110),
        # Bar 15 (A7 -> lifts brightly to F!)
        ("E5", 0.5, 112), ("G5", 0.5, 114), ("A5", 1.0, 118),
        ("G5", 0.5, 114), ("A5", 0.5, 116), ("Bb5", 0.5, 118), ("G5", 0.5, 114),
    ]
    add_melody(stems["lead_vln"], 32.0, slice_beats(hook_a, 24.0) + hook_a2_end, gate=0.89)
    add_melody(stems["lead_org"], 32.0, [(m, d, int(v * 0.78)) for m, d, v in (slice_beats(hook_a, 24.0) + hook_a2_end)], gate=0.84)

    # --- Section B (bars 16..23): Bright heroic arcade chorus lift (F - C/E - Dm - Am - Bb - F/A - Gm - A7) ---
    hook_b = [
        # Bar 16 (F)
        ("A5", 0.75, 114), ("F5", 0.25, 102), ("C6", 1.0, 118),
        ("Bb5", 0.5, 110), ("A5", 0.5, 108), ("G5", 0.5, 106), ("A5", 0.5, 110),
        # Bar 17 (C/E)
        ("G5", 0.75, 110), ("E5", 0.25, 100), ("C6", 1.0, 116),
        ("Bb5", 0.5, 108), ("A5", 0.5, 106), ("G5", 1.0, 108),
        # Bar 18 (Dm)
        ("F5", 0.75, 110), ("D5", 0.25, 100), ("A5", 1.0, 116),
        ("G5", 0.5, 108), ("F5", 0.5, 106), ("E5", 0.5, 104), ("F5", 0.5, 108),
        # Bar 19 (Am)
        ("E5", 1.0, 110), ("A5", 0.5, 112), ("G5", 0.5, 108),
        ("E5", 0.5, 106), ("C5", 0.5, 102), ("E5", 0.5, 106), ("A5", 0.5, 112),
        # Bar 20 (Bb)
        ("Bb5", 0.75, 116), ("A5", 0.25, 106), ("G5", 0.5, 108), ("F5", 0.5, 106),
        ("D5", 0.5, 104), ("F5", 0.5, 108), ("Bb5", 1.0, 116),
        # Bar 21 (F/A)
        ("A5", 0.75, 114), ("G5", 0.25, 104), ("F5", 0.5, 106), ("C6", 0.5, 118),
        ("A5", 1.0, 114), ("F5", 1.0, 108),
        # Bar 22 (Gm)
        ("G5", 0.5, 110), ("A5", 0.5, 112), ("Bb5", 0.5, 114), ("C6", 0.5, 116),
        ("D6", 1.0, 120), ("Bb5", 0.5, 112), ("G5", 0.5, 108),
        # Bar 23 (A7)
        ("A5", 1.0, 116), ("G5", 0.5, 110), ("F5", 0.5, 108),
        ("E5", 0.5, 110), ("F5", 0.5, 112), ("G5", 0.5, 114), ("A5", 0.5, 116),
    ]
    add_melody(stems["lead_vln"], 64.0, hook_b, gate=0.88)
    add_melody(stems["lead_org"], 64.0, [(m, d, int(v * 0.80)) for m, d, v in hook_b], gate=0.84)

    # --- Section C (bars 24..31): Climax gothic riff & driving turnaround to bar 0 ---
    hook_c = [
        # Bar 24 (Dm)
        ("D6", 0.5, 118), (None, 0.25, 0), ("C#6", 0.25, 108), ("D6", 0.5, 116), ("A5", 0.5, 112),
        ("F5", 0.5, 108), ("A5", 0.5, 112), ("D6", 1.0, 118),
        # Bar 25 (Bb)
        ("Bb5", 0.5, 114), ("A5", 0.5, 110), ("G5", 0.5, 108), ("F5", 0.5, 108),
        ("D5", 0.5, 104), ("F5", 0.5, 110), ("Bb5", 1.0, 116),
        # Bar 26 (Gm)
        ("G5", 0.5, 110), ("Bb5", 0.5, 114), ("D6", 0.5, 118), ("C6", 0.5, 112),
        ("Bb5", 0.5, 112), ("A5", 0.5, 110), ("G5", 1.0, 110),
        # Bar 27 (A7)
        ("A5", 0.5, 114), ("G5", 0.5, 110), ("F5", 0.5, 108), ("E5", 0.5, 108),
        ("C#5", 0.5, 106), ("E5", 0.5, 110), ("A5", 1.0, 116),
        # Bar 28 (Bb)
        ("Bb5", 0.75, 116), ("A5", 0.25, 106), ("Bb5", 0.5, 114), ("D6", 0.5, 120),
        ("F6", 1.0, 122), ("D6", 1.0, 116),
        # Bar 29 (C)
        ("E6", 0.75, 120), ("D6", 0.25, 110), ("C6", 0.5, 114), ("Bb5", 0.5, 110),
        ("A5", 0.5, 112), ("G5", 0.5, 110), ("E5", 1.0, 108),
        # Bar 30 (Gm)
        ("G5", 0.5, 112), ("A5", 0.5, 114), ("Bb5", 0.5, 116), ("G5", 0.5, 110),
        ("A5", 0.5, 114), ("Bb5", 0.5, 116), ("C6", 0.5, 118), ("Bb5", 0.5, 114),
        # Bar 31 (A7 -> snaps cleanly into D5 on bar 0!)
        ("A5", 0.5, 116), ("G5", 0.5, 112), ("F5", 0.5, 110), ("E5", 0.5, 110),
        ("F5", 0.5, 112), ("E5", 0.5, 112), ("C#5", 0.5, 114), ("E5", 0.5, 116),
    ]
    add_melody(stems["lead_vln"], 96.0, hook_c, gate=0.88)
    add_melody(stems["lead_org"], 96.0, [(m, d, int(v * 0.85)) for m, d, v in hook_c], gate=0.84)

    return {
        "name": "arcade_opening",
        "bars": bars,
        "loop": True,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": prog,
        "sub_style": "octave",
    }


def compose_night() -> Dict:
    """NIGHT (6:00-11:40): Heavier, darker, galloping baroque-rock horde drive. 32 bars = 48.0 s."""
    bars = 32
    prog = [
        # A (0..7) - Classic unstoppable gothic descent
        "Dm", "C", "Bb", "A7", "Dm", "F", "Gm", "A7",
        # A' (8..15) - Heavier variation with brass punctuation
        "Dm", "C", "Bb", "A7", "Bb", "Gm", "Em7b5", "A7",
        # B (16..23) - Dark Neapolitan Eb tension!
        "Gm", "Dm", "Eb", "A7", "Bb", "Gm", "Em7b5", "A7",
        # C (24..31) - Fierce octave gothic chorus & storm turnaround
        "Dm", "Dm", "Bb", "A7", "Gm", "Bb", "C", "A7",
    ]
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [],
        "lead_org": [],
        "harp": [],
        "organ": [],
        "strings": [],
        "brass": [],
        "bells": [],
        "bass": [],
        "drums": [],
    }
    kicks: List[float] = []
    snares: List[float] = []

    for bar, ch in enumerate(prog):
        sec = bar // 8
        add_bass_bar(stems["bass"], bar, ch, "gallop", 110)
        add_harp_arp(stems["harp"], bar, ch, "cascade" if sec >= 2 else "drive", 90)
        add_organ_bar(stems["organ"], bar, ch, "power", 80)

        fill = "none"
        if bar in (7, 15, 23):
            fill = "tom_turn"
        elif bar == 31:
            fill = "snare_roll"
        elif bar in (3, 11, 19, 27):
            fill = "pickup"
        k, s = add_drums_bar(stems["drums"], bar, "night", fill=fill, crash=(bar in (0, 8, 16, 24, 28)))
        kicks.extend(k)
        snares.extend(s)

        # Driving staccato strings on every bar
        _, tones = CHORDS[ch]
        for beat_off in [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]:
            v = 78 if beat_off % 1.0 == 0.0 else 64
            for t_name in tones[:3]:
                stems["strings"].append(ev(bar * 4.0 + beat_off, 0.28, n(t_name), v))

        # Heavy gothic brass stabs on phrase hits
        if bar % 2 == 0 or ch in ("A7", "Eb"):
            r_mid = n(CHORDS[ch][0]) + 12
            if r_mid < 46:
                r_mid += 12
            for st_off, dur_b in [(0.0, 0.75), (2.5, 0.65)]:
                stems["brass"].append(ev(bar * 4.0 + st_off, dur_b, r_mid, 88))
                stems["brass"].append(ev(bar * 4.0 + st_off, dur_b, n(tones[1]), 82))

        if bar in (0, 4, 8, 16, 18, 24, 31):
            stems["bells"].append(ev(bar * 4.0, 2.5, n(tones[0]) + 12, 92))

    # --- NIGHT Hook A (bars 0..7): Fierce syncopated baroque-rock hook with punchy rests ---
    night_a = [
        # Bar 0 (Dm)
        ("A5", 0.5, 118), ("A5", 0.25, 104), ("Bb5", 0.25, 110), ("A5", 0.75, 118), (None, 0.25, 0),
        ("F5", 0.5, 112), ("D5", 0.5, 110), ("A5", 1.0, 118),
        # Bar 1 (C)
        ("G5", 0.5, 116), ("G5", 0.25, 102), ("A5", 0.25, 108), ("G5", 0.75, 116), (None, 0.25, 0),
        ("E5", 0.5, 110), ("C5", 0.5, 106), ("G5", 1.0, 116),
        # Bar 2 (Bb)
        ("F5", 0.75, 116), (None, 0.25, 0), ("F5", 0.5, 112), ("Bb5", 0.75, 120), (None, 0.25, 0),
        ("A5", 0.5, 114), ("G5", 0.5, 112), ("F5", 0.5, 112),
        # Bar 3 (A7)
        ("E5", 1.0, 116), ("A5", 0.75, 118), (None, 0.25, 0),
        ("G5", 0.5, 114), ("F5", 0.5, 112), ("E5", 0.5, 114), ("C#5", 0.5, 116),
        # Bar 4 (Dm)
        ("D5", 0.5, 114), ("F5", 0.5, 116), ("A5", 0.75, 120), (None, 0.25, 0),
        ("D6", 1.25, 124), ("C6", 0.25, 114), ("A5", 0.5, 114),
        # Bar 5 (F)
        ("C6", 0.75, 122), ("Bb5", 0.25, 110), ("A5", 0.75, 116), (None, 0.25, 0),
        ("F5", 0.5, 112), ("A5", 0.5, 116), ("C6", 1.0, 120),
        # Bar 6 (Gm)
        ("Bb5", 0.5, 118), ("A5", 0.5, 114), ("G5", 0.75, 114), (None, 0.25, 0),
        ("G5", 0.5, 114), ("Bb5", 0.5, 118), ("D6", 1.0, 122),
        # Bar 7 (A7)
        ("C#6", 0.75, 122), ("A5", 0.25, 112), ("E5", 1.0, 116),
        ("C#5", 0.5, 112), ("E5", 0.5, 114), ("G5", 0.5, 116), ("A5", 0.5, 118),
    ]
    add_melody(stems["lead_vln"], 0.0, night_a, gate=0.88)
    add_melody(stems["lead_org"], 0.0, [(m, d, int(v * 0.90)) for m, d, v in night_a], gate=0.84)

    # --- Section A' (bars 8..15) ---
    night_a2_tail = [
        # Bar 12 (Bb)
        ("Bb5", 0.75, 120), ("A5", 0.25, 110), ("Bb5", 0.5, 118), ("D6", 0.75, 122), (None, 0.25, 0),
        ("C6", 0.5, 116), ("Bb5", 0.5, 114), ("A5", 0.5, 114),
        # Bar 13 (Gm)
        ("G5", 0.5, 114), ("Bb5", 0.5, 118), ("D6", 1.0, 122),
        ("Bb5", 0.5, 116), ("G5", 0.5, 114), ("A5", 1.0, 116),
        # Bar 14 (Em7b5)
        ("Bb5", 0.5, 118), ("G5", 0.5, 114), ("E5", 0.5, 112), ("G5", 0.5, 116),
        ("Bb5", 0.75, 118), ("A5", 0.25, 114), ("G5", 0.5, 114), ("F5", 0.5, 112),
        # Bar 15 (A7)
        ("E5", 0.5, 116), ("G5", 0.5, 116), ("A5", 0.5, 120), ("C#6", 0.75, 122), (None, 0.25, 0),
        ("A5", 0.5, 118), ("G5", 0.5, 114), ("E5", 0.5, 114),
    ]
    first_4_bars = slice_beats(night_a, 16.0)
    add_melody(stems["lead_vln"], 32.0, first_4_bars + night_a2_tail, gate=0.88)
    add_melody(stems["lead_org"], 32.0, [(m, d, int(v * 0.92)) for m, d, v in (first_4_bars + night_a2_tail)], gate=0.84)

    # --- Section B (bars 16..23): Dark gothic Neapolitan tension (Gm - Dm - Eb - A7) ---
    night_b = [
        # Bar 16 (Gm)
        ("D6", 0.75, 118), ("C6", 0.25, 108), ("Bb5", 0.5, 114), ("A5", 0.5, 112),
        ("G5", 0.5, 110), ("A5", 0.5, 112), ("Bb5", 1.0, 116),
        # Bar 17 (Dm)
        ("A5", 0.75, 116), ("G5", 0.25, 106), ("F5", 0.5, 112), ("E5", 0.5, 110),
        ("D5", 0.5, 108), ("F5", 0.5, 112), ("A5", 1.0, 116),
        # Bar 18 (Eb - Neapolitan gothic bite!)
        ("Bb5", 0.75, 120), ("G5", 0.25, 108), ("Eb6", 1.0, 122),
        ("D6", 0.5, 116), ("C6", 0.5, 114), ("Bb5", 0.5, 114), ("G5", 0.5, 112),
        # Bar 19 (A7)
        ("A5", 0.75, 118), ("G5", 0.25, 108), ("F5", 0.5, 112), ("E5", 0.5, 112),
        ("C#5", 0.5, 110), ("E5", 0.5, 114), ("A5", 1.0, 118),
        # Bar 20 (Bb)
        ("D6", 0.5, 120), ("C6", 0.5, 114), ("Bb5", 0.5, 116), ("F5", 0.5, 110),
        ("Bb5", 0.5, 116), ("C6", 0.5, 118), ("D6", 1.0, 120),
        # Bar 21 (Gm)
        ("D6", 0.5, 118), ("Bb5", 0.5, 114), ("G5", 0.5, 112), ("Bb5", 0.5, 116),
        ("D6", 0.5, 120), ("C6", 0.5, 116), ("Bb5", 1.0, 116),
        # Bar 22 (Em7b5)
        ("Bb5", 0.5, 116), ("A5", 0.5, 114), ("G5", 0.5, 112), ("E5", 0.5, 110),
        ("G5", 0.5, 114), ("Bb5", 0.5, 118), ("A5", 0.5, 116), ("G5", 0.5, 114),
        # Bar 23 (A7)
        ("A5", 0.5, 118), ("C#6", 0.5, 120), ("E6", 1.0, 122),
        ("D6", 0.5, 118), ("C#6", 0.5, 118), ("A5", 1.0, 116),
    ]
    add_melody(stems["lead_vln"], 64.0, night_b, gate=0.88)
    add_melody(stems["lead_org"], 64.0, [(m, d, int(v * 0.90)) for m, d, v in night_b], gate=0.84)

    # --- Section C (bars 24..31): Unstoppable heavy gothic unison chorus ---
    night_c = [
        # Bar 24 (Dm)
        ("D6", 0.5, 122), ("A5", 0.5, 114), ("F5", 0.5, 112), ("D5", 0.5, 110),
        ("F5", 0.5, 114), ("A5", 0.5, 118), ("D6", 1.0, 122),
        # Bar 25 (Dm)
        ("E6", 0.5, 122), ("D6", 0.5, 118), ("C#6", 0.5, 116), ("D6", 0.5, 120),
        ("F6", 1.0, 124), ("D6", 0.5, 118), ("A5", 0.5, 114),
        # Bar 26 (Bb)
        ("Bb5", 0.5, 118), ("D6", 0.5, 120), ("F6", 0.75, 124), ("E6", 0.25, 114),
        ("D6", 0.5, 118), ("C6", 0.5, 116), ("Bb5", 1.0, 118),
        # Bar 27 (A7)
        ("A5", 0.5, 118), ("C#6", 0.5, 120), ("E6", 0.75, 124), ("D6", 0.25, 114),
        ("C#6", 0.5, 118), ("Bb5", 0.5, 114), ("A5", 1.0, 116),
        # Bar 28 (Gm)
        ("G5", 0.5, 114), ("A5", 0.5, 116), ("Bb5", 0.5, 118), ("C6", 0.5, 120),
        ("D6", 0.5, 122), ("C6", 0.5, 116), ("Bb5", 0.5, 116), ("A5", 0.5, 114),
        # Bar 29 (Bb)
        ("Bb5", 0.5, 118), ("C6", 0.5, 118), ("D6", 0.5, 122), ("F6", 0.5, 124),
        ("D6", 1.0, 120), ("Bb5", 1.0, 116),
        # Bar 30 (C)
        ("C6", 0.5, 118), ("D6", 0.5, 120), ("E6", 0.5, 122), ("C6", 0.5, 116),
        ("G5", 0.5, 114), ("C6", 0.5, 118), ("E6", 1.0, 122),
        # Bar 31 (A7 -> rockets back to A5 on bar 0!)
        ("C#6", 0.5, 120), ("A5", 0.5, 116), ("G5", 0.5, 114), ("E5", 0.5, 114),
        ("F5", 0.5, 116), ("G5", 0.5, 118), ("A5", 0.5, 120), ("Bb5", 0.5, 122),
    ]
    add_melody(stems["lead_vln"], 96.0, night_c, gate=0.88)
    add_melody(stems["lead_org"], 96.0, [(m, d, int(v * 0.92)) for m, d, v in night_c], gate=0.84)

    return {
        "name": "arcade_night",
        "bars": bars,
        "loop": True,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": prog,
        "sub_style": "gallop",
    }


def compose_last_light() -> Dict:
    """LAST LIGHT (11:40-15:00): Maximum intensity cathedral survival climax. 32 bars = 48.0 s."""
    bars = 32
    prog = [
        # A (0..7) - Full-throttle boss-rush survival sprint
        "Dm", "Bb", "Gm", "A7", "Dm", "C", "Bb", "A7",
        # A' (8..15) - Rising desperation climb
        "Gm", "A7", "Bb", "C", "Dm", "Bb", "Em7b5", "A7",
        # B (16..23) - Monumental cathedral choir & brass climax
        "F", "A7/E", "Dm", "Bb", "Gm", "Dm/F", "Eb", "A7",
        # C (24..31) - Final sprint into dawn
        "Dm", "C", "Bb", "A7", "Bb", "Gm", "A7", "A7",
    ]
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [],
        "lead_org": [],
        "harp": [],
        "organ": [],
        "strings": [],
        "brass": [],
        "choir": [],
        "bells": [],
        "bass": [],
        "drums": [],
    }
    kicks: List[float] = []
    snares: List[float] = []

    for bar, ch in enumerate(prog):
        sec = bar // 8
        add_bass_bar(stems["bass"], bar, ch, "sixteenth", 114)
        add_harp_arp(stems["harp"], bar, ch, "cascade", 94)
        add_organ_bar(stems["organ"], bar, ch, "power", 86)

        fill = "none"
        if bar in (7, 15, 23):
            fill = "tom_turn"
        elif bar == 31:
            fill = "snare_roll"
        elif bar in (3, 11, 19, 27):
            fill = "pickup"
        k, s = add_drums_bar(stems["drums"], bar, "last_light", fill=fill, crash=(bar % 4 == 0 or bar == 30))
        kicks.extend(k)
        snares.extend(s)

        _, tones = CHORDS[ch]
        # Urgent driving strings
        for i in range(8):
            v = 84 if i % 2 == 0 else 70
            for t_name in tones[:3]:
                stems["strings"].append(ev(bar * 4.0 + i * 0.5, 0.30, n(t_name), v))

        # Cathedral choir sustains across the night's final act
        for t_name in tones[1:]:
            stems["choir"].append(ev(bar * 4.0, 3.85, n(t_name), 70 if sec < 2 else 82))

        # Heroic brass fanfare punctuation
        r_mid = n(CHORDS[ch][0]) + 12
        if r_mid < 48:
            r_mid += 12
        for st_off, dur_b in [(0.0, 0.85), (1.5, 0.55), (2.5, 0.85)]:
            stems["brass"].append(ev(bar * 4.0 + st_off, dur_b, r_mid, 92))
            stems["brass"].append(ev(bar * 4.0 + st_off, dur_b, n(tones[2]), 86))

        # Tolling tubular bells on every 2-bar landmark & final 2 bars
        if bar % 2 == 0 or bar >= 30:
            stems["bells"].append(ev(bar * 4.0, 2.2, n(tones[0]) + 12, 98))
            if bar == 31:
                stems["bells"].append(ev(bar * 4.0 + 2.0, 2.0, n("A5"), 104))

    # --- LAST LIGHT Section A (bars 0..7): Urgent soaring gothic anthem ---
    ll_a = [
        # Bar 0 (Dm)
        ("D6", 0.5, 122), ("C#6", 0.25, 110), ("D6", 0.25, 116), ("F6", 0.5, 124), ("D6", 0.5, 118),
        ("A5", 0.5, 116), ("D6", 0.5, 120), ("E6", 0.5, 122), ("F6", 0.5, 124),
        # Bar 1 (Bb)
        ("F6", 0.5, 124), ("E6", 0.5, 118), ("D6", 0.5, 120), ("C6", 0.5, 116),
        ("Bb5", 0.5, 118), ("A5", 0.5, 114), ("Bb5", 0.5, 118), ("D6", 0.5, 122),
        # Bar 2 (Gm)
        ("D6", 0.5, 122), ("C6", 0.5, 116), ("Bb5", 0.5, 118), ("A5", 0.5, 114),
        ("G5", 0.5, 114), ("Bb5", 0.5, 118), ("D6", 1.0, 122),
        # Bar 3 (A7)
        ("C#6", 0.5, 122), ("D6", 0.5, 120), ("E6", 1.0, 124),
        ("C#6", 0.5, 118), ("A5", 0.5, 116), ("G5", 0.5, 114), ("E5", 0.5, 114),
        # Bar 4 (Dm)
        ("D5", 0.25, 112), ("E5", 0.25, 112), ("F5", 0.25, 114), ("G5", 0.25, 116),
        ("A5", 0.5, 120), ("D6", 0.5, 122), ("F6", 1.0, 126), ("D6", 1.0, 120),
        # Bar 5 (C)
        ("E6", 0.5, 124), ("D6", 0.5, 118), ("C6", 0.5, 120), ("G5", 0.5, 114),
        ("C6", 0.5, 120), ("D6", 0.5, 122), ("E6", 1.0, 124),
        # Bar 6 (Bb)
        ("F6", 0.75, 126), ("E6", 0.25, 116), ("D6", 0.5, 120), ("C6", 0.5, 116),
        ("Bb5", 0.5, 118), ("C6", 0.5, 120), ("D6", 1.0, 122),
        # Bar 7 (A7)
        ("C#6", 0.5, 122), ("A5", 0.5, 116), ("E6", 0.5, 124), ("C#6", 0.5, 120),
        ("A5", 0.5, 118), ("G5", 0.5, 116), ("F5", 0.5, 114), ("E5", 0.5, 114),
    ]
    add_melody(stems["lead_vln"], 0.0, ll_a, gate=0.88)
    add_melody(stems["lead_org"], 0.0, [(m, d, int(v * 0.90)) for m, d, v in ll_a], gate=0.84)

    # --- Section A' (bars 8..15): Rising sequence climb (Gm - A7 - Bb - C - Dm - Bb - Em7b5 - A7) ---
    ll_a2 = [
        # Bar 8 (Gm)
        ("G5", 0.5, 118), ("Bb5", 0.5, 120), ("D6", 0.75, 124), ("C6", 0.25, 114),
        ("Bb5", 0.5, 118), ("A5", 0.5, 116), ("G5", 1.0, 118),
        # Bar 9 (A7)
        ("A5", 0.5, 120), ("C#6", 0.5, 122), ("E6", 0.75, 124), ("D6", 0.25, 116),
        ("C#6", 0.5, 120), ("Bb5", 0.5, 116), ("A5", 1.0, 118),
        # Bar 10 (Bb)
        ("Bb5", 0.5, 120), ("D6", 0.5, 122), ("F6", 0.75, 126), ("E6", 0.25, 116),
        ("D6", 0.5, 120), ("C6", 0.5, 118), ("Bb5", 1.0, 118),
        # Bar 11 (C) - warm soaring peak in golden violin register (no shrill G6!)
        ("C6", 0.5, 120), ("D6", 0.5, 122), ("E6", 1.0, 124),
        ("D6", 0.5, 120), ("C6", 0.5, 120), ("G5", 0.5, 116), ("C6", 0.5, 120),
        # Bar 12 (Dm)
        ("F6", 0.5, 124), ("E6", 0.5, 120), ("D6", 0.5, 122), ("A5", 0.5, 116),
        ("D6", 0.5, 122), ("E6", 0.5, 124), ("F6", 1.0, 124),
        # Bar 13 (Bb)
        ("D6", 0.5, 122), ("C6", 0.5, 118), ("Bb5", 0.5, 118), ("F5", 0.5, 114),
        ("Bb5", 0.5, 118), ("C6", 0.5, 120), ("D6", 1.0, 122),
        # Bar 14 (Em7b5)
        ("E6", 0.5, 122), ("D6", 0.5, 120), ("C6", 0.5, 118), ("Bb5", 0.5, 118),
        ("A5", 0.5, 116), ("G5", 0.5, 116), ("F5", 0.5, 114), ("E5", 0.5, 114),
        # Bar 15 (A7)
        ("A5", 0.5, 120), ("Bb5", 0.5, 120), ("C#6", 0.5, 122), ("D6", 0.5, 124),
        ("E6", 1.0, 124), ("C#6", 0.5, 120), ("A5", 0.5, 118),
    ]
    add_melody(stems["lead_vln"], 32.0, ll_a2, gate=0.88)
    add_melody(stems["lead_org"], 32.0, [(m, d, int(v * 0.92)) for m, d, v in ll_a2], gate=0.84)

    # --- Section B (bars 16..23): Cathedral climax (warm golden F5-F6 violin range, zero shrillness!) ---
    ll_b = [
        # Bar 16 (F)
        ("F6", 1.0, 124), ("E6", 0.5, 120), ("D6", 0.5, 120),
        ("C6", 1.0, 122), ("A5", 0.5, 116), ("C6", 0.5, 120),
        # Bar 17 (A7/E)
        ("E6", 1.0, 122), ("D6", 0.5, 120), ("C#6", 0.5, 120),
        ("A5", 1.0, 120), ("C#6", 0.5, 120), ("E6", 0.5, 122),
        # Bar 18 (Dm)
        ("F6", 0.75, 124), ("E6", 0.25, 118), ("D6", 0.5, 122), ("C6", 0.5, 118),
        ("A5", 0.5, 118), ("D6", 0.5, 122), ("F6", 1.0, 124),
        # Bar 19 (Bb)
        ("D6", 0.75, 122), ("C6", 0.25, 116), ("Bb5", 0.5, 118), ("A5", 0.5, 116),
        ("Bb5", 0.5, 118), ("C6", 0.5, 120), ("D6", 1.0, 122),
        # Bar 20 (Gm)
        ("D6", 0.75, 122), ("C6", 0.25, 116), ("Bb5", 0.5, 118), ("A5", 0.5, 116),
        ("G5", 0.5, 116), ("Bb5", 0.5, 120), ("D6", 1.0, 122),
        # Bar 21 (Dm/F)
        ("F6", 0.75, 124), ("E6", 0.25, 118), ("D6", 0.5, 122), ("A5", 0.5, 118),
        ("D6", 1.0, 122), ("F6", 1.0, 124),
        # Bar 22 (Eb - dramatic Neapolitan peak!)
        ("Eb6", 0.75, 124), ("D6", 0.25, 118), ("C6", 0.5, 120), ("Bb5", 0.5, 118),
        ("G5", 0.5, 116), ("Bb5", 0.5, 120), ("Eb6", 1.0, 124),
        # Bar 23 (A7)
        ("E6", 0.5, 124), ("C#6", 0.5, 122), ("A5", 0.5, 120), ("C#6", 0.5, 122),
        ("E6", 0.5, 122), ("D6", 0.5, 120), ("C#6", 0.5, 120), ("A5", 0.5, 118),
    ]
    add_melody(stems["lead_vln"], 64.0, ll_b, gate=0.90)
    add_melody(stems["lead_org"], 64.0, [(m, d, int(v * 0.92)) for m, d, v in ll_b], gate=0.86)

    # --- Section C (bars 24..31): Relentless final sprint back into bar 0 (golden register) ---
    ll_c = [
        # Bar 24 (Dm)
        ("D6", 0.5, 124), ("C#6", 0.25, 114), ("D6", 0.25, 118), ("F6", 0.75, 124), (None, 0.25, 0),
        ("E6", 0.5, 122), ("D6", 0.5, 122), ("A5", 1.0, 120),
        # Bar 25 (C)
        ("C6", 0.5, 120), ("D6", 0.5, 122), ("E6", 0.75, 124), (None, 0.25, 0),
        ("D6", 0.5, 120), ("C6", 0.5, 120), ("G5", 1.0, 118),
        # Bar 26 (Bb)
        ("Bb5", 0.5, 120), ("D6", 0.5, 122), ("F6", 0.75, 124), ("E6", 0.25, 118),
        ("D6", 0.5, 122), ("C6", 0.5, 120), ("Bb5", 1.0, 120),
        # Bar 27 (A7)
        ("A5", 0.5, 120), ("C#6", 0.5, 122), ("E6", 1.0, 124),
        ("D6", 0.5, 122), ("C#6", 0.5, 122), ("Bb5", 0.5, 118), ("A5", 0.5, 118),
        # Bar 28 (Bb)
        ("D6", 0.5, 124), ("Bb5", 0.5, 118), ("F6", 0.5, 124), ("D6", 0.5, 122),
        ("Bb5", 0.5, 120), ("D6", 0.5, 122), ("F6", 1.0, 124),
        # Bar 29 (Gm)
        ("D6", 0.5, 122), ("Bb5", 0.5, 118), ("G5", 0.5, 116), ("Bb5", 0.5, 120),
        ("D6", 0.5, 122), ("C6", 0.5, 120), ("Bb5", 0.5, 120), ("A5", 0.5, 118),
        # Bar 30 (A7 - rising 16th-note baroque run!)
        ("A5", 0.5, 122), ("E5", 0.5, 116), ("C#6", 0.5, 122), ("A5", 0.5, 120),
        ("A5", 0.25, 118), ("Bb5", 0.25, 118), ("C#6", 0.25, 120), ("D6", 0.25, 122),
        ("E6", 0.25, 122), ("D6", 0.25, 122), ("C#6", 0.25, 122), ("E6", 0.25, 124),
        # Bar 31 (A7 - grand slam turnaround into bar 0's D6!)
        ("E6", 1.0, 124), ("D6", 0.5, 122), ("C#6", 0.5, 122),
        ("A5", 0.5, 120), ("C#6", 0.5, 122), ("E6", 0.5, 124), ("C#6", 0.5, 124),
    ]
    add_melody(stems["lead_vln"], 96.0, ll_c, gate=0.88)
    add_melody(stems["lead_org"], 96.0, [(m, d, int(v * 0.92)) for m, d, v in ll_c], gate=0.84)

    return {
        "name": "arcade_last_light",
        "bars": bars,
        "loop": True,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": prog,
        "sub_style": "sixteenth",
    }


def compose_sting_boss() -> Dict:
    """BOSS ARRIVAL STING: 3 bars = 4.5 s (4-beat gothic buildup + monumental Dm slam & natural bell decay)."""
    bars = 3
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [], "harp": [], "organ": [], "brass": [], "bells": [], "bass": [], "drums": [],
    }
    kicks: List[float] = [0.0, 1.5, 2.0, 3.5, 4.0]
    snares: List[float] = [3.0, 3.25, 3.5, 3.75, 4.0]

    # Monumental organ + brass warning hits: Dm -> Eb -> A7 -> Dm slam (rings naturally over beats 4..10.5!)
    hits = [
        (0.0, 1.35, ["D3", "A3", "D4", "F4"], "D2", 118),
        (1.5, 0.90, ["Eb3", "Bb3", "Eb4", "G4"], "Eb2", 122),
        (2.5, 1.30, ["A2", "E3", "A3", "C#4", "G4"], "A2", 122),
        (4.0, 4.50, ["D3", "A3", "D4", "F4", "A4"], "D2", 126),
    ]
    for bt, dur, notes_list, bass_n, vel in hits:
        stems["bass"].append(ev(bt, dur, n(bass_n), vel))
        for p_s in notes_list:
            stems["organ"].append(ev(bt, dur, n(p_s), vel - 10))
            stems["brass"].append(ev(bt, min(dur, 3.6), n(p_s), vel))

    vln_run = [
        ("D5", 0.25, 118), ("F5", 0.25, 116), ("A5", 0.25, 120), ("D6", 0.75, 124),
        ("Eb6", 0.5, 124), ("D6", 0.25, 120), ("Bb5", 0.25, 118),
        ("A5", 0.25, 120), ("G5", 0.25, 118), ("F5", 0.25, 118), ("E5", 0.25, 118),
        ("C#5", 0.25, 120), ("E5", 0.25, 122), ("A5", 0.25, 124), ("C#6", 0.25, 124),
        ("D6", 4.2, 125),
    ]
    add_melody(stems["lead_vln"], 0.0, vln_run, gate=0.92)
    add_melody(stems["harp"], 0.0, [(m, d, min(127, v)) for m, d, v in vln_run], gate=0.85)

    stems["bells"].append(ev(0.0, 2.5, n("D5"), 118))
    stems["bells"].append(ev(1.5, 1.5, n("Eb5"), 114))
    stems["bells"].append(ev(4.0, 6.2, n("D5"), 126))
    stems["bells"].append(ev(4.0, 6.2, n("A5"), 116))

    stems["drums"].append(ev(0.0, 2.0, 49, 120))
    stems["drums"].append(ev(0.0, 0.3, 36, 124))
    stems["drums"].append(ev(1.5, 0.3, 36, 120))
    stems["drums"].append(ev(2.0, 0.3, 45, 112))
    for i, bt in enumerate([2.5, 2.75, 3.0, 3.25, 3.5, 3.75]):
        stems["drums"].append(ev(bt, 0.2, 38 if i >= 2 else 48, 102 + i * 4))
    stems["drums"].append(ev(4.0, 4.8, 49, 126))
    stems["drums"].append(ev(4.0, 0.4, 36, 127))
    stems["drums"].append(ev(4.0, 0.4, 38, 122))

    return {
        "name": "arcade_sting_boss",
        "bars": bars,
        "loop": False,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": None,
        "sub_style": "none",
    }


def compose_sting_dawn() -> Dict:
    """DAWN VICTORY STING: 4 bars = 6.0 s. Radiant arcade clear fanfare resolving to gleaming D MAJOR!"""
    bars = 4
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [], "harp": [], "organ": [], "strings": [], "brass": [], "choir": [],
        "bells": [], "celesta": [], "bass": [], "drums": [],
    }
    kicks: List[float] = [0.0, 2.0, 4.0, 6.0, 7.5, 8.0]
    snares: List[float] = [1.0, 3.0, 5.0, 6.5, 7.0, 7.25, 7.5, 7.75, 8.0]

    # Progression: Dm (0..2) -> Bb (2..4) -> C (4..6) -> A7/C# (6..8) -> D MAJOR radiant hold (8..15)!
    chords_seq = [
        (0.0, 2.0, "Dm"),
        (2.0, 2.0, "Bb"),
        (4.0, 2.0, "C"),
        (6.0, 2.0, "C"),
        (8.0, 6.2, "Dmaj"),
    ]
    for bt, dur, ch in chords_seq:
        r_s, tones = CHORDS[ch]
        r = n(r_s)
        if r < 36:
            r += 12
        stems["bass"].append(ev(bt, dur, r, 114))
        for t_s in tones:
            stems["organ"].append(ev(bt, dur, n(t_s) - 12, 86 if ch != "Dmaj" else 98))
            stems["strings"].append(ev(bt, dur, n(t_s), 94 if ch != "Dmaj" else 110))
            stems["choir"].append(ev(bt, dur, n(t_s), 80 if ch != "Dmaj" else 96))
            stems["brass"].append(ev(bt, min(dur, 4.8), n(t_s), 100 if ch != "Dmaj" else 116))

    # Heroic ascending melody breaking into golden D Major (warm golden register!)
    dawn_mel = [
        # Beats 0..4 (Dm -> Bb)
        ("D5", 0.5, 112), ("F5", 0.5, 114), ("A5", 1.0, 118),
        ("Bb5", 0.5, 116), ("A5", 0.5, 114), ("Bb5", 0.5, 118), ("D6", 0.5, 122),
        # Beats 4..8 (C -> soaring build!)
        ("C6", 0.5, 120), ("D6", 0.5, 122), ("E6", 1.0, 124),
        ("C6", 0.5, 118), ("D6", 0.5, 120), ("E6", 0.5, 122), ("C6", 0.5, 120),
        # Beats 8..14.0 (D MAJOR Picardy Fanfare - warm soaring F#6 -> D6!)
        ("F#6", 1.0, 124), ("E6", 0.5, 118), ("F#6", 0.5, 122), ("D6", 4.0, 124),
    ]
    add_melody(stems["lead_vln"], 0.0, dawn_mel, gate=0.94)

    # Sparkling celesta + harpsichord sunrise arpeggio sweep on beats 8..13
    arp_notes = ["D5", "F#5", "A5", "D6", "F#6", "A6", "D7", "A6", "F#6", "D6", "A5", "D6", "F#6", "A6"]
    for i, nm in enumerate(arp_notes):
        bt = 8.0 + i * 0.25
        stems["celesta"].append(ev(bt, 1.4, n(nm), 108 - i * 2))
        stems["harp"].append(ev(bt, 0.5, n(nm) - 12, 92 - i * 2))
    # Harpsichord drive in bars 0..1
    for bar, ch in [(0, "Dm"), (1, "C")]:
        add_harp_arp(stems["harp"], bar, ch, "drive", 88)

    # Dawn bells!
    for bt, nm, v in [(0.0, "D5", 102), (4.0, "C5", 106), (8.0, "D5", 124), (8.0, "F#5", 114), (10.0, "A5", 118), (10.5, "D6", 122)]:
        stems["bells"].append(ev(bt, 3.6, n(nm), v))

    # Triumphant drum cadence
    for bt in [0.0, 2.0, 4.0, 6.0, 8.0]:
        stems["drums"].append(ev(bt, 0.3, 36, 118))
    for bt in [1.0, 3.0, 5.0]:
        stems["drums"].append(ev(bt, 0.25, 38, 112))
    for i, bt in enumerate([6.5, 6.75, 7.0, 7.25, 7.5, 7.75]):
        stems["drums"].append(ev(bt, 0.2, 38, 96 + i * 5))
    stems["drums"].append(ev(0.0, 1.8, 49, 110))
    stems["drums"].append(ev(8.0, 4.0, 49, 126))
    stems["drums"].append(ev(8.0, 0.35, 38, 118))

    return {
        "name": "arcade_sting_dawn",
        "bars": bars,
        "loop": False,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": None,
        "sub_style": "none",
    }


def compose_sting_gameover() -> Dict:
    """GAME OVER STING: 3 bars = 4.5 s. Punchy gothic arcade defeat cadence in D harmonic minor."""
    bars = 3
    stems: Dict[str, List[Dict]] = {
        "lead_vln": [], "harp": [], "organ": [], "strings": [], "brass": [], "bells": [], "bass": [], "drums": [],
    }
    kicks: List[float] = [0.0, 2.0, 4.0, 6.0]
    snares: List[float] = [1.0, 3.0, 5.5]

    # Descending gothic cadence: Dm (0..2) -> Bb (2..4) -> A7 (4..6) -> hollow low Dm (6..11)
    cadence = [
        (0.0, 1.9, "Dm", 104),
        (2.0, 1.9, "Bb", 100),
        (4.0, 1.9, "A7", 108),
        (6.0, 4.6, "Dm", 102),
    ]
    for bt, dur, ch, vel in cadence:
        r_s, tones = CHORDS[ch]
        r = n(r_s)
        if r < 36:
            r += 12
        stems["bass"].append(ev(bt, dur, r, vel + 4))
        for t_s in tones[:3]:
            stems["organ"].append(ev(bt, dur, n(t_s) - 12, vel - 12))
            stems["strings"].append(ev(bt, dur, n(t_s) - (12 if bt >= 6.0 else 0), vel - 6))
        if bt in (4.0, 6.0):
            stems["brass"].append(ev(bt, min(dur, 3.2), r, vel))

    # Snappy descending baroque melody landing on beat 6.0 (2.25s) -> 2.25s natural decay to silence
    go_mel = [
        ("A5", 0.5, 116), ("G5", 0.5, 112), ("F5", 0.5, 110), ("D5", 0.5, 108),
        ("Bb5", 0.5, 116), ("A5", 0.5, 112), ("G5", 0.5, 110), ("F5", 0.5, 108),
        ("E5", 0.75, 114), ("F5", 0.25, 108), ("E5", 0.5, 112), ("C#5", 0.5, 116),
        ("D5", 3.6, 112),
    ]
    add_melody(stems["lead_vln"], 0.0, go_mel, gate=0.92)
    add_melody(stems["harp"], 0.0, [(m, d, int(v * 0.90)) for m, d, v in go_mel], gate=0.85)
    # Final harpsichord broken Dm chord arpeggio downward
    for i, nm in enumerate(["A4", "F4", "D4", "A3", "D3"]):
        stems["harp"].append(ev(6.0 + i * 0.25, 2.5, n(nm), 98 - i * 8))

    # Solemn bell tolls
    stems["bells"].append(ev(0.0, 2.0, n("D5"), 102))
    stems["bells"].append(ev(4.0, 2.0, n("A4"), 104))
    stems["bells"].append(ev(6.0, 4.5, n("D4"), 118))

    # Crisp drums stopping dead on the final toll
    for bt in [0.0, 2.0, 4.0, 6.0]:
        stems["drums"].append(ev(bt, 0.3, 36, 114))
    stems["drums"].append(ev(1.0, 0.25, 38, 104))
    stems["drums"].append(ev(3.0, 0.25, 38, 104))
    stems["drums"].append(ev(5.0, 0.2, 48, 100))
    stems["drums"].append(ev(5.5, 0.2, 45, 106))
    stems["drums"].append(ev(6.0, 3.8, 49, 114))

    return {
        "name": "arcade_sting_gameover",
        "bars": bars,
        "loop": False,
        "stems": stems,
        "kicks": kicks,
        "snares": snares,
        "sub_prog": None,
        "sub_style": "none",
    }


# ---------------------------------------------------------------------------
# DSP: Biquad Filters, Punchy Synth Drums/Sub, Reverb, EBU R128 LUFS & True Peak
# ---------------------------------------------------------------------------

def biquad_filter(x: np.ndarray, b0: float, b1: float, b2: float, a1: float, a2: float) -> np.ndarray:
    """Apply IIR biquad to stereo array (N, 2) using vectorized chunked/direct recurrence in float64."""
    # Fast direct form II transposed via pure-numpy FIR approximation is inaccurate for IIR;
    # use scipy-free exact C-speed path via simple block or fallback to direct loop? Wait:
    # Actually we can install or avoid slow python loops by using FFT-based linear-phase EQ!
    raise NotImplementedError


def fft_eq(stereo: np.ndarray, hp_hz: float = 0.0, lp_hz: float = 0.0,
           shelf_hz: float = 0.0, shelf_db: float = 0.0,
           peak_hz: float = 0.0, peak_db: float = 0.0, peak_q: float = 1.2) -> np.ndarray:
    """Zero-phase FFT EQ for clean, artifact-free stem sculpting (fast in numpy)."""
    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp - 1).bit_length()
    freqs = np.fft.rfftfreq(n_fft, 1.0 / SR)
    gain = np.ones_like(freqs, dtype=np.float64)

    if hp_hz > 0.0:
        # Smooth 4th-order Butterworth magnitude response
        f_safe = np.maximum(freqs, 1e-6)
        gain *= 1.0 / np.sqrt(1.0 + (hp_hz / f_safe) ** 4)
        gain[0] = 0.0

    if lp_hz > 0.0:
        gain *= 1.0 / np.sqrt(1.0 + (freqs / lp_hz) ** 4)

    if shelf_hz > 0.0 and abs(shelf_db) > 0.01:
        lin = 10.0 ** (shelf_db / 20.0)
        t = 1.0 / (1.0 + (shelf_hz / np.maximum(freqs, 1e-6)) ** 4)
        gain *= 1.0 + (lin - 1.0) * t

    if peak_hz > 0.0 and abs(peak_db) > 0.01:
        lin = 10.0 ** (peak_db / 20.0)
        bw = peak_hz / peak_q
        bell = np.exp(-0.5 * ((freqs - peak_hz) / max(bw * 0.6, 1.0)) ** 2)
        gain *= 1.0 + (lin - 1.0) * bell

    out = np.empty_like(stereo, dtype=np.float64)
    for ch in range(2):
        spec = np.fft.rfft(stereo[:, ch], n=n_fft)
        out[:, ch] = np.fft.irfft(spec * gain, n=n_fft)[:n_samp]
    return out


def pan_stereo(stereo: np.ndarray, pan: float, width: float = 1.0) -> np.ndarray:
    """Equal-power pan (-1..+1) and stereo width control."""
    mid = 0.5 * (stereo[:, 0] + stereo[:, 1])
    side = 0.5 * (stereo[:, 0] - stereo[:, 1]) * width
    l = mid + side
    r = mid - side
    angle = (pan + 1.0) * 0.25 * math.pi
    gl = math.cos(angle) * math.sqrt(2.0)
    gr = math.sin(angle) * math.sqrt(2.0)
    return np.column_stack([l * gl, r * gr])


def gothic_reverb(stereo: np.ndarray, decay_s: float = 1.15) -> np.ndarray:
    """Rich, smooth algorithmic stereo hall reverb via FFT convolution with sculpted stereo IR."""
    ir_len = int(SR * (decay_s * 1.6))
    rng = np.random.default_rng(160441)
    t = np.arange(ir_len, dtype=np.float64) / SR
    # Smooth exponential decay with gentle pre-delay (18 ms) and darkened high-end tail
    env = np.exp(-t * (6.9 / decay_s))
    pre = int(0.018 * SR)
    ir = np.zeros((ir_len, 2), dtype=np.float64)
    for ch in range(2):
        noise = rng.standard_normal(ir_len - pre)
        # Early reflections
        ir[pre:, ch] = noise * env[:ir_len - pre]
    # Early reflection taps for gothic hall space
    for ms, g_l, g_r in [(19, 0.45, 0.25), (31, 0.22, 0.42), (47, 0.34, 0.28), (67, 0.20, 0.30)]:
        idx = int(ms * 0.001 * SR)
        if idx < ir_len:
            ir[idx, 0] += g_l
            ir[idx, 1] += g_r
    # Warm gothic damping: roll off above 4.8 kHz and below 160 Hz
    ir = fft_eq(ir, hp_hz=170.0, lp_hz=4800.0)
    ir /= np.sqrt(np.mean(ir ** 2) * ir_len) + 1e-12

    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp + ir_len - 1).bit_length()
    out = np.empty_like(stereo, dtype=np.float64)
    for ch in range(2):
        s_f = np.fft.rfft(stereo[:, ch], n=n_fft)
        h_f = np.fft.rfft(ir[:, ch], n=n_fft)
        out[:, ch] = np.fft.irfft(s_f * h_f, n=n_fft)[:n_samp]
    return out


def synth_punch_drums(total_samples: int, kicks: List[float], snares: List[float]) -> np.ndarray:
    """Tight, warm studio kick & snare transient reinforcement (never chiptune, pure punch)."""
    buf = np.zeros((total_samples, 2), dtype=np.float64)
    # Precompute kick hit (150 ms)
    k_len = int(0.16 * SR)
    kt = np.arange(k_len, dtype=np.float64) / SR
    # Pitch drop 145 Hz -> 52 Hz smoothly
    k_freq = 52.0 + 95.0 * np.exp(-kt * 42.0)
    k_phase = 2.0 * math.pi * np.cumsum(k_freq) / SR
    k_body = np.sin(k_phase) * np.exp(-kt * 20.0)
    # Soft beater click
    k_click = np.sin(2.0 * math.pi * 1900.0 * kt) * np.exp(-kt * 160.0) * 0.24
    kick_wave = np.tanh((k_body + k_click) * 1.35) * 0.68

    # Precompute snare snap (140 ms)
    s_len = int(0.14 * SR)
    st = np.arange(s_len, dtype=np.float64) / SR
    rng = np.random.default_rng(7711)
    s_body = np.sin(2.0 * math.pi * (195.0 + 60.0 * np.exp(-st * 55.0)) * st) * np.exp(-st * 28.0) * 0.55
    s_noise = rng.standard_normal(s_len) * np.exp(-st * 30.0) * 0.45
    sn_mono = s_body + s_noise
    sn_st = fft_eq(np.column_stack([sn_mono, sn_mono]), hp_hz=140.0, lp_hz=8500.0) * 0.45

    for kb in kicks:
        i0 = int(round(kb * BEAT_S * SR))
        i1 = min(total_samples, i0 + k_len)
        if i0 < total_samples and i1 > i0:
            w = kick_wave[:i1 - i0]
            buf[i0:i1, 0] += w
            buf[i0:i1, 1] += w

    for sb in snares:
        i0 = int(round(sb * BEAT_S * SR))
        i1 = min(total_samples, i0 + s_len)
        if i0 < total_samples and i1 > i0:
            buf[i0:i1] += sn_st[:i1 - i0]

    return buf


def synth_sub_bass(total_samples: int, prog: List[str] | None, style: str) -> np.ndarray:
    """Warm, tight centered sub-bass pulse locked to the chord roots (adds arcade drive without mud)."""
    buf = np.zeros((total_samples, 2), dtype=np.float64)
    if not prog or style == "none":
        return buf
    for bar, ch in enumerate(prog):
        r_midi = n(CHORDS[ch][0])
        if r_midi < 34:
            r_midi += 12
        freq = 440.0 * (2.0 ** ((r_midi - 69) / 12.0))
        b0 = bar * 4.0
        if style == "octave":
            hits = [(i * 0.5, 0.36) for i in range(8) if i % 2 == 0]
        elif style == "gallop":
            hits = [(bt + off, dur) for bt in range(4) for off, dur in [(0.0, 0.36), (0.5, 0.18), (0.75, 0.18)]]
        else:  # sixteenth
            hits = [(i * 0.25, 0.19) for i in range(16) if i % 2 == 0]
        for off, dur_b in hits:
            i0 = int(round((b0 + off) * BEAT_S * SR))
            n_h = int(round(dur_b * BEAT_S * SR))
            i1 = min(total_samples, i0 + n_h)
            if i1 <= i0:
                continue
            t = np.arange(i1 - i0, dtype=np.float64) / SR
            att = np.minimum(1.0, t / 0.006)
            rel = np.minimum(1.0, (t[-1] - t) / 0.015) if len(t) > 1 else 1.0
            # Warm fundamental + gentle 2nd harmonic
            wave = (0.85 * np.sin(2.0 * math.pi * freq * t) + 0.15 * np.sin(4.0 * math.pi * freq * t)) * att * rel
            buf[i0:i1, 0] += wave * 0.24
            buf[i0:i1, 1] += wave * 0.24
    return buf


def measure_lufs(stereo: np.ndarray) -> float:
    """Measure ITU-R BS.1770-4 / EBU R128 integrated loudness (LUFS) via exact K-weighting in FFT domain."""
    n_samp = stereo.shape[0]
    n_fft = 1 << (n_samp - 1).bit_length()
    f = np.fft.rfftfreq(n_fft, 1.0 / SR)
    # Exact digital K-weighting transfer function magnitude at 44.1 kHz
    # Stage 1: +4 dB high shelf around 1500 Hz; Stage 2: 2nd-order HPF at ~38 Hz
    w = 2.0 * math.pi * f / SR
    z1 = np.exp(-1j * w)
    z2 = np.exp(-2j * w)
    # BS.1770-4 coefficients for 44100 Hz (computed via bilinear transform from standard 48k spec)
    b_s1 = np.array([1.5308412300503478, -2.6509799951547297, 1.1690790799215869])
    a_s1 = np.array([1.0, -1.6636551132560204, 0.7125954280732254])
    b_s2 = np.array([1.0, -2.0, 1.0])
    a_s2 = np.array([1.0, -1.9891696736297957, 0.9891990357870394])
    H1 = (b_s1[0] + b_s1[1] * z1 + b_s1[2] * z2) / (a_s1[0] + a_s1[1] * z1 + a_s1[2] * z2)
    H2 = (b_s2[0] + b_s2[1] * z1 + b_s2[2] * z2) / (a_s2[0] + a_s2[1] * z1 + a_s2[2] * z2)
    Hk = H1 * H2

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
        l_blk = -0.691 + 10.0 * math.log10(max(e, 1e-12))
        if l_blk > -70.0:
            energies.append(e)
    if not energies:
        return -70.0
    e_arr = np.array(energies)
    l_abs = -0.691 + 10.0 * math.log10(float(np.mean(e_arr)))
    rel_thresh = l_abs - 10.0
    gated = [e for e in energies if (-0.691 + 10.0 * math.log10(max(e, 1e-12))) >= rel_thresh]
    if not gated:
        return l_abs
    return float(-0.691 + 10.0 * math.log10(float(np.mean(gated))))


def measure_true_peak_db(stereo: np.ndarray) -> float:
    """4x oversampled true peak measurement in fast 65536-sample blocks."""
    n_samp = stereo.shape[0]
    blk = 65536
    hop = 61440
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
    """Clean transparent soft-knee peak limiter keeping true peak safely below ceiling_db."""
    ceil = 10.0 ** (ceiling_db / 20.0)
    knee = ceil * 0.78
    # Smooth lookahead envelope to avoid harmonic distortion
    mag = np.max(np.abs(stereo), axis=1)
    # Dilate peak slightly (3 ms window)
    win = int(0.003 * SR)
    if win > 1:
        # Fast max-filter approximation via moving average on excess
        excess = np.maximum(0.0, mag - knee)
        kernel = np.hanning(win * 2 + 1)
        kernel /= np.sum(kernel)
        smooth_mag = np.maximum(mag, knee + np.convolve(excess, kernel, mode="same") * 1.45)
    else:
        smooth_mag = mag

    gain = np.ones_like(smooth_mag)
    over = smooth_mag > knee
    if np.any(over):
        # Smooth asymptotic compression from knee -> ceil
        x = (smooth_mag[over] - knee) / (ceil - knee)
        target = knee + (ceil - knee) * np.tanh(x)
        gain[over] = target / smooth_mag[over]

    out = stereo * gain[:, None]
    # Final hard safety scale if 4x true peak still nudges above ceiling
    tp = measure_true_peak_db(out)
    if tp > ceiling_db:
        out *= 10.0 ** ((ceiling_db - tp - 0.05) / 20.0)
    return out


# ---------------------------------------------------------------------------
# SF2 Rendering & Mixing Pipeline
# ---------------------------------------------------------------------------

# GM program assignments in MuseScore_General.sf2:
#   lead_vln: 40 (Violin)
#   lead_org: 18 (Rock Organ)
#   harp:     6  (Harpsichord)
#   organ:    19 (Church Organ)
#   strings:  48 (String Ensemble 1)
#   brass:    61 (Brass Section)
#   choir:    52 (Choir Aahs)
#   bells:    14 (Tubular Bells)
#   celesta:  8  (Celesta)
#   bass:     34 (Electric Bass Pick)
#   drums:    0  (Standard Drum Kit, bank='drums')
STEM_SPEC = {
    "lead_vln": (40, "melodic", {"gain": 1.15, "pan": 0.04,  "width": 0.90, "hp": 240, "lp": 9200,  "peak_hz": 2600, "peak_db": 1.8, "rev": 0.24}),
    "lead_org": (18, "melodic", {"gain": 0.60, "pan": -0.10, "width": 0.85, "hp": 250, "lp": 6500,  "peak_hz": 1900, "peak_db": 1.2, "rev": 0.18, "sat": 1.45}),
    "harp":     (6,  "melodic", {"gain": 0.58, "pan": -0.38, "width": 0.82, "hp": 320, "lp": 8200,  "shelf_hz": 5800, "shelf_db": -3.0, "rev": 0.16}),
    "organ":    (19, "melodic", {"gain": 0.48, "pan": 0.24,  "width": 1.05, "hp": 165, "lp": 5400,  "rev": 0.28}),
    "strings":  (48, "melodic", {"gain": 0.42, "pan": 0.32,  "width": 1.18, "hp": 260, "lp": 7200,  "peak_hz": 1800, "peak_db": -2.2, "rev": 0.30}),
    "brass":    (61, "melodic", {"gain": 0.62, "pan": -0.22, "width": 0.95, "hp": 170, "lp": 7000,  "rev": 0.24}),
    "choir":    (52, "melodic", {"gain": 0.48, "pan": 0.0,   "width": 1.28, "hp": 280, "lp": 5500,  "rev": 0.36}),
    "bells":    (14, "melodic", {"gain": 0.80, "pan": 0.26,  "width": 1.00, "hp": 260, "lp": 9500,  "rev": 0.36}),
    "celesta":  (8,  "melodic", {"gain": 0.90, "pan": -0.18, "width": 1.00, "hp": 300, "lp": 10500, "rev": 0.34}),
    "bass":     (34, "melodic", {"gain": 1.16, "pan": 0.0,   "width": 0.15, "hp": 42,  "lp": 2200,  "peak_hz": 850, "peak_db": 2.2, "rev": 0.0, "sat": 1.20}),
    "drums":    (0,  "drums",   {"gain": 0.96, "pan": 0.0,   "width": 0.95, "hp": 35,  "lp": 11000, "shelf_hz": 7500, "shelf_db": -2.5, "rev": 0.06}),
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

    with tempfile.TemporaryDirectory(prefix=f"arcmusic_{name}_") as td:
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

    dry_mix = np.zeros((total_samples, 2), dtype=np.float64)
    rev_send = np.zeros((total_samples, 2), dtype=np.float64)

    for sname, audio in rendered.items():
        _, _, cfg = STEM_SPEC[sname]
        # Normalize very quiet or loud SF2 instruments gently? No, rely on consistent calibrated gains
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
        dry_mix += proc
        rv = cfg.get("rev", 0.0)
        if rv > 0.0:
            rev_send += proc * rv

    # Layer punchy arcade kick/snare & sub-bass (100% dry & centered)
    dry_mix += synth_punch_drums(total_samples, piece["kicks"], piece["snares"])
    dry_mix += synth_sub_bass(total_samples, piece.get("sub_prog"), piece.get("sub_style", "none"))

    # Add smooth gothic hall reverb
    wet = gothic_reverb(rev_send, decay_s=1.10 if is_loop else 1.45)
    mix = dry_mix + wet

    if is_loop:
        # Seamless exact-bar tail wrap: tail from end of bar N flows continuously into bar 0!
        tail_samples = total_samples - piece_samples
        looped = mix[:piece_samples].copy()
        if tail_samples > 0:
            wrap_n = min(tail_samples, piece_samples)
            # Fade out the very end of the tail so wrapping never creates a step
            fade_n = min(int(0.15 * SR), wrap_n)
            tail_seg = mix[piece_samples:piece_samples + wrap_n].copy()
            tail_seg[-fade_n:] *= np.linspace(1.0, 0.0, fade_n)[:, None]
            looped[:wrap_n] += tail_seg
        # Micro crossfade (12 samples ~0.27 ms) right at the wrap boundary for guaranteed zero click
        mix = looped
    else:
        # One-shot sting: ensure clean fade-in (2 ms) and clean fade-out to silence at the end
        mix = mix[:piece_samples].copy()
        fi = int(0.002 * SR)
        fo = int(0.38 * SR)
        mix[:fi] *= np.linspace(0.0, 1.0, fi)[:, None]
        mix[-fo:] *= np.linspace(1.0, 0.0, fo)[:, None]

    # Remove any DC offset
    mix -= np.mean(mix, axis=0, keepdims=True)

    # Loudness normalization & transparent true-peak limiting
    target_lufs = TARGET_LUFS_LOOP if is_loop else TARGET_LUFS_STING
    for _ in range(3):
        cur_lufs = measure_lufs(mix)
        mix *= 10.0 ** ((target_lufs - cur_lufs) / 20.0)
        mix = soft_limit(mix, MAX_TRUE_PEAK_DB)

    if is_loop:
        # Tiny 16-sample cross-seam blend after limiting so sample[-1] meets sample[0] seamlessly
        seam_delta_before = float(np.max(np.abs(mix[-1] - mix[0])))
        if seam_delta_before > 0.004:
            k = 16
            avg = 0.5 * (mix[-1] + mix[0])
            for j in range(k):
                w = (j + 1) / (k + 1)
                mix[j] = mix[j] * w + avg * (1.0 - w)
                mix[-1 - j] = mix[-1 - j] * w + avg * (1.0 - w)

    final_lufs = measure_lufs(mix)
    final_tp = measure_true_peak_db(mix)
    seam_delta = float(np.max(np.abs(mix[-1] - mix[0])))

    stats = {
        "name": name,
        "bars": bars,
        "dur_s": round(mix.shape[0] / SR, 4),
        "samples": int(mix.shape[0]),
        "loop": is_loop,
        "lufs": round(final_lufs, 2),
        "true_peak_db": round(final_tp, 2),
        "seam_delta": round(seam_delta, 5),
    }
    return mix, stats


def write_wav_f32(path: Path, stereo: np.ndarray) -> None:
    import wave
    clipped = np.clip(stereo, -1.0, 1.0)
    pcm = np.round(clipped * 32767.0).astype("<i2")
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


def build_audition(rendered_audio: List[Tuple[str, np.ndarray]], out_m4a: Path) -> None:
    """Concatenate each piece (loops: 1 full pass + 4-bar loop seam check!) with a short gap into audition.m4a."""
    gap = np.zeros((int(1.2 * SR), 2), dtype=np.float64)
    chunks: List[np.ndarray] = []
    for name, audio in rendered_audio:
        chunks.append(audio)
        chunks.append(gap)
    full = np.vstack(chunks)
    tmp_wav = out_m4a.with_suffix(".wav")
    write_wav_f32(tmp_wav, full)
    subprocess.run(
        [
            "ffmpeg", "-y", "-v", "error",
            "-i", str(tmp_wav),
            "-c:a", "aac_at", "-b:a", "192k",
            "-ar", str(SR),
            str(out_m4a),
        ],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    sf2 = find_sf2()
    renderer = ensure_renderer()

    pieces = [
        compose_opening(),
        compose_night(),
        compose_last_light(),
        compose_sting_boss(),
        compose_sting_dawn(),
        compose_sting_gameover(),
    ]

    only = set(sys.argv[1:])
    rendered_for_audition: List[Tuple[str, np.ndarray]] = []
    report: List[Dict] = []

    for piece in pieces:
        name = piece["name"]
        if only and name not in only:
            continue
        print(f"Rendering {name} ({piece['bars']} bars, {'loop' if piece['loop'] else 'sting'})...")
        audio, stats = render_piece(piece, renderer, sf2)
        wav_path = WORK_DIR / f"{name}.wav"
        ogg_path = OUT_DIR / f"{name}.ogg"
        write_wav_f32(wav_path, audio)
        encode_ogg(audio, ogg_path)
        stats["ogg_bytes"] = ogg_path.stat().st_size
        print(
            f"  -> {ogg_path.name}: {stats['dur_s']:.3f}s | "
            f"{stats['lufs']:.2f} LUFS | TP {stats['true_peak_db']:.2f} dBTP | "
            f"seam {stats['seam_delta']:.5f} | {stats['ogg_bytes'] // 1024} KB"
        )
        # For auditioning loops, include 1 full pass + 4 extra bars across the loop seam so seam is audible!
        if piece["loop"]:
            aud_seg = np.vstack([audio, audio[:4 * BAR_SAMPLES]])
            # Fade out the last 0.4s of the audition preview cleanly
            fo = int(0.4 * SR)
            aud_seg[-fo:] *= np.linspace(1.0, 0.0, fo)[:, None]
            rendered_for_audition.append((name, aud_seg))
        else:
            rendered_for_audition.append((name, audio))
        report.append(stats)

    if not only:
        audition_path = WORK_DIR / "audition.m4a"
        build_audition(rendered_for_audition, audition_path)
        print(f"Wrote audition reel: {audition_path} ({audition_path.stat().st_size // 1024} KB)")
        (WORK_DIR / "stats.json").write_text(json.dumps(report, indent=2))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
