"""Synthesise every sound and both music tracks of Steel Dusk. Nothing is sampled, so there is nothing to license.

    cd tools && uv run python audio/synth.py [names...]

Needs ffmpeg for the Ogg files. Results go to assets/audio.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets/audio"


def seconds(t):
    return np.arange(int(t * RATE)) / RATE


def noise(t, seed):
    return np.random.default_rng(seed).uniform(-1, 1, int(t * RATE))


def band(x, low=None, high=None, order=2):
    nyquist = RATE / 2
    if low and high:
        return sosfilt(butter(order, [low / nyquist, high / nyquist], "band", output="sos"), x)
    if low:
        return sosfilt(butter(order, low / nyquist, "high", output="sos"), x)
    return sosfilt(butter(order, high / nyquist, "low", output="sos"), x)


def decay(t, speed, attack=0.002):
    return np.exp(-t * speed) * np.minimum(t / attack, 1.0)


def sweep(t, start, end, speed):
    """Sine whose pitch falls from start to end."""
    pitch = end + (start - end) * np.exp(-t * speed)
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE)


def glue(x, drive=1.0):
    return np.tanh(x * drive)


def room(x, length=1.1, wet=0.25, seed=5, bright=4200):
    t = seconds(length)
    tail = band(noise(length, seed), 120, bright) * np.exp(-t * 5.2 / length)
    out = np.concatenate([x, np.zeros(len(tail))])
    echo = fftconvolve(x, tail)[: len(out)]
    return out[: len(echo)] * (1 - wet * 0.4) + echo * wet / (np.sqrt(np.sum(tail ** 2)) + 1e-9)


def level(x, peak=0.89):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def fade_out(x, t=0.05):
    n = int(t * RATE)
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    return x


# --- Battle -------------------------------------------------------------------

def cannon(seed):
    t = seconds(1.3)
    crack = band(noise(1.3, seed), 900, 7000) * decay(t, 42, 0.0006)
    blast = band(noise(1.3, seed + 1), 60, 900) * decay(t, 7.5)
    thump = sweep(t, 150 + seed * 3, 38, 22) * decay(t, 6)
    ring = np.sin(2 * np.pi * (410 + 13 * seed) * t) * decay(t, 16) * 0.12
    return level(room(glue(crack * 1.3 + blast * 1.5 + thump * 1.5 + ring, 1.7), 1.4, 0.32, seed))


def howitzer(seed):
    t = seconds(1.9)
    crack = band(noise(1.9, seed), 500, 4000) * decay(t, 26, 0.001)
    blast = band(noise(1.9, seed + 1), 40, 520) * decay(t, 4.6)
    thump = sweep(t, 110, 28, 12) * decay(t, 3.6)
    return level(room(glue(crack + blast * 1.7 + thump * 1.9, 1.8), 2.0, 0.42, seed))


def autocannon(seed):
    t = seconds(0.32)
    snap = band(noise(0.32, seed), 700, 6500) * decay(t, 70, 0.0005)
    body = band(noise(0.32, seed + 9), 120, 900) * decay(t, 26)
    thump = sweep(t, 210, 70, 45) * decay(t, 24)
    return level(room(glue(snap + body * 1.4 + thump, 1.6), 0.4, 0.16, seed), 0.8)


def missile(seed):
    t = seconds(1.7)
    rush = band(noise(1.7, seed), 350, 5200) * np.minimum(t / 0.05, 1) * np.exp(-t * 2.1)
    whistle = sweep(t, 900, 2100, 1.4) * np.exp(-t * 2.6) * 0.09
    kick = band(noise(1.7, seed + 2), 60, 500) * decay(t, 13)
    return fade_out(level(glue(rush * 1.2 + kick * 1.6 + whistle, 1.4), 0.8), 0.3)


def explosion(seed):
    t = seconds(2.3)
    crack = band(noise(2.3, seed), 700, 6000) * decay(t, 20, 0.001)
    body = band(noise(2.3, seed + 1), 50, 650) * decay(t, 3.4, 0.004)
    thump = sweep(t, 95, 26, 9) * decay(t, 3.0)
    gravel = band(noise(2.3, seed + 2), 1500, 7000) * (np.random.default_rng(seed).random(len(t)) > 0.985) * np.exp(-t * 1.9) * 2.2
    return level(room(glue(crack * 0.9 + body * 1.8 + thump * 1.7 + gravel * np.minimum(t / 0.25, 1), 1.9), 1.7, 0.34, seed))


def blast(seed):
    """The warhead of a missile: a crack, a long low roar and earth that comes down again."""
    length = 4.2
    t = seconds(length)
    crack = band(noise(length, seed), 500, 6000) * decay(t, 13, 0.001)
    body = band(noise(length, seed + 1), 35, 480) * decay(t, 1.7, 0.006)
    second = band(noise(length, seed + 3), 60, 900) * np.exp(-np.maximum(t - 0.16, 0) * 3.2) * (t > 0.16)
    thump = sweep(t, 78, 21, 5) * decay(t, 1.5)
    gravel = band(noise(length, seed + 2), 1200, 6500) * (np.random.default_rng(seed).random(len(t)) > 0.982) * np.exp(-np.abs(t - 1.3) * 1.5) * 1.8
    return fade_out(level(room(glue(crack * 0.9 + body * 2.0 + second * 0.8 + thump * 2.1 + gravel * np.minimum(t / 0.5, 1), 2.1), 2.4, 0.42, seed)), 1.0)


def dive(seed):
    """A missile coming down: the roar swells until the impact cuts it off."""
    t = seconds(1.75)
    near = (t / 1.75) ** 2.6
    roar = band(noise(1.75, seed), 120, 2600) * near
    tear = band(noise(1.75, seed + 1), 2200, 8500) * near * 0.4
    pitch = 1500 - 850 * (t / 1.75) ** 1.4
    howl = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * near * 0.24
    return fade_out(level(glue(roar * 1.6 + tear + howl, 1.5), 0.85), 0.05)


def siren(seed):
    """Two swells of an air-raid siren far away."""
    length = 4.4
    t = seconds(length)
    swell = 0.5 - 0.5 * np.cos(2 * np.pi * t / 2.2)
    phase = 2 * np.pi * np.cumsum(330 + 210 * swell ** 0.8) / RATE
    horn = sum(np.sin(phase * k) / k ** 1.3 for k in range(1, 7)) + 0.6 * sum(np.sin(phase * k * 1.2) / k ** 1.5 for k in range(1, 5))
    return fade_out(level(room(band(horn, 200, 2400) * (0.25 + 0.75 * swell) * np.minimum(t / 0.25, 1), 1.6, 0.5, seed), 0.7), 0.9)


def impact(seed):
    t = seconds(0.9)
    body = band(noise(0.9, seed), 90, 1600) * decay(t, 11)
    thump = sweep(t, 120, 42, 22) * decay(t, 10)
    return level(room(glue(body * 1.5 + thump * 1.3, 1.5), 0.7, 0.22, seed), 0.85)


def hit(seed):
    t = seconds(1.0)
    clang = sum(np.sin(2 * np.pi * f * (1 + seed * 0.02) * t) * a * np.exp(-t * d) for f, a, d in
                ((263, 0.7, 9), (421, 0.8, 11), (689, 0.55, 14), (1117, 0.4, 19), (1834, 0.25, 26)))
    bang = band(noise(1.0, seed), 150, 4500) * decay(t, 19, 0.0008)
    return level(room(glue(clang * 0.7 + bang * 1.7 + sweep(t, 160, 50, 30) * decay(t, 11), 1.6), 0.7, 0.2, seed))


def ricochet(seed):
    t = seconds(0.8)
    ping = np.sin(2 * np.pi * np.cumsum(2400 + 500 * seed - 1700 * np.minimum(t / 0.6, 1) ** 0.6) / RATE) * np.exp(-t * 6.5)
    tick = band(noise(0.8, seed), 1800, 9000) * decay(t, 60, 0.0004)
    clank = np.sin(2 * np.pi * (780 + seed * 60) * t) * decay(t, 24)
    return level(room(ping * 0.5 + tick * 1.2 + clank * 0.5, 0.6, 0.22, seed), 0.75)


def collapse(seed):
    t = seconds(4.0)
    rng = np.random.default_rng(seed)
    rumble = band(noise(4.0, seed), 30, 260) * np.minimum(t / 0.25, 1) * np.exp(-np.maximum(t - 0.9, 0) * 1.5)
    out = rumble * 2.4
    for _ in range(70):
        start = rng.beta(1.6, 3.2) * 3.2
        n = int(start * RATE)
        length = rng.uniform(0.08, 0.3)
        k = seconds(length)
        knock = band(noise(length, int(rng.integers(1e6))), 90, rng.uniform(700, 3200)) * decay(k, rng.uniform(14, 40))
        out[n:n + len(k)] += knock[: len(out) - n] * rng.uniform(0.3, 1.0)
    return level(room(fade_out(glue(out, 1.4), 0.6), 1.2, 0.3, seed))


def destroyed(seed):
    base = explosion(seed + 40)
    t = seconds(len(base) / RATE)[: len(base)]
    metal = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * a for f, a, d in ((97, 1.0, 3.0), (173, 0.7, 4.2), (311, 0.5, 6.0), (523, 0.3, 8.0)))
    second = np.zeros(len(base))
    pop = explosion(seed + 50)[: int(1.3 * RATE)] * 0.55
    at = int(0.34 * RATE)
    second[at:at + len(pop)] = pop[: len(base) - at]
    return level(glue(base + metal * 0.35 + second, 1.3))


def crush(seed):
    t = seconds(0.55)
    rng = np.random.default_rng(seed)
    grit = band(noise(0.55, seed), 300, 5000) * (0.4 + 0.6 * (rng.random(len(t) // 600 + 1).repeat(600)[: len(t)])) * np.exp(-t * 7)
    glass = sum(np.sin(2 * np.pi * rng.uniform(2500, 6500) * t) * np.exp(-np.maximum(t - rng.uniform(0, 0.2), 0) * 38) * (t > 0.03) for _ in range(7)) * 0.05
    return fade_out(level(glue(grit * 1.6 + glass, 1.5), 0.7))


def branch(seed):
    t = seconds(0.6)
    rng = np.random.default_rng(seed)
    out = band(noise(0.6, seed), 900, 6000) * np.exp(-t * 6) * 0.35
    for _ in range(9):
        n = int(rng.uniform(0, 0.35) * RATE)
        k = seconds(0.06)
        out[n:n + len(k)] += band(noise(0.06, int(rng.integers(1e6))), 500, 4500) * decay(k, 90, 0.0004) * rng.uniform(0.4, 1.0)
    return fade_out(level(out, 0.6))


def jet(seed):
    t = seconds(4.6)
    near = np.exp(-((t - 1.75) / 0.55) ** 2)
    far = np.exp(-np.maximum(t - 1.75, 0) * 0.9) * np.minimum(t / 1.4, 1)
    roar = band(noise(4.6, seed), 80, 1400) * (near * 1.4 + far * 0.7)
    hiss = band(noise(4.6, seed + 1), 1800, 7500) * near * 0.55
    pitch = 620 - 260 / (1 + np.exp(-(t - 1.75) * 5))
    whine = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * near * 0.12
    return fade_out(level(glue(roar * 1.5 + hiss + whine, 1.3)), 0.8)


def drone(seed):
    t = seconds(2.6)
    buzz = sum(np.sign(np.sin(2 * np.pi * f * t + p)) for f, p in ((173, 0), (178.5, 1), (184, 2), (169, 3))) * 0.2
    return fade_out(level(band(buzz, 250, 3200) * np.minimum(t / 0.3, 1) * np.exp(-t * 0.8), 0.55), 0.6)


def engine(seed):
    """Seamless loop: every partial fits the length exactly."""
    length = 4.0
    t = seconds(length)
    rng = np.random.default_rng(seed)
    out = np.zeros(len(t))
    for base, gain in ((46, 1.0), (47, 0.8), (69, 0.5), (92, 0.55), (138, 0.35), (184, 0.2)):
        for k in range(1, 5):
            out += np.sin(2 * np.pi * base * k * t + rng.uniform(0, 6.28)) * gain / k ** 1.4
    chug = 0.75 + 0.25 * np.sin(2 * np.pi * 11.5 * t)
    spectrum = np.zeros(len(t) // 2 + 1, complex)
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    spectrum[:] = rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))
    spectrum *= (f > 70) * np.exp(-f / 480)
    rattle = np.fft.irfft(spectrum, len(t))
    return level(glue(out * 0.22 * chug + rattle / np.max(np.abs(rattle)) * 0.5, 1.2), 0.8)


# --- Weather ------------------------------------------------------------------

def hum(length, shape, rng):
    """Seamless noise with the given spectrum: every partial fits the length exactly."""
    n = int(length * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    x = np.fft.irfft((rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))) * shape(np.maximum(f, 1.0)), n)
    return x / np.sqrt(np.mean(x ** 2))


def rain(seed):
    """Seamless loop: a steady hiss with single drops on top."""
    length = 7.0
    rng = np.random.default_rng(seed)
    out = hum(length, lambda f: (f > 250) * f ** -0.42 * np.exp(-f / 7000), rng) * 0.22
    n = len(out)
    for _ in range(1500):
        k = seconds(rng.uniform(0.008, 0.03))
        drop = np.sin(2 * np.pi * rng.uniform(900, 4200) * k) * np.exp(-k * rng.uniform(160, 420)) * rng.uniform(0.05, 0.42) ** 1.5
        out[(rng.integers(n) + np.arange(len(k))) % n] += drop
    return level(glue(out, 1.1), 0.7)


def wind(seed):
    """Seamless loop: bands of noise that swell one after the other."""
    length = 12.0
    t = seconds(length)
    rng = np.random.default_rng(seed)
    out = hum(length, lambda f: (f > 40) * np.exp(-f / 170), rng) * 0.55
    for centre, turns, gain in ((240, 2, 0.8), (390, 3, 0.7), (620, 5, 0.42), (950, 4, 0.20)):
        howl = hum(length, lambda f, c=centre: np.exp(-((f - c) / (c * 0.10)) ** 2), rng)
        out += howl * gain * (0.5 + 0.5 * np.sin(2 * np.pi * turns * t / length + rng.uniform(0, 6.28))) ** 2
    out = level(glue(out * 0.4, 1.0), 0.75)
    calm = np.convolve(np.abs(np.concatenate([out, out[:4410]])), np.ones(4410), "valid")[:len(out)]
    return np.roll(out, -int(np.argmin(calm)) - 2205)  # The loop starts where the wind is calmest.


def thunder(seed):
    length = 6.5
    t = seconds(length)
    rng = np.random.default_rng(seed)
    crack = band(noise(length, seed), 700, 6000) * decay(t, 13, 0.001) * (0.35 + 0.65 * (rng.random(len(t) // 900 + 1).repeat(900)[: len(t)] > 0.4))
    out = crack * 0.8 + sweep(t, 90, 30, 7) * decay(t, 2.6) * 0.9
    for _ in range(9):  # The rumble comes back from all sides.
        start = rng.uniform(0.05, 3.6)
        roll = band(noise(length, int(rng.integers(1e6))), 28, rng.uniform(130, 420))
        out += roll * np.maximum(t - start, 0) ** 0.5 * np.exp(-np.maximum(t - start, 0) * rng.uniform(1.3, 2.6)) * (t > start) * rng.uniform(1.4, 3.0)
    return level(fade_out(room(glue(out, 1.3), 1.8, 0.35, seed), 1.5))


# --- Interface ----------------------------------------------------------------

def tone(freqs, length, speed, shape=0.25):
    t = seconds(length)
    return sum((np.sin(2 * np.pi * f * t) + shape * np.sin(4 * np.pi * f * t)) for f in freqs) / len(freqs) * decay(t, speed, 0.004)


def line(notes, step, length=0.5, speed=8, shape=0.25):
    out = np.zeros(int((step * len(notes) + length) * RATE))
    for i, freqs in enumerate(notes):
        n = int(i * step * RATE)
        x = tone(freqs, length, speed, shape)
        out[n:n + len(x)] += x
    return out


def radio(seed, up):
    """Two short radio blips with a breath of static."""
    t = seconds(0.17)
    a, b = (880, 1175) if up else (740, 740)
    pitch = np.where(t < 0.07, a, b) * (1 + 0.004 * seed)
    beep = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.minimum(t / 0.004, 1) * np.exp(-t * 11)
    return fade_out(level(beep * 0.6 + band(noise(0.17, seed), 1200, 4200) * 0.13 * np.exp(-t * 16), 0.5), 0.02)


D, F, G, A, C2, D2, F2, A2 = 293.66, 349.23, 392.0, 440.0, 523.25, 587.33, 698.46, 880.0
INTERFACE = {
    "select": lambda s: radio(s, True), "order": lambda s: radio(s + 3, False),
    "deploy": lambda s: level(room(line([[D], [A], [D2]], 0.07, 0.35, 10), 0.6, 0.2), 0.6),
    "denied": lambda s: level(line([[196, 207.6], [174.6, 185]], 0.11, 0.2, 15, 0.6), 0.5),
    "captured": lambda s: level(room(line([[D, A], [F, C2], [A, D2, F2]], 0.13, 1.0, 4.5), 1.2, 0.3), 0.75),
    "lost": lambda s: level(room(line([[A, D2], [G, C2], [D, 277.2]], 0.16, 1.0, 4.5), 1.2, 0.3), 0.7),
    "start": lambda s: level(room(line([[D / 2, A / 2, D], [D / 2, A / 2, F], [D / 2, D, A, D2]], 0.24, 1.8, 2.4, 0.5), 1.8, 0.35), 0.8),
    "victory": lambda s: level(room(line([[D, F, A], [F, A, C2], [G, 493.9, D2], [A, D2, 740.0, A2]], 0.30, 2.6, 1.7, 0.45), 2.2, 0.38), 0.85),
    "defeat": lambda s: level(room(line([[D, F, A], [C2 / 2, F, G], [233.1, D, F], [A / 2, D, F]], 0.38, 2.8, 1.5, 0.45), 2.4, 0.4), 0.8),
}


# --- Music --------------------------------------------------------------------

def pad(freqs, length, seed, bright=900):
    t = seconds(length)
    rng = np.random.default_rng(seed)
    out = np.zeros(len(t))
    for f in freqs:
        for detune in (-0.004, 0.0, 0.0045):
            phase = rng.uniform(0, 6.28)
            for k in range(1, 7):
                out += np.sin(2 * np.pi * f * (1 + detune) * k * t + phase * k) / k ** 1.25
    swell = np.minimum(t / (length * 0.32), 1) * np.minimum((length - t) / (length * 0.32), 1)
    return band(out, high=bright) * swell / len(freqs)


def add(track, x, at):
    """Mix with wrap-around, so the end of a phrase runs into the start of the loop."""
    n = int(at * RATE)
    index = (np.arange(len(x)) + n) % len(track)
    np.add.at(track, index, x)


def kick():
    t = seconds(0.55)
    return sweep(t, 130, 41, 28) * decay(t, 8)


def tom(f):
    t = seconds(0.6)
    return (sweep(t, f * 1.5, f, 20) + band(noise(0.6, 3), 100, 700) * 0.3) * decay(t, 7)


def tick():
    t = seconds(0.09)
    return band(noise(0.09, 11), 5200, 12000) * decay(t, 70)


CHORDS = [(73.42, 146.83, 220.0, 349.23), (58.27, 116.54, 233.08, 349.23), (87.31, 174.61, 261.63, 440.0), (65.41, 130.81, 261.63, 392.0)]


def master(track, wet, seed, peak):
    n = len(track)
    t = seconds(3.0)
    tail = band(noise(3.0, seed), 200, 3800) * np.exp(-t * 1.9)
    echo = np.fft.irfft(np.fft.rfft(track) * np.fft.rfft(np.pad(tail, (0, n - len(tail)))), n)  # circular, so it loops
    return level(glue(level(track, 1.0) * 0.8 + level(echo, 1.0) * wet, 1.15), peak)


def theme(seed):
    """Slow and wide, for the menu."""
    bar = 5.0
    track = np.zeros(int(bar * 8 * RATE))
    melody = [(D2, 0, 3.2), (F2, 1.5, 3.0), (A, 3.2, 3.0), (C2, 5.0, 4.0), (D2, 10.0, 3.0), (C2, 12.0, 2.4), (A, 13.4, 4.0), (G, 16.2, 4.2),
              (F, 20.0, 3.2), (A, 21.8, 3.0), (D2, 23.4, 4.0), (F2, 26.4, 4.0), (E := 659.25, 30.0, 3.0), (C2, 32.0, 3.0), (D2, 34.6, 6.0)]
    for i in range(8):
        chord = CHORDS[i % 4]
        add(track, pad(chord, bar * 1.7, i, 760) * 0.9, i * bar)
        add(track, pad(chord[:1], bar * 1.4, i + 20, 240) * 0.8, i * bar)
        add(track, kick() * 0.35, i * bar)
        add(track, tom(65) * 0.22, i * bar + bar * 0.75)
    for f, at, length in melody:
        t = seconds(length)
        voice = sum(np.sin(2 * np.pi * f * k * t * (1 + 0.0012 * np.sin(2 * np.pi * 4.7 * t) / k)) / k ** 1.8 for k in (1, 2, 3, 4))
        add(track, voice * np.minimum(t / 0.35, 1) * np.minimum((length - t) / (length * 0.6), 1) * 0.30, at)
    return master(track, 0.55, seed, 0.8)


def battle(seed):
    """Driving low strings and toms, for the fight."""
    beat = 60 / 104
    bars = 16
    track = np.zeros(int(bars * 4 * beat * RATE))
    rng = np.random.default_rng(seed)
    for bar in range(bars):
        chord = CHORDS[(bar // 2) % 4]
        start = bar * 4 * beat
        if bar % 2 == 0:
            add(track, pad(chord[1:], 8 * beat * 1.15, bar, 820) * 0.55, start)
        for s in range(8):  # ostinato
            f = chord[0] * (2 if s in (3, 6) else 1)
            t = seconds(beat * 0.46)
            saw = sum(np.sin(2 * np.pi * f * k * t) / k for k in range(1, 12))
            add(track, band(saw, high=620 + 260 * (s % 4 == 0)) * decay(t, 7.5, 0.006) * (0.55 if s % 4 else 0.8), start + s * beat / 2)
        for b in (0, 2) if bar < 8 else (0, 1.5, 2, 3.5):
            add(track, kick() * 1.0, start + b * beat)
        for b, f in ((1, 110), (3, 98), (3.5, 82)):
            add(track, tom(f) * (0.35 if bar < 4 else 0.55), start + b * beat)
        for s in range(8):
            add(track, tick() * (0.10 + 0.05 * rng.random()) * (1.6 if s % 4 == 2 else 1), start + s * beat / 2)
        if bar >= 8:
            tune = {0: (A, 3), 1: (F, 1), 2: (D2, 3), 3: (C2, 1), 4: (A, 2), 5: (C2, 2), 6: (G, 3), 7: (F, 1)}[bar - 8]
            t = seconds(tune[1] * beat * 1.3)
            horn = sum(np.sin(2 * np.pi * tune[0] / 2 * k * t) / k ** 1.3 for k in range(1, 9))
            add(track, band(horn, high=1500) * np.minimum(t / 0.09, 1) * np.minimum((t[-1] - t) / 0.4, 1) * 0.36, start)
    return master(track, 0.28, seed, 0.8)


TAKES = {"cannon": (cannon, 4), "howitzer": (howitzer, 2), "autocannon": (autocannon, 4), "missile": (missile, 2), "explosion": (explosion, 4),
         "impact": (impact, 3), "hit": (hit, 3), "ricochet": (ricochet, 3), "collapse": (collapse, 2), "destroyed": (destroyed, 2),
         "crush": (crush, 3), "branch": (branch, 3), "jet": (jet, 1), "drone": (drone, 1), "blast": (blast, 2), "dive": (dive, 1), "siren": (siren, 1), "engine": (engine, 1),
         "rain": (rain, 1), "wind": (wind, 1), "thunder": (thunder, 3),
         **{name: (make, 1) for name, make in INTERFACE.items()}, "theme": (theme, 1), "battle": (battle, 1)}


def write(name, x):
    assert np.all(np.isfinite(x)) and 0.3 < np.max(np.abs(x)) <= 1.0, name
    quality = "4" if name in ("theme", "battle") else "3"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", quality, str(OUT / f"{name}.ogg")],
                   input=np.asarray(x, "<f4").tobytes(), check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or TAKES:
        make, takes = TAKES[name]
        for take in range(1, takes + 1):
            write(name if takes == 1 else f"{name}_{take}", make(take))


if __name__ == "__main__":
    main()
