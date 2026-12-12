"""Procedural zero-dependency campus soundscape synthesizer for Languang Campus v4.0.0.

Generates lightweight 16-bit mono 22050 Hz WAV files (< 1.6 MB total) in <audio_out_dir>:
  - 5 surface footsteps: step_granite, step_track, step_grass, step_asphalt, step_indoor
  - 3 seamless ambient loops: amb_breeze, amb_birds, amb_rain
  - 5 interactive SFX: school_bell, door_open, ball_bounce, ball_swish, discover_chime
"""
import math
import sys
import wave
from pathlib import Path

import numpy as np

SR = 22050


def write_wav(path: Path, samples: np.ndarray) -> None:
    clipped = np.clip(samples, -0.98, 0.98)
    pcm = (clipped * 32767.0).astype('<i2')
    with wave.open(str(path), 'wb') as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def moving_avg(x: np.ndarray, k: int) -> np.ndarray:
    if k <= 1:
        return x
    kernel = np.ones(k, dtype=np.float64) / float(k)
    return np.convolve(x, kernel, mode='same')


def pink_noise(rng: np.random.Generator, n: int) -> np.ndarray:
    w = rng.standard_normal(n)
    b0 = moving_avg(w, 3) * 0.4
    b1 = moving_avg(w, 11) * 0.35
    b2 = moving_avg(w, 37) * 0.25
    out = b0 + b1 + b2
    return out / (np.max(np.abs(out)) + 1e-6)


def make_loop(x: np.ndarray, fade_sec: float = 0.25) -> np.ndarray:
    fade = min(int(SR * fade_sec), len(x) // 4)
    if fade <= 0:
        return x
    alpha = np.linspace(0.0, 1.0, fade)
    out = x.copy()
    out[:fade] = x[:fade] * alpha + x[-fade:] * (1.0 - alpha)
    return out[:len(x) - fade]


def gen_footsteps(out_dir: Path, rng: np.random.Generator) -> None:
    # 1. Granite plaza stone click + low heel thump
    t = np.linspace(0, 0.16, int(SR * 0.16), endpoint=False)
    click = pink_noise(rng, len(t)) * np.exp(-t * 58.0) * 0.55
    thump = np.sin(2 * np.pi * (145 * np.exp(-t * 22.0) + 68) * t) * np.exp(-t * 36.0) * 0.45
    write_wav(out_dir / 'step_granite.wav', (click + thump) * 0.72)

    # 2. Tartan rubber running track damped bounce
    t = np.linspace(0, 0.18, int(SR * 0.18), endpoint=False)
    grit = moving_avg(rng.standard_normal(len(t)), 5) * np.exp(-t * 38.0) * 0.35
    rubber = np.sin(2 * np.pi * (105 * np.exp(-t * 14.0) + 52) * t) * np.exp(-t * 26.0) * 0.65
    write_wav(out_dir / 'step_track.wav', (grit + rubber) * 0.75)

    # 3. Grass soft swish/rustle
    t = np.linspace(0, 0.22, int(SR * 0.22), endpoint=False)
    raw = rng.standard_normal(len(t))
    band = moving_avg(raw, 2) - moving_avg(raw, 14)
    env = np.sin(np.pi * t / 0.22) ** 1.4
    write_wav(out_dir / 'step_grass.wav', band * env * 0.55)

    # 4. Asphalt crisp grit scuff
    t = np.linspace(0, 0.17, int(SR * 0.17), endpoint=False)
    grit = (rng.standard_normal(len(t)) - moving_avg(rng.standard_normal(len(t)), 6)) * np.exp(-t * 44.0) * 0.42
    body = np.sin(2 * np.pi * 120 * t) * np.exp(-t * 34.0) * 0.38
    write_wav(out_dir / 'step_asphalt.wav', (grit + body) * 0.68)

    # 5. Indoor terrazzo subtle resonant tap
    t = np.linspace(0, 0.21, int(SR * 0.21), endpoint=False)
    tap = np.sin(2 * np.pi * 240 * t) * np.exp(-t * 48.0) * 0.40
    tap += np.sin(2 * np.pi * 510 * t) * np.exp(-t * 65.0) * 0.22
    tail = moving_avg(rng.standard_normal(len(t)), 4) * np.exp(-t * 18.0) * 0.18
    write_wav(out_dir / 'step_indoor.wav', (tap + tail) * 0.68)


def gen_ambience(out_dir: Path, rng: np.random.Generator) -> None:
    dur = 3.6
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)

    # Breeze loop
    base_wind = moving_avg(pink_noise(rng, n), 18)
    swell = 0.65 + 0.35 * np.sin(2 * np.pi * t / (dur - 0.25))
    breeze = make_loop(base_wind * swell * 0.28, 0.30)
    write_wav(out_dir / 'amb_breeze.wav', breeze)

    # Distant birds + airy air loop
    air = moving_avg(pink_noise(rng, n), 24) * 0.08
    for start_t, f0, f1 in [(0.45, 2900, 3850), (0.62, 3100, 4100), (1.75, 2550, 3400), (2.55, 3300, 2750)]:
        i0 = int(start_t * SR)
        ln = int(0.11 * SR)
        if i0 + ln < n:
            ct = np.linspace(0, 0.11, ln, endpoint=False)
            freq = f0 + (f1 - f0) * np.sin(np.pi * ct / 0.11)
            phase = 2 * np.pi * np.cumsum(freq) / SR
            env = np.sin(np.pi * ct / 0.11) ** 1.6
            air[i0:i0 + ln] += np.sin(phase) * env * 0.12
    write_wav(out_dir / 'amb_birds.wav', make_loop(air, 0.30))

    # Steady rain patter loop
    rain_bed = moving_avg(pink_noise(rng, n), 4) * 0.28
    rain_hiss = (rng.standard_normal(n) - moving_avg(rng.standard_normal(n), 3)) * 0.08
    drops = np.zeros(n)
    for idx in rng.integers(0, n - 400, size=75):
        dt = np.linspace(0, 0.015, 330, endpoint=False)
        drops[idx:idx + 330] += np.sin(2 * np.pi * rng.uniform(900, 2400) * dt) * np.exp(-dt * 260) * 0.07
    write_wav(out_dir / 'amb_rain.wav', make_loop(rain_bed + rain_hiss + drops, 0.30))


def gen_sfx(out_dir: Path, rng: np.random.Generator) -> None:
    # Classic school bell chime (Westminster 4-note pleasant campus chime)
    dur = 2.6
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    bell = np.zeros_like(t)
    notes = [(0.0, 659.25), (0.48, 587.33), (0.96, 523.25), (1.44, 392.00)]
    for t0, f in notes:
        mask = t >= t0
        dt = t[mask] - t0
        tone = (
            np.sin(2 * np.pi * f * dt) * 0.55
            + np.sin(2 * np.pi * f * 2.0 * dt) * 0.25 * np.exp(-dt * 3.5)
            + np.sin(2 * np.pi * f * 3.0 * dt) * 0.12 * np.exp(-dt * 6.0)
        ) * np.exp(-dt * 2.1) * (1.0 - np.exp(-dt * 95.0))
        bell[mask] += tone
    write_wav(out_dir / 'school_bell.wav', bell * 0.52)

    # Door latch click + smooth swing whoosh
    t = np.linspace(0, 0.42, int(SR * 0.42), endpoint=False)
    latch = np.sin(2 * np.pi * 680 * t) * np.exp(-t * 95.0) * 0.45
    whoosh = moving_avg(pink_noise(rng, len(t)), 10) * np.sin(np.pi * t / 0.42) * 0.32
    write_wav(out_dir / 'door_open.wav', latch + whoosh)

    # Basketball hollow rubber bounce
    t = np.linspace(0, 0.28, int(SR * 0.28), endpoint=False)
    bounce = (
        np.sin(2 * np.pi * (165 * np.exp(-t * 16.0) + 92) * t) * np.exp(-t * 16.0) * 0.72
        + pink_noise(rng, len(t)) * np.exp(-t * 65.0) * 0.22
    )
    write_wav(out_dir / 'ball_bounce.wav', bounce * 0.85)

    # Basketball net swish
    t = np.linspace(0, 0.36, int(SR * 0.36), endpoint=False)
    swish = (rng.standard_normal(len(t)) - moving_avg(rng.standard_normal(len(t)), 6))
    swish *= (np.exp(-((t - 0.10) ** 2) / 0.003) * 0.65 + np.exp(-((t - 0.22) ** 2) / 0.005) * 0.42)
    write_wav(out_dir / 'ball_swish.wav', swish * 0.65)

    # Discovery landmark chime (C5 -> G5 airy bell)
    t = np.linspace(0, 0.65, int(SR * 0.65), endpoint=False)
    chime = np.sin(2 * np.pi * 523.25 * t) * np.exp(-t * 6.5) * 0.45
    m2 = t >= 0.14
    dt2 = t[m2] - 0.14
    chime[m2] += np.sin(2 * np.pi * 783.99 * dt2) * np.exp(-dt2 * 5.2) * 0.48
    write_wav(out_dir / 'discover_chime.wav', chime)


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit('Usage: python3 gen_audio.py <audio_out_dir>')
    out_dir = Path(sys.argv[1]).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261213)
    gen_footsteps(out_dir, rng)
    gen_ambience(out_dir, rng)
    gen_sfx(out_dir, rng)
    total_kb = sum(f.stat().st_size for f in out_dir.glob('*.wav')) / 1024.0
    print(f'Generated {len(list(out_dir.glob("*.wav")))} campus WAV files in {out_dir} ({total_kb:.1f} KB total)')


if __name__ == '__main__':
    main()
