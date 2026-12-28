"""Makes the Relax sounds: seven seamless loops, drawn from nothing but noise,
sine waves and arithmetic, so every second of them is ours to ship.

    python3 -I tool/sounds/make_sounds.py          # writes assets/sounds/*.ogg
    python3 -I tool/sounds/make_sounds.py --web    # writes web/sounds/*.mp3 only
    python3 -I tool/sounds/check_sounds.py         # loop joins, spectrum, size

How a loop stays seamless: every layer is circular. Noise is shaped in the
frequency domain of one whole loop, so its filtering wraps round the end.
Every slow change (a gust, a wave, the rain getting heavier) has a whole number
of cycles per loop. Every event (a drop, a crackle, a chirp) is written modulo
the loop length, so one that starts near the end finishes at the beginning.
There is therefore no join to hide: sample N-1 runs into sample 0 exactly as
any sample runs into the next.

Safari before iOS 18.4 cannot play Ogg Vorbis, so the web version has the same
loops as MP3, which every browser plays. The Android app does not carry them.

Needs numpy and ffmpeg with libvorbis and libmp3lame. Seeded, so a run makes the same files.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

RATE = 32000
SECONDS = 24
N = RATE * SECONDS
PAD = 4096
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'sounds')
WEB = os.path.join(ROOT, 'web', 'sounds')

FREQS = np.fft.rfftfreq(N, 1 / RATE)


# ── Circular building blocks ────────────────────────────────────────────────


def shaped_noise(rng: np.random.Generator, gain) -> np.ndarray:
    """White noise with its spectrum multiplied by gain(f), wrapped round."""
    spectrum = np.fft.rfft(rng.standard_normal(N))
    spectrum *= gain(FREQS)
    out = np.fft.irfft(spectrum, N)
    return out / (np.sqrt(np.mean(out**2)) + 1e-12)


def band(low: float | None, high: float | None, order: int = 2):
    """Butterworth-shaped magnitude, as a function of frequency."""

    def gain(f):
        g = np.ones_like(f)
        if low:
            g *= 1 / np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** (2 * order))
        if high:
            g *= 1 / np.sqrt(1 + (f / high) ** (2 * order))
        return g

    return gain


def pink(f):
    return 1 / np.sqrt(np.maximum(f, 10))


def brown(f):
    return 1 / np.maximum(f, 10)


def times(*gains):
    def gain(f):
        g = np.ones_like(f)
        for each in gains:
            g = g * each(f)
        return g

    return gain


def slow(rng: np.random.Generator, cycles: int, low: float = 0, high: float = 1) -> np.ndarray:
    """A smooth random curve between low and high with at most [cycles]
    wobbles per loop. Built from whole-cycle sines, so it wraps."""
    t = np.arange(N) / N
    curve = np.zeros(N)
    for k in range(1, cycles + 1):
        curve += rng.uniform(0.3, 1) / k * np.sin(2 * np.pi * (k * t + rng.uniform()))
    curve = (curve - curve.min()) / (curve.max() - curve.min() + 1e-12)
    return low + (high - low) * curve


def place(out: np.ndarray, at: int, event: np.ndarray) -> None:
    """Adds an event at [at], running on past the end into the start."""
    idx = (at + np.arange(len(event))) % N
    np.add.at(out, idx, event)


def ramp(n: int, attack: int) -> np.ndarray:
    """An envelope that rises over [attack] samples, so no event starts with
    a step."""
    env = np.ones(n)
    attack = max(1, min(attack, n))
    env[:attack] = np.sin(np.linspace(0, np.pi / 2, attack)) ** 2
    return env


def decay(n: int, tau: float, attack: int = 16) -> np.ndarray:
    t = np.arange(n) / RATE
    return np.exp(-t / tau) * ramp(n, attack)


def filtered_burst(rng, n, low, high):
    """A short burst of noise between low and high Hz."""
    size = 1 << int(np.ceil(np.log2(max(n, 64))))
    spectrum = np.fft.rfft(rng.standard_normal(size))
    f = np.fft.rfftfreq(size, 1 / RATE)
    spectrum *= band(low, high, 2)(f)
    burst = np.fft.irfft(spectrum, size)[:n]
    return burst / (np.max(np.abs(burst)) + 1e-12)


def spaced_times(rng, count: int, jitter: float) -> np.ndarray:
    """Event times round the loop whose gaps vary by [jitter], the gap from
    the last back to the first included."""
    gaps = 1 + rng.uniform(-jitter, jitter, count)
    gaps *= N / gaps.sum()
    return (np.cumsum(gaps) + rng.uniform(0, N)).astype(np.int64) % N


# ── The sounds ──────────────────────────────────────────────────────────────


def rain(rng):
    hiss = shaped_noise(rng, times(pink, band(500, 7000, 2)))
    patter = shaped_noise(rng, times(pink, band(1500, 9000, 3)))
    roof = shaped_noise(rng, times(brown, band(60, 500, 2)))
    heavier = slow(rng, 3, 0.82, 1.0)
    out = heavier * (0.55 * hiss + 0.18 * patter * slow(rng, 6, 0.6, 1)) + 0.3 * roof
    drops = np.zeros(N)
    for at in rng.integers(0, N, SECONDS * 40):
        n = int(RATE * rng.uniform(0.006, 0.02))
        centre = rng.uniform(1800, 5200)
        body = filtered_burst(rng, n, centre * 0.6, centre * 1.4)
        place(drops, int(at), body * decay(n, n / RATE / 4, 24) * rng.lognormal(-1.3, 0.5))
    return out + 0.55 * drops


def waves(rng):
    t = np.arange(N) / RATE
    swell = np.zeros(N)
    # Three waves a loop, each a slow rise and a longer fall, wrapped.
    for centre in spaced_times(rng, 3, 0.15):
        c = centre / RATE
        d = (t - c + SECONDS / 2) % SECONDS - SECONDS / 2
        rise = np.exp(-(d / 2.2) ** 2)
        fall = np.exp(-(d / 3.6) ** 2)
        swell += np.where(d < 0, rise, fall) * rng.uniform(0.75, 1)
    swell = 0.18 + swell / swell.max()
    foam = np.roll(swell, int(0.7 * RATE)) ** 2.2
    surf = shaped_noise(rng, times(pink, band(80, 1800, 2)))
    wash = shaped_noise(rng, times(pink, band(1200, 7000, 2)))
    deep = shaped_noise(rng, times(brown, band(30, 250, 2)))
    return 0.75 * swell * surf + 0.32 * foam * wash + 0.35 * deep


def forest_wind(rng):
    low = shaped_noise(rng, times(pink, band(90, 400, 2)))
    mid = shaped_noise(rng, times(pink, band(350, 1400, 2)))
    high = shaped_noise(rng, times(pink, band(1400, 5000, 2)))
    gust = slow(rng, 4, 0.0, 1.0)
    out = (0.55 * slow(rng, 3, 0.55, 1) * low
           + 0.45 * (0.25 + 0.75 * gust) * mid
           + 0.2 * (0.1 + 0.9 * np.roll(gust, RATE // 2) ** 2) * high)
    # Leaves: soft grains of rustle, more of them when the wind rises.
    leaves = np.zeros(N)
    for at in rng.integers(0, N, SECONDS * 70):
        if rng.uniform() > 0.2 + 0.8 * gust[at]:
            continue
        n = int(RATE * rng.uniform(0.01, 0.04))
        grain = filtered_burst(rng, n, 2500, 7500) * np.hanning(n)
        place(leaves, int(at), grain * rng.uniform(0.02, 0.09))
    return out + leaves


def fireplace(rng):
    roar = shaped_noise(rng, times(brown, band(40, 320, 2))) * slow(rng, 5, 0.75, 1)
    breath = shaped_noise(rng, times(pink, band(300, 1500, 2))) * slow(rng, 7, 0.1, 0.3)
    crackle = np.zeros(N)
    # Clusters of tiny ticks, as wood splits and sap hisses.
    for start in rng.integers(0, N, SECONDS * 3):
        for _ in range(rng.integers(2, 9)):
            at = int(start + rng.exponential(0.05) * RATE)
            n = int(RATE * rng.uniform(0.001, 0.004))
            tick = filtered_burst(rng, n, 1200, 9000)
            place(crackle, at, tick * decay(n, n / RATE / 3, 6) * rng.lognormal(-1.6, 0.6))
    pops = np.zeros(N)
    for at in spaced_times(rng, 6, 0.6):
        n = int(RATE * 0.06)
        body = filtered_burst(rng, n, 180, 2500)
        place(pops, int(at), body * decay(n, 0.012, 10) * rng.uniform(0.35, 0.6))
    return 0.5 * roar + breath + 0.6 * np.tanh(crackle * 1.5) / 1.5 + pops


def brown_noise(rng):
    return shaped_noise(rng, times(brown, band(25, 6000, 2)))


def soft_hum(rng):
    t = np.arange(N) / RATE
    out = np.zeros(N)

    def whole(freq):  # nearest frequency with whole cycles per loop
        return round(freq * SECONDS) / SECONDS

    # A low open fifth with its octave, each voice doubled a hair apart so it
    # breathes slowly instead of droning.
    for freq, level in ((98.0, 1.0), (147.0, 0.55), (196.0, 0.35), (294.0, 0.12)):
        for detune in (0, 2 / SECONDS):
            f = whole(freq) + detune
            phase = rng.uniform(0, 2 * np.pi)
            out += level * np.sin(2 * np.pi * f * t + phase)
            out += 0.12 * level * np.sin(2 * np.pi * 2 * f * t + phase)
    out *= slow(rng, 2, 0.8, 1)
    air = shaped_noise(rng, times(pink, band(80, 600, 2)))
    return out / np.sqrt(np.mean(out**2)) + 0.12 * air


def night_crickets(rng):
    out = np.zeros(N)
    t_pulse = np.arange(int(RATE * 0.014)) / RATE
    pulse_env = np.hanning(len(t_pulse))

    def chirp(carrier: float, pulses: int) -> np.ndarray:
        gap = int(RATE * 0.009)
        length = pulses * (len(t_pulse) + gap)
        sound = np.zeros(length)
        for p in range(pulses):
            start = p * (len(t_pulse) + gap)
            sound[start:start + len(t_pulse)] = pulse_env * np.sin(
                2 * np.pi * carrier * t_pulse)
        return sound

    # Two near crickets that take turns, and a field of quieter ones.
    for carrier, rate, level in ((4300, 1.05, 0.5), (4850, 0.85, 0.32)):
        for at in spaced_times(rng, int(SECONDS * rate), 0.12):
            place(out, int(at), chirp(carrier * rng.uniform(0.995, 1.005), 3)
                  * level * rng.uniform(0.8, 1))
    for at in rng.integers(0, N, SECONDS * 10):
        place(out, int(at), chirp(rng.uniform(3800, 5600), int(rng.integers(2, 5)))
              * rng.uniform(0.03, 0.09))
    # Soften the carrier's edge, wrapped, so the chirps are round, not shrill.
    out = np.fft.irfft(np.fft.rfft(out) * band(None, 6500, 2)(FREQS), N)
    air = shaped_noise(rng, times(pink, band(60, 1200, 2))) * slow(rng, 2, 0.8, 1)
    return out + 0.1 * air


# id, maker, loudness in dB RMS. Tones carry further than noise, so the hum
# and the crickets sit lower to sound about as loud as the rest.
SOUNDS = [
    ('rain', rain, -22),
    ('waves', waves, -22),
    ('forest_wind', forest_wind, -23),
    ('fireplace', fireplace, -23),
    ('brown_noise', brown_noise, -22),
    ('soft_hum', soft_hum, -25),
    ('night_crickets', night_crickets, -28),
]


def finish(signal: np.ndarray, loudness_db: float) -> np.ndarray:
    # No DC, which would click at a stop, and nothing below hearing, which
    # only wastes a small speaker's travel. Wrapped, like everything else.
    signal = np.fft.irfft(np.fft.rfft(signal) * band(28, None, 4)(FREQS), N)
    signal *= 10 ** (loudness_db / 20) / np.sqrt(np.mean(signal**2))
    peak = np.max(np.abs(signal))
    ceiling = 10 ** (-1.5 / 20)
    if peak > ceiling:  # soft knee above the ceiling, nothing is clipped
        over = np.abs(signal) > ceiling * 0.8
        knee = ceiling * 0.8
        signal[over] = np.sign(signal[over]) * (
            knee + (ceiling - knee) * np.tanh((np.abs(signal[over]) - knee) / (ceiling - knee)))
    return signal


def write_wav(path: str, signal: np.ndarray) -> None:
    pcm = np.round(np.clip(signal, -1, 1) * 32767).astype('<i2')
    with wave.open(path, 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(pcm.tobytes())


def main() -> int:
    web = '--web' in sys.argv
    os.makedirs(WEB if web else OUT, exist_ok=True)
    manifest = {}
    with tempfile.TemporaryDirectory() as tmp:
        for index, (name, make, loudness) in enumerate(SOUNDS):
            rng = np.random.default_rng(20261226 + index)
            signal = finish(make(rng), loudness)
            wav = os.path.join(tmp, f'{name}.wav')
            # The encoder does not know the file is a loop and smears its first
            # and last block. So the loop goes in with PAD samples of itself
            # on either side, and the app plays frames PAD to PAD + N. As the
            # padded signal repeats every N samples, any N in a row are a
            # seamless loop, so a decoder that is a few samples early or late
            # still joins cleanly.
            write_wav(wav, np.concatenate([signal[-PAD:], signal, signal[:PAD]]))
            if web:
                # An MP3 begins some hundred frames late; the pad allows for that.
                mp3 = os.path.join(WEB, f'{name}.mp3')
                subprocess.run(
                    ['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-map_metadata', '-1',
                     '-c:a', 'libmp3lame', '-b:a', '56k', '-ac', '1', '-write_id3v2', '0', mp3],
                    check=True)
                print(f'{name:15s} {os.path.getsize(mp3) / 1024:6.0f} KB')
                continue
            ogg = os.path.join(OUT, f'{name}.ogg')
            subprocess.run(
                ['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-map_metadata', '-1',
                 '-c:a', 'libvorbis', '-q:a', '1', '-ac', '1', ogg],
                check=True)
            manifest[name] = {'frames': N, 'rate': RATE, 'pad': PAD}
            print(f'{name:15s} {os.path.getsize(ogg) / 1024:6.0f} KB')
    if web:
        return 0
    with open(os.path.join(os.path.dirname(__file__), 'sounds.json'), 'w') as f:
        json.dump(manifest, f, indent=2)
        f.write('\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
