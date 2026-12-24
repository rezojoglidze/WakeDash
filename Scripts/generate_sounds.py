#!/usr/bin/env python3
"""Composes the bundled alarm tones as 16-bit mono WAV files (no dependencies, no samples).

Usage: python3 Scripts/generate_sounds.py [name ...]

Every tone lasts 27 to 29.5 seconds. iOS replaces sounds of 30 seconds or more with its default, and developers
report that it plays a custom alarm sound only once, so a short one would leave a long silence.
"""
import math
import os
import random
import struct
import sys
import wave
from array import array

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "WakeDashApp", "Resources", "Sounds")

BELL = ((1, 1.0), (2, 0.35), (3, 0.15))
GLASS = ((1, 1.0), (2.01, 0.12))
BRONZE = ((1, 1.0), (2, 0.5), (2.76, 0.28), (5.4, 0.08))
KALIMBA = ((1, 1.0), (3, 0.09), (5.42, 0.10))
MUSIC_BOX = ((1, 1.0), (4.02, 0.16), (6.3, 0.05))


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def tone(freq, seconds, volume=0.6, decay=4.0, partials=BELL, bend=0.0):
    """A struck tone: partials with exponential decay, higher ones fading faster. `bend` lowers the pitch at the start."""
    total = sum(amp for _, amp in partials)
    n = int(RATE * seconds)
    out = array("d", bytes(8 * n))
    for mult, amp in partials:
        phase, fade = 0.0, decay * (0.7 + 0.3 * mult)
        for i in range(n):
            t = i / RATE
            phase += 2 * math.pi * freq * mult * (1 - bend * math.exp(-60 * t)) / RATE
            out[i] += amp / total * math.exp(-fade * t) * math.sin(phase)
    attack, release = int(RATE * 0.006), int(RATE * 0.02)
    for i in range(min(attack, n)):
        out[i] *= i / attack
    for i in range(min(release, n)):
        out[n - 1 - i] *= i / release
    for i in range(n):
        out[i] *= volume
    return out


def chirp(start, end, seconds, volume):
    n = int(RATE * seconds)
    out, phase = array("d", bytes(8 * n)), 0.0
    for i in range(n):
        x = i / n
        phase += 2 * math.pi * (start + (end - start) * x + 90 * math.sin(2 * math.pi * 28 * i / RATE)) / RATE
        out[i] = volume * math.sin(math.pi * x) ** 1.5 * math.sin(phase)
    return out


class Track:
    def __init__(self, seconds):
        self.samples = array("d", bytes(8 * int(RATE * seconds)))

    def add(self, samples, at):
        start = int(RATE * at)
        for i, value in enumerate(samples):
            if start + i >= len(self.samples):
                break
            self.samples[start + i] += value

    def echo(self, delay, amount):
        offset = int(RATE * delay)
        for i in range(offset, len(self.samples)):
            self.samples[i] += amount * self.samples[i - offset]

    def swell(self, start, seconds):
        """Fades in from `start` to full volume."""
        n = int(RATE * seconds)
        for i in range(min(n, len(self.samples))):
            self.samples[i] *= start + (1 - start) * i / n

    def write(self, name, level=0.89):
        s = self.samples
        tail = int(RATE * 0.25)
        for i in range(tail):
            s[len(s) - 1 - i] *= i / tail
        scale = level / max(max(s), -min(s))
        path = os.path.join(OUT, f"{name}.wav")
        with wave.open(path, "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes(struct.pack(f"<{len(s)}h", *(int(v * scale * 32767) for v in s)))
        print(f"{name}: {len(s) / RATE:.1f}s")


def sunrise():
    """A pentatonic arpeggio that climbs, each time a little busier."""
    track, start = Track(28.5), 0.0
    for gap in (0.62, 0.54, 0.46, 0.38, 0.38, 0.32):
        for i, note in enumerate((67, 69, 72, 74, 76, 79, 81, 84)):
            track.add(tone(hz(note), 1.8, 0.55, 3.0), start + i * gap)
        start += 8 * gap + 1.0
    track.swell(0.45, 14)
    return track


def dewdrop():
    """Single drops that slowly gather into a pattern."""
    track, rng, at = Track(28.5), random.Random(7), 0.0
    scale = (76, 79, 81, 83, 86, 88, 91)
    while at < 27.5:
        note = rng.choice(scale)
        track.add(tone(hz(note), 0.9, 0.5, 6.0, GLASS, bend=0.10), at)
        if at > 12 and rng.random() < 0.35:
            track.add(tone(hz(note - 12), 1.2, 0.35, 4.0, GLASS), at)
        at += max(0.95 - at * 0.027, 0.26)
    track.echo(0.31, 0.34)
    track.swell(0.5, 16)
    return track


def harbor():
    """Slow bronze bells calling and answering across water."""
    track, at = Track(29), 0.0
    calls = ((64, 71), (62, 69), (60, 67), (62, 71))
    step = 0
    while at < 26:
        low, high = calls[step % 4]
        track.add(tone(hz(low), 3.6, 0.7, 1.3, BRONZE), at)
        track.add(tone(hz(high), 2.8, 0.45, 1.7, BRONZE), at + 0.85)
        if step >= 4:
            track.add(tone(hz(high + 5), 2.2, 0.35, 2.0, BRONZE), at + 1.35)
        at += 2.6 if step < 4 else 2.0
        step += 1
    track.echo(0.47, 0.25)
    return track


def songbird():
    """Short phrases of birdsong over a quiet, warm chord."""
    track, rng, at = Track(28.5), random.Random(21), 0.6
    for bar in range(8):
        for note in (60, 64, 67, 71 if bar % 2 else 72):
            track.add(tone(hz(note), 3.6, 0.13, 0.9, GLASS), bar * 3.5)
    while at < 27.4:
        base = rng.uniform(2300, 3000)
        for i in range(rng.randint(3, 6)):
            rise = rng.choice((1.28, 1.42, 0.78))
            track.add(chirp(base, base * rise, rng.uniform(0.07, 0.14), 0.34), at + i * 0.15)
        at += 0.95 + rng.uniform(0.15, max(1.1 - at * 0.035, 0.2))
    track.echo(0.19, 0.22)
    track.swell(0.6, 10)
    return track


def lantern():
    """A plucked melody that turns around itself."""
    track, beat = Track(28.8), 0.3
    melody = (72, 0, 76, 79, 0, 76, 81, 79, 0, 74, 77, 0, 81, 79, 76, 0,
              72, 0, 76, 79, 0, 84, 83, 79, 0, 77, 76, 0, 74, 71, 72, 0)
    bass = (48, 53, 50, 55, 48, 57, 53, 55)
    for loop in range(3):
        for i, note in enumerate(melody):
            at = (loop * 32 + i) * beat
            if note:
                track.add(tone(hz(note), 1.3, 0.55, 3.6, KALIMBA), at)
                if loop == 2:
                    track.add(tone(hz(note - 12), 1.0, 0.22, 4.0, KALIMBA), at)
            if i % 4 == 0:
                track.add(tone(hz(bass[i // 4] + 12), 1.6, 0.4, 2.6, KALIMBA), at)
    track.echo(0.45, 0.2)
    return track


def carousel():
    """A music-box waltz."""
    track, beat = Track(28.8), 0.29
    melody = (84, 88, 91, 93, 91, 88, 86, 89, 93, 91, 0, 0, 83, 86, 89, 91, 89, 86, 84, 88, 91, 96, 0, 0)
    chords = ((72, 76, 79), (74, 77, 81), (71, 74, 79), (72, 76, 79))
    for step in range(99):
        at = step * beat
        note = melody[step % 24]
        if note:
            track.add(tone(hz(note), 1.4, 0.5, 3.4, MUSIC_BOX), at)
        chord = chords[(step // 6) % 4]
        track.add(tone(hz(chord[step % 3]), 1.1, 0.28 if step % 3 else 0.42, 4.0, MUSIC_BOX), at)
    track.echo(0.29, 0.16)
    return track


def pulse():
    """Steady double beeps with short rests."""
    track, at = Track(28.0), 0.0
    beep = tone(880.0, 0.16, 0.65, 6.0, ((1, 1.0), (2, 0.2)))
    while at < 27.5:
        track.add(beep, at)
        track.add(beep, at + 0.26)
        at += 1.22
    return track


def classic():
    """A two-tone mechanical bell, ringing and resting."""
    track, at = Track(28.0), 0.0
    strikes = [tone(f, 0.5, 0.6, 5.0, ((1, 1.0), (2.76, 0.4), (5.4, 0.2))) for f in (1318.5, 1046.5)]
    while at < 27:
        for i in range(6):
            track.add(strikes[i % 2], at + i * 0.14)
        at += 1.8
    return track


def beacon():
    """An urgent two-tone signal that shortens its pauses."""
    track, at, square = Track(28.0), 0.0, ((1, 1.0), (3, 0.30), (5, 0.12))
    low, high = (tone(f, 0.24, 0.7, 1.2, square) for f in (740.0, 988.0))
    while at < 27:
        for i in range(4):
            track.add(high if i % 2 else low, at + i * 0.25)
        at += 1.0 + max(0.7 - at * 0.03, 0.12)
    return track


SOUNDS = (sunrise, dewdrop, harbor, songbird, lantern, carousel, pulse, classic, beacon)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wanted = sys.argv[1:]
    for compose in SOUNDS:
        if not wanted or compose.__name__ in wanted:
            # Its rich overtones make it sound twice as loud as the others at the same peak.
            compose().write(compose.__name__, 0.6 if compose is beacon else 0.89)
