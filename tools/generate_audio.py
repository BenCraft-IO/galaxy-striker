#!/usr/bin/env python3
"""Generate all Galaxy Striker audio assets from scratch (stdlib only).

Original synthesized SFX + two seamless music loops, written as 16-bit
mono WAV files into ../assets/audio/. No third-party samples, no
copyrighted material. Run:  python3 tools/generate_audio.py
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
random.seed(1337)

# ---------------------------------------------------------------- helpers

def clamp(v: float) -> float:
    return max(-1.0, min(1.0, v))


def save_wav(name: str, samples) -> None:
    path = OUT / name
    frames = b"".join(struct.pack("<h", int(clamp(s) * 32767)) for s in samples)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(f"wrote {path} ({len(samples) / SR:.2f}s, {path.stat().st_size} bytes)")


def sine(freq: float, t: float) -> float:
    return math.sin(2.0 * math.pi * freq * t)


def square(freq: float, t: float) -> float:
    return 1.0 if sine(freq, t) >= 0.0 else -1.0


def saw(freq: float, t: float) -> float:
    return 2.0 * ((freq * t) % 1.0) - 1.0


def exp_decay(t: float, tau: float) -> float:
    return math.exp(-t / tau)


def lowpass_noise(duration: float, alpha: float, tau: float):
    """White noise through a one-pole lowpass, with an exponential decay."""
    n = int(duration * SR)
    out = []
    last = 0.0
    for i in range(n):
        t = i / SR
        raw = random.uniform(-1.0, 1.0)
        last = last + alpha * (raw - last)
        out.append(last * exp_decay(t, tau))
    return out


def crossfade_loop(samples, fade_sec: float = 0.1):
    """Overlap-add the tail into the head so the loop seams seamlessly."""
    fade = int(fade_sec * SR)
    out = list(samples)
    for i in range(fade):
        t = i / fade
        out[i] = out[i] * t + out[len(out) - fade + i] * (1.0 - t)
    return out[: len(out) - fade]


def note_seq(notes, note_dur: float, wave_fn=sine, amp: float = 0.5):
    """Sequential notes: notes = list of (freq, dur_multiplier)."""
    out = []
    for freq, mult in notes:
        n = int(note_dur * mult * SR)
        for i in range(n):
            t = i / SR
            env = min(1.0, t * 40.0) * math.exp(-t * 3.0)
            out.append(wave_fn(freq, t) * amp * env)
    return out

# -------------------------------------------------------------------- SFX

def sfx_laser():
    n = int(0.14 * SR)
    out = []
    for i in range(n):
        t = i / SR
        frac = t / 0.14
        freq = 1400.0 * (300.0 / 1400.0) ** frac  # sweep down
        env = exp_decay(t, 0.045)
        out.append((0.6 * square(freq, t) + 0.4 * sine(freq, t)) * 0.5 * env)
    return out


def sfx_explosion():
    noise = lowpass_noise(0.55, 0.22, 0.11)
    n = len(noise)
    out = []
    for i in range(n):
        t = i / SR
        thump = sine(68.0, t) * exp_decay(t, 0.09) * 0.9
        out.append(noise[i] * 0.8 + thump)
    return out


def sfx_hit():
    n = int(0.30 * SR)
    noise = lowpass_noise(0.30, 0.5, 0.05)
    out = []
    for i in range(n):
        t = i / SR
        frac = t / 0.30
        freq = 220.0 * (80.0 / 220.0) ** frac
        body = saw(freq, t) * exp_decay(t, 0.09) * 0.5
        out.append(body + noise[i] * 0.6)
    return out


def sfx_boss_warning():
    out = []
    beep = 0.15
    for k in range(3):
        for freq in (523.0, 392.0):
            n = int(beep * SR)
            for i in range(n):
                t = i / SR
                env = min(1.0, t * 60.0) * (1.0 - t / beep)
                out.append(square(freq, t) * 0.35 * env)
    return out


def sfx_boss_explosion():
    noise = lowpass_noise(1.1, 0.16, 0.28)
    n = len(noise)
    out = []
    for i in range(n):
        t = i / SR
        thump = sine(46.0, t) * exp_decay(t, 0.22) * 1.0
        sub = sine(92.0, t) * exp_decay(t, 0.15) * 0.4
        out.append(noise[i] * 0.85 + thump + sub)
    return out


def sfx_pickup():
    return note_seq([(659.0, 1.0), (880.0, 1.0), (1318.0, 1.4)], 0.11, sine, 0.5)


def sfx_ui_click():
    n = int(0.06 * SR)
    return [sine(1500.0, i / SR) * exp_decay(i / SR, 0.018) * 0.45 for i in range(n)]


def sfx_victory():
    return note_seq(
        [(523.0, 1.0), (659.0, 1.0), (784.0, 1.0), (1047.0, 1.8)],
        0.22, sine, 0.5,
    )


def sfx_game_over():
    return note_seq(
        [(220.0, 1.0), (174.6, 1.0), (146.8, 1.0), (110.0, 1.8)],
        0.30, sine, 0.55,
    )

# ------------------------------------------------------------------- music

# Equal-temperament frequencies (Hz).
A2, C3, E3 = 110.0, 130.81, 164.81
F2, G2, B2, D3, G3 = 87.31, 98.0, 123.47, 146.83, 196.0

CHORDS = [  # Am - F - C - G (4 s each -> 16 s loop)
    (A2, C3, E3),
    (F2, A2, C3),
    (C3, E3, G3),
    (G2, B2, D3),
]


def music_menu():
    dur = 16.0
    n = int(dur * SR)
    out = [0.0] * n
    chord_len = 4.0
    arp_notes = [0, 1, 2, 1]  # chord-tone arpeggio pattern
    for ci, chord in enumerate(CHORDS):
        start = int(ci * chord_len * SR)
        clen = int(chord_len * SR)
        # Soft pad: three sines, slow attack, gentle release.
        for i in range(clen):
            t = i / SR
            attack = min(1.0, t / 0.8)
            release = min(1.0, (chord_len - t) / 0.8)
            env = attack * release * 0.16
            for freq in chord:
                out[start + i] += sine(freq, t) * env
                out[start + i] += sine(freq * 2.0, t) * env * 0.25
        # Sparse arpeggio, one note per 0.5 s.
        for step in range(8):
            freq = chord[arp_notes[step % 4]] * 2.0
            off = start + int(step * 0.5 * SR)
            ln = int(0.5 * SR)
            for i in range(ln):
                t = i / SR
                out[off + i] += sine(freq, t) * exp_decay(t, 0.18) * 0.12
    return crossfade_loop(out)


def music_game():
    # 120 BPM, 16 s = 32 beats = 8 bars of 4. A-minor drive.
    dur = 16.0
    beat = 0.5
    n = int(dur * SR)
    out = [0.0] * n
    bassline = [55.0, 55.0, 65.41, 49.0, 55.0, 55.0, 82.41, 73.42]  # A A C G...
    arp = [220.0, 261.63, 329.63, 440.0, 329.63, 261.63]
    for bar in range(8):
        bar_start = bar * 4 * beat
        root = bassline[bar]
        for b in range(4):
            t0 = bar_start + b * beat
            off = int(t0 * SR)
            # Kick: sine drop 120 -> 45 Hz.
            klen = int(0.18 * SR)
            for i in range(klen):
                t = i / SR
                frac = t / 0.18
                freq = 120.0 * (45.0 / 120.0) ** frac
                out[off + i] += sine(freq, t) * exp_decay(t, 0.06) * 0.7
            # Bass note on the beat.
            blen = int(beat * SR)
            for i in range(blen):
                t = i / SR
                out[off + i] += (
                    0.5 * square(root, t) + 0.5 * sine(root, t)
                ) * 0.22 * min(1.0, t * 30.0) * exp_decay(t, 0.35)
            # Off-beat hat tick (short noise).
            hoff = off + int(0.25 * SR)
            hlen = int(0.05 * SR)
            for i in range(hlen):
                out[hoff + i] += random.uniform(-1.0, 1.0) * 0.10 * (1.0 - i / hlen)
        # 16th-note arpeggio across the bar.
        for s in range(16):
            freq = arp[s % len(arp)]
            off = int((bar_start + s * beat / 4.0) * SR)
            ln = int(0.11 * SR)
            for i in range(ln):
                t = i / SR
                out[off + i] += sine(freq, t) * exp_decay(t, 0.05) * 0.09
    return crossfade_loop(out)


def main():
    save_wav("laser.wav", sfx_laser())
    save_wav("explosion.wav", sfx_explosion())
    save_wav("hit.wav", sfx_hit())
    save_wav("boss_warning.wav", sfx_boss_warning())
    save_wav("boss_explosion.wav", sfx_boss_explosion())
    save_wav("pickup.wav", sfx_pickup())
    save_wav("ui_click.wav", sfx_ui_click())
    save_wav("victory.wav", sfx_victory())
    save_wav("game_over.wav", sfx_game_over())
    save_wav("menu_music.wav", music_menu())
    save_wav("game_music.wav", music_game())
    print("All audio assets generated.")


if __name__ == "__main__":
    main()
