"""Synthesizes Nauta's original sounds (no third-party audio).

    python3 tool/make_sounds.py

Alarm tones are loops of a few seconds. They stay uncompressed on purpose:
encoders pad the start and end, which is heard as a stutter at every repeat.

Notification sounds (notify_*) play once and are short. Android plays them
from res/raw and only by its own rules, so they are written there as well.
"""
import math, random, struct, wave, pathlib

RATE = 24000

def env(t, a, d):  # attack / exponential decay
    return min(1.0, t / a) * math.exp(-t / d) if t >= 0 else 0.0

def bell(f, t, d=0.9):
    # Inharmonic partials give a soft bell / marimba color.
    return env(t, 0.004, d) * (math.sin(2*math.pi*f*t) + 0.45*math.sin(2*math.pi*f*2.76*t)*math.exp(-t*3)
                               + 0.2*math.sin(2*math.pi*f*5.4*t)*math.exp(-t*6))

def pluck(f, t, d):
    # A plucked string: every harmonic, the higher ones gone sooner.
    return env(t, 0.003, d) * sum(math.sin(2*math.pi*f*k*t) * math.exp(-t*k*2.2) / k for k in range(1, 9))

def reed(f, t, d):
    # Breath: slow attack, a little vibrato, mostly odd harmonics.
    v = 2*math.pi*f*t + 0.25*math.sin(2*math.pi*5.2*t)
    return env(t, 0.06, d) * (math.sin(v) + 0.28*math.sin(3*v) + 0.09*math.sin(5*v))

def drop(f, t, d):
    # Pitch slides up as the bubble closes.
    return env(t, 0.002, d) * math.sin(2*math.pi*(f*t + f*1.6*t*t))

def wood(f, t, d):
    return env(t, 0.001, d) * (math.sin(2*math.pi*f*t) + 0.5*math.sin(2*math.pi*f*2.4*t)*math.exp(-t*40))

_noise = random.Random(7)
def paper(f, t, d):
    # A page turning: a soft swell of noise.
    return math.sin(math.pi*min(1, t/d))**2 * _noise.uniform(-1, 1) * 0.35 if t < d else 0.0

RAW = pathlib.Path('android/app/src/main/res/raw')

def render(name, length, notes, gain=0.32, voice=bell):
    n = int(RATE * length)
    out = [0.0] * n
    for start, f, dec, *own in notes:
        s = int(start * RATE)
        play = own[0] if own else voice
        for i in range(s, min(n, s + int(RATE * dec * 5))):
            out[i] += play(f, (i - s) / RATE, dec)
    # Notes still ringing at the end fade out, so the seam has no click.
    tail = int(RATE * 0.05)
    for i in range(tail):
        out[n - 1 - i] *= i / tail
    peak = max(abs(x) for x in out) or 1
    frames = b''.join(struct.pack('<h', int(32767 * gain * x / peak)) for x in out)
    for folder in ['assets/sounds'] + ([RAW] if name.startswith('notify_') else []):
        p = pathlib.Path(folder) / f'{name}.wav'
        p.parent.mkdir(parents=True, exist_ok=True)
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
# Oasis: plucked strings in Hijaz (D, E flat, F sharp, G, A), calling twice.
D4, Eb4, Fs4, G4, A4, D5_ = 293.66, 311.13, 369.99, 392.0, 440.0, 587.33
render('oasis', 4.4, [(0.0, D4, .7), (.28, A4, .6), (.56, G4, .6), (.84, Fs4, .6), (1.12, G4, .9),
                      (2.2, A4, .6), (2.48, G4, .6), (2.76, Fs4, .6), (3.04, Eb4, .6), (3.32, D4, 1.0)], voice=pluck)
# Lighthouse: two slow reed calls, a fifth apart.
render('lighthouse', 4.0, [(0.0, A4, .8), (.7, D5_, .9), (2.0, A4, .8), (2.7, D5_, .9)], voice=reed)

# Notification sounds: under two seconds, quiet, easy to tell apart.
render('notify_drop', 0.9, [(0.0, 620, .06, drop), (0.16, 880, .09, drop)], gain=0.4)
render('notify_pebble', 0.7, [(0.0, 980, .05, wood), (0.11, 1310, .05, wood), (0.22, 1750, .07, wood)], gain=0.36)
render('notify_oud', 1.6, [(0.0, D4, .5), (.13, Fs4, .5), (.26, A4, .7)], gain=0.34, voice=pluck)
render('notify_reed', 1.5, [(0.0, A4, .35), (.28, D5_, .4)], gain=0.28, voice=reed)
render('notify_lantern', 1.9, [(0.0, G5, .5), (.09, C6, .6), (.18, E6, .7)], gain=0.26)
render('notify_page', 0.95, [(0.0, 0, .3, paper), (.3, 1174.7, .18, wood), (.42, 1568.0, .2, wood)], gain=0.34)
