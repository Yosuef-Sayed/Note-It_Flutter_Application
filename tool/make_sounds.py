"""Synthesizes Note It!'s original alarm tones (no third-party audio).

    python3 tool/make_sounds.py

Each tone is a loop of a few seconds. They stay uncompressed on purpose:
encoders pad the start and end, which is heard as a stutter at every repeat.
"""
import math, struct, wave, sys, pathlib

RATE = 24000

def env(t, a, d):  # attack / exponential decay
    return min(1.0, t / a) * math.exp(-t / d) if t >= 0 else 0.0

def bell(f, t, d=0.9):
    # Inharmonic partials give a soft bell / marimba color.
    return env(t, 0.004, d) * (math.sin(2*math.pi*f*t) + 0.45*math.sin(2*math.pi*f*2.76*t)*math.exp(-t*3)
                               + 0.2*math.sin(2*math.pi*f*5.4*t)*math.exp(-t*6))

def render(name, length, notes, gain=0.32):
    n = int(RATE * length)
    out = [0.0] * n
    for start, f, dec in notes:
        s = int(start * RATE)
        for i in range(s, min(n, s + int(RATE * dec * 5))):
            out[i] += bell(f, (i - s) / RATE, dec)
    # Notes still ringing at the end fade out, so the seam has no click.
    tail = int(RATE * 0.05)
    for i in range(tail):
        out[n - 1 - i] *= i / tail
    peak = max(abs(x) for x in out) or 1
    frames = b''.join(struct.pack('<h', int(32767 * gain * x / peak)) for x in out)
    p = pathlib.Path('assets/sounds') / f'{name}.wav'
    with wave.open(str(p), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(frames)
    print(p)

C5, D5, E5, G5, A5, C6, E6, G6 = 523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1318.5, 1568.0
# Dawn: a rising pentatonic arpeggio, unhurried.
render('dawn', 4.0, [(0.0, C5, .7), (.35, E5, .7), (.7, G5, .7), (1.05, A5, .7), (1.4, C6, .9),
                     (2.2, G5, .6), (2.55, A5, .6), (2.9, C6, .6), (3.25, E6, .8)])
# Chime: two-note doorbell-like interval, spacious.
render('chime', 3.0, [(0.0, E6, 1.1), (0.45, C6, 1.4), (1.6, E6, 1.1), (2.05, C6, 1.2)])
# Pulse: classic urgent triple beep (pure tones).
render('pulse', 1.6, [(t, 1760.0, .05) for t in (0.0, 0.18, 0.36, 0.8, 0.98, 1.16)], gain=0.28)
# Bloom: gentle chord swell for light sleepers.
render('bloom', 5.0, [(0.0, C5, 1.6), (0.05, E5, 1.6), (0.1, G5, 1.6), (2.5, D5, 1.6), (2.55, G5, 1.6), (2.6, C6, 1.6)])
