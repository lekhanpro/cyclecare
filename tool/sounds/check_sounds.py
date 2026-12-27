"""Checks the Relax sounds as the app will hear them: decoded from the OGG files.

    python3 -I tool/sounds/check_sounds.py

For each loop: length, mono, level, peak, DC, the loop join, and the spectrum
in octaves. Exits with 1 when something is out of bounds.

The join test plays the end into the start and compares the step and the
high-frequency energy there with the rest of the loop. A click is a burst of
energy above 6 kHz in a few milliseconds, so it would stand far above the
loop's own spread. The continuation test compares the frames after the loop
in the file (the encoder's own continuation) with the loop's first frames.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SOUNDS = os.path.join(ROOT, 'assets', 'sounds')
LIMIT_BYTES = 3 * 1024 * 1024
OCTAVES = [31, 63, 125, 250, 500, 1000, 2000, 4000, 8000]


def decode(path: str, rate: int) -> np.ndarray:
    raw = subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-i', path, '-f', 'f32le', '-ac', '1',
         '-ar', str(rate), '-'],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype='<f4').astype(np.float64)


def high_pass_energy(x: np.ndarray, rate: int, window: int) -> np.ndarray:
    """Energy above 6 kHz in windows of [window] samples."""
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    spectrum[f < 6000] = 0
    high = np.fft.irfft(spectrum, len(x))
    usable = len(high) // window * window
    return (high[:usable] ** 2).reshape(-1, window).mean(axis=1)


def check(name: str, frames: int, rate: int, pad: int) -> list[str]:
    problems = []
    decoded = decode(os.path.join(SOUNDS, f'{name}.ogg'), rate)
    if len(decoded) != frames + 2 * pad:
        problems.append(f'{len(decoded)} frames decoded, {frames + 2 * pad} expected')
    # What the app plays: the loop between the two pads.
    x = decoded[pad:pad + frames]
    seconds = len(x) / rate
    if not 20 <= seconds <= 30:
        problems.append(f'{seconds:.1f} s long')
    rms_db = 20 * np.log10(np.sqrt(np.mean(x**2)))
    peak_db = 20 * np.log10(np.max(np.abs(x)))
    dc = abs(x.mean())
    if peak_db > -0.5:
        problems.append(f'peak {peak_db:.1f} dBFS')
    if dc > 1e-3:
        problems.append(f'DC {dc:.4f}')

    # The join: the step from the last sample to the first, against every
    # other step in the loop.
    steps = np.abs(np.diff(x))
    join_step = abs(x[0] - x[-1])
    step_rank = (steps < join_step).mean()
    # High-frequency energy in 4 ms windows, the loop rotated so the join
    # sits in the middle of one window.
    window = int(rate * 0.004)
    rotated = np.roll(x, len(x) // 2 - (len(x) // 2) % window + window // 2)
    energy = high_pass_energy(rotated, rate, window)
    join_window = (len(x) // 2) // window
    near = energy[join_window - 1:join_window + 2].max()
    spread = np.percentile(energy, 99.9) + 1e-15
    join_ratio = near / spread
    if step_rank > 0.999:
        problems.append(f'join step larger than {step_rank:.2%} of steps')
    if join_ratio > 1.0:
        problems.append(f'high-frequency burst at the join, {join_ratio:.2f} x the 99.9th percentile')
    # The pad after the loop is the start of the loop again. Played from the
    # file, the end runs into it; played by the app, the end runs into frame
    # pad. If the two match, the app's join is the sound the encoder made in
    # the middle of a file, which is no join at all.
    span = min(pad, 2048)
    after = decoded[pad + frames:pad + frames + span]
    start = decoded[pad:pad + span]
    residual_db = 10 * np.log10(np.mean((after - start) ** 2) / np.mean(start**2) + 1e-15)
    if residual_db > -12:
        problems.append(f'loop start differs from its continuation by {residual_db:.1f} dB')

    spectrum = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / rate)
    total = spectrum.sum()
    bands = []
    for low in OCTAVES:
        share = spectrum[(f >= low / np.sqrt(2)) & (f < low * np.sqrt(2))].sum() / total
        bands.append(f'{10 * np.log10(share + 1e-12):6.1f}')
    above = spectrum[f > 12000].sum() / total
    if above > 0.05:
        problems.append(f'{above:.1%} of the energy above 12 kHz')
    sub = spectrum[f < 20].sum() / total
    if sub > 0.01:
        problems.append(f'{sub:.1%} of the energy below 20 Hz')

    print(f'{name:15s} {seconds:4.1f} s  rms {rms_db:6.1f}  peak {peak_db:5.1f}  '
          f'join step rank {step_rank:6.1%}  join hf {join_ratio:4.2f}  '
          f'continuation {residual_db:6.1f} dB  '
          f'octaves {" ".join(bands)}  {"ok" if not problems else "; ".join(problems)}')
    return problems


def main() -> int:
    with open(os.path.join(HERE, 'sounds.json')) as f:
        manifest = json.load(f)
    print('octaves (dB share):', ' '.join(f'{o:>6}' for o in OCTAVES))
    failed = False
    total = 0
    for name, info in manifest.items():
        total += os.path.getsize(os.path.join(SOUNDS, f'{name}.ogg'))
        failed |= bool(check(name, info['frames'], info['rate'], info['pad']))
    print(f'together {total / 1024:.0f} KB of {LIMIT_BYTES / 1024:.0f} KB allowed')
    if total > LIMIT_BYTES:
        failed = True
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
