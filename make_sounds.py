"""Génère les sons de Zap : des boucles instrumentales originales, sans droits d'auteur.
Usage : python3 make_sounds.py assets/sounds     (nécessite numpy)
"""
import os
import sys
import wave

import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else 'assets/sounds'
SR = 22050
rng = np.random.default_rng(42)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(freq, dur, kind='sine', decay=None, attack=0.01):
    n = int(SR * dur)
    t = np.arange(n) / SR
    ph = 2 * np.pi * freq * t
    if kind == 'sine':
        w = np.sin(ph)
    elif kind == 'saw':
        w = 2 * ((freq * t) % 1.0) - 1
        w = w * 0.6 + np.sin(ph) * 0.4
    elif kind == 'square':
        w = np.sign(np.sin(ph)) * 0.5 + np.sin(ph) * 0.5
    else:  # pluck
        w = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    env = np.minimum(1, t / max(attack, 1e-4))
    if decay:
        env = env * np.exp(-t / decay)
    else:
        env = env * np.minimum(1, (dur - t) / 0.08)
    return w * env


def add(buf, sig, start):
    i = int(start * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[: j - i]


def kick():
    n = int(SR * 0.22)
    t = np.arange(n) / SR
    f = 120 * np.exp(-t * 18) + 42
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11) * 1.2


def snare():
    n = int(SR * 0.16)
    t = np.arange(n) / SR
    return (rng.standard_normal(n) * 0.7 + np.sin(2 * np.pi * 190 * t) * 0.4) * np.exp(-t * 22)


def hat(open_=False):
    n = int(SR * (0.12 if open_ else 0.04))
    t = np.arange(n) / SR
    noise = np.diff(rng.standard_normal(n + 1))
    return noise * np.exp(-t * (28 if open_ else 90)) * 0.35


STYLES = {
    # nom : (tempo, tonique, accords [(décalage, type)], motif de batterie, son du lead, octave du lead)
    'neon_nights': (104, 57, [(0, 'm'), (8, 'M'), (3, 'M'), (10, 'M')], 'four', 'saw', 1),
    'braise': (92, 52, [(0, 'm'), (5, 'm'), (8, 'M'), (7, 'M')], 'half', 'pluck', 1),
    'aurore': (84, 60, [(0, 'M'), (7, 'M'), (9, 'm'), (5, 'M')], 'soft', 'sine', 1),
    'pulse': (124, 55, [(0, 'm'), (0, 'm'), (8, 'M'), (7, 'M')], 'four', 'square', 1),
    'chill_dawn': (76, 62, [(0, 'M'), (9, 'm'), (5, 'M'), (7, 'M')], 'soft', 'pluck', 1),
    'street_beat': (96, 50, [(0, 'm'), (3, 'M'), (5, 'm'), (10, 'M')], 'trap', 'saw', 0),
    'cosmic': (110, 58, [(0, 'm'), (5, 'M'), (10, 'M'), (3, 'M')], 'half', 'sine', 1),
    'retro_funk': (108, 53, [(0, 'M'), (5, 'M'), (7, 'M'), (5, 'M')], 'funk', 'pluck', 1),
}


def render(name):
    bpm, root, chords, drums, lead, octv = STYLES[name]
    beat = 60.0 / bpm
    bars = 8
    total = bars * 4 * beat
    buf = np.zeros(int(SR * total) + SR)
    chord_len = 2 * 4 * beat  # 2 mesures par accord
    for ci, (off, kind) in enumerate(chords):
        base = root + off
        third = 3 if kind == 'm' else 4
        notes = [base, base + third, base + 7]
        start = ci * chord_len
        for k, n in enumerate(notes):
            for det in (-0.4, 0.4):
                add(buf, tone(midi(n) * (1 + det / 100), chord_len, 'saw' if lead == 'saw' else 'sine', attack=0.25) * 0.10, start)
        # basse
        for b in range(8):
            add(buf, tone(midi(base - 24), beat * 0.9, 'square', decay=0.35) * 0.30, start + b * beat)
        # arpège
        arp = [notes[0], notes[1], notes[2], notes[1] + 12, notes[2], notes[1], notes[0] + 12, notes[2]]
        for s8 in range(16):
            note = arp[s8 % len(arp)] + 12 * octv
            add(buf, tone(midi(note), beat * 0.5, lead if lead != 'pluck' else 'pluck', decay=0.22, attack=0.004) * 0.20, start + s8 * beat / 2)
    # batterie, mesure par mesure
    for bar in range(bars):
        t0 = bar * 4 * beat
        for b in range(4):
            tb = t0 + b * beat
            if drums in ('four', 'funk'):
                add(buf, kick() * 0.8, tb)
            elif drums == 'half' and b in (0, 2):
                add(buf, kick() * 0.8, tb)
            elif drums == 'soft' and b == 0:
                add(buf, kick() * 0.5, tb)
            elif drums == 'trap' and b in (0, 2):
                add(buf, kick() * 0.9, tb + (0.5 * beat if b == 2 else 0))
            if drums != 'soft' and b in (1, 3):
                add(buf, snare() * 0.6, tb)
            if drums == 'soft' and b == 2:
                add(buf, snare() * 0.25, tb)
            add(buf, hat() * (1.0 if drums != 'soft' else 0.6), tb)
            add(buf, hat(b % 2 == 1) * 0.9, tb + beat / 2)
            if drums == 'trap':
                add(buf, hat() * 0.7, tb + beat / 4)
                add(buf, hat() * 0.7, tb + 3 * beat / 4)
    out = buf[: int(SR * total)]
    # boucle propre : léger fondu de fin
    f = int(SR * 0.01)
    out[-f:] *= np.linspace(1, 0, f)
    out = out / (np.max(np.abs(out)) + 1e-9) * 0.85
    return out


os.makedirs(OUT, exist_ok=True)
for name in STYLES:
    data = (render(name) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
print('Sons générés dans', OUT)
