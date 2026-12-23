#!/usr/bin/env python3
"""Generates the three bundled alarm tones as 16-bit mono WAV files (no dependencies).

Usage: python3 Scripts/generate_sounds.py
Output: WakeDashApp/Resources/Sounds/{sunrise,pulse,classic}.wav
"""
import math
import os
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "WakeDashApp", "Resources", "Sounds")


def tone(freq, seconds, volume=0.6, decay=4.0, harmonics=((1, 1.0), (2, 0.35), (3, 0.15))):
    """A bell-like tone: a few harmonics with exponential decay and a short attack."""
    n = int(RATE * seconds)
    samples = []
    for i in range(n):
        t = i / RATE
        envelope = math.exp(-decay * t) * min(1.0, t / 0.01)
        value = sum(amp * math.sin(2 * math.pi * freq * mult * t) for mult, amp in harmonics)
        samples.append(volume * envelope * value / sum(a for _, a in harmonics))
    return samples


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def mix(*parts):
    """Concatenate sample lists."""
    out = []
    for part in parts:
        out.extend(part)
    return out


def overlay(base, extra, offset_seconds):
    start = int(RATE * offset_seconds)
    need = start + len(extra)
    if len(base) < need:
        base.extend([0.0] * (need - len(base)))
    for i, s in enumerate(extra):
        base[start + i] += s


def write(name, samples):
    peak = max(abs(s) for s in samples) or 1.0
    scale = 0.9 / peak if peak > 0.9 else 1.0
    path = os.path.join(OUT, f"{name}.wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))
    print(f"wrote {path} ({len(samples) / RATE:.1f}s)")


def sunrise():
    """Rising pentatonic arpeggio that gets a little busier, then a rest. ~14 s."""
    notes = [392.00, 440.00, 523.25, 587.33, 659.25, 783.99, 880.00, 1046.50]  # G4 .. C6
    out = []
    for cycle in range(2):
        gap = 0.55 - 0.1 * cycle
        buf = []
        for i, f in enumerate(notes):
            overlay(buf, tone(f, 1.6, volume=0.55, decay=3.0), i * gap)
        out += buf
        out += silence(1.2)
    return out


def pulse():
    """Steady double-beeps with short rests. ~10 s."""
    out = []
    for _ in range(8):
        for _ in range(2):
            out += tone(880.0, 0.16, volume=0.65, decay=6.0, harmonics=((1, 1.0), (2, 0.2)))
            out += silence(0.1)
        out += silence(0.7)
    return out


def classic():
    """Two-tone bell ring, repeated. ~10 s."""
    out = []
    for _ in range(6):
        buf = []
        for i in range(6):
            overlay(buf, tone(1318.5 if i % 2 == 0 else 1046.5, 0.5, volume=0.6, decay=5.0,
                              harmonics=((1, 1.0), (2.76, 0.4), (5.4, 0.2))), i * 0.14)
        out += buf
        out += silence(0.6)
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("sunrise", sunrise())
    write("pulse", pulse())
    write("classic", classic())
