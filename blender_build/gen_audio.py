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

    # Patrol security EV short two-tone chirp siren
    t = np.linspace(0, 0.90, int(SR * 0.90), endpoint=False)
    f_sir = 780.0 + 260.0 * np.sin(2 * np.pi * 2.22 * t)
    siren = np.sin(2 * np.pi * np.cumsum(f_sir) / SR) * np.sin(np.pi * t / 0.90) ** 0.35 * 0.42
    write_wav(out_dir / 'siren_patrol.wav', siren)

    # Nitro boost ignition whoosh
    t = np.linspace(0, 0.75, int(SR * 0.75), endpoint=False)
    jet = moving_avg(pink_noise(rng, len(t)), 3) * (1.0 - np.exp(-t * 28.0)) * np.exp(-t * 2.8)
    sub = np.sin(2 * np.pi * (85.0 + 180.0 * t) * t) * np.exp(-t * 3.4) * 0.48
    write_wav(out_dir / 'nitro_whoosh.wav', (jet * 0.65 + sub) * 0.85)

    # GTA Crest / Cash pickup metallic coin triple-chime
    t = np.linspace(0, 0.55, int(SR * 0.55), endpoint=False)
    coin = np.zeros_like(t)
    for ts, fq in ((0.0, 987.77), (0.09, 1318.51), (0.18, 1567.98)):
        mk = t >= ts
        dt_c = t[mk] - ts
        coin[mk] += (np.sin(2 * np.pi * fq * dt_c) + 0.35 * np.sin(2 * np.pi * fq * 2.0 * dt_c)) * np.exp(-dt_c * 9.5) * 0.36
    write_wav(out_dir / 'cash_pickup.wav', coin)
    write_wav(out_dir / 'sfx_cash.wav', coin)

    # Pay 'n' Spray pneumatic paint spray hiss
    t = np.linspace(0, 1.35, int(SR * 1.35), endpoint=False)
    raw_spray = rng.standard_normal(len(t))
    spray = (moving_avg(raw_spray, 2) - moving_avg(raw_spray, 9))
    pulse = (np.sin(np.pi * np.clip(t / 0.55, 0.0, 1.0)) ** 0.7 + np.sin(np.pi * np.clip((t - 0.62) / 0.65, 0.0, 1.0)) ** 0.7)
    rattle = np.sin(2 * np.pi * 420.0 * t) * np.exp(-t * 14.0) * 0.14
    write_wav(out_dir / 'sfx_spray.wav', (spray * pulse * 0.75 + rattle) * 0.78)

    # Veloce Launch Control exhaust backfire pop + tire chirp
    t = np.linspace(0, 0.52, int(SR * 0.52), endpoint=False)
    pop = moving_avg(pink_noise(rng, len(t)), 2) * np.exp(-t * 24.0) * 0.65
    pop += np.sin(2 * np.pi * (140.0 * np.exp(-t * 18.0) + 55.0) * t) * np.exp(-t * 15.0) * 0.55
    chirp = np.sin(2 * np.pi * (1350.0 + 480.0 * t) * t) * np.exp(-((t - 0.14) ** 2) / 0.004) * 0.28
    write_wav(out_dir / 'sfx_launch.wav', (pop + chirp) * 0.82)


def _synth_chord_loop(bpm: float, bars: int, chords: list, rng: np.random.Generator, mode: str) -> np.ndarray:
    beat_sec = 60.0 / bpm
    bar_sec = beat_sec * 4.0
    dur = bar_sec * bars
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    out = np.zeros(n, dtype=np.float64)

    for b_idx, notes in enumerate(chords):
        i0 = int(b_idx * bar_sec * SR)
        i1 = int((b_idx + 1) * bar_sec * SR)
        tb = np.linspace(0, bar_sec, max(1, i1 - i0), endpoint=False)
        env = np.exp(-tb * (0.45 if mode != 'synthwave' else 0.9)) * (1.0 - np.exp(-tb * 45.0))
        seg = np.zeros_like(tb)
        for fq in notes:
            seg += np.sin(2 * np.pi * fq * tb) * 0.16 + np.sin(2 * np.pi * fq * 2.0 * tb) * 0.05
        out[i0:i0 + len(tb)] += seg * env

        # Rhythmic groove / bassline
        root_f = notes[0] * 0.5
        steps = 8 if mode in ('gfunk', 'synthwave') else 4
        step_sec = bar_sec / steps
        for st in range(steps):
            si0 = i0 + int(st * step_sec * SR)
            slen = min(n - si0, int(step_sec * 0.85 * SR))
            if slen <= 16:
                continue
            ts = np.linspace(0, slen / SR, slen, endpoint=False)
            if mode == 'gfunk':
                # Classic West-Coast sub-bass + high whistle lead
                out[si0:si0 + slen] += np.sin(2 * np.pi * root_f * ts) * np.exp(-ts * 4.5) * 0.34
                if st in (0, 2, 3, 5, 6):
                    whistle_f = notes[-1] * (4.0 if st % 2 == 0 else 3.0)
                    out[si0:si0 + slen] += np.sin(2 * np.pi * whistle_f * ts + 1.5 * np.sin(2 * np.pi * 6.0 * ts)) * np.sin(np.pi * ts / (slen / SR)) * 0.12
            elif mode == 'synthwave':
                mult = 2.0 if st % 2 == 1 else 1.0
                out[si0:si0 + slen] += np.tanh(2.2 * np.sin(2 * np.pi * root_f * mult * ts)) * np.exp(-ts * 7.5) * 0.28
            else:
                out[si0:si0 + slen] += np.sin(2 * np.pi * root_f * ts) * np.exp(-ts * 3.5) * 0.22

    # Crisp kick & snare drum pulse
    total_beats = bars * 4
    for bt in range(total_beats):
        bi0 = int(bt * beat_sec * SR)
        if bt % 2 == 0:
            klen = min(n - bi0, int(0.14 * SR))
            tk = np.linspace(0, klen / SR, klen, endpoint=False)
            out[bi0:bi0 + klen] += np.sin(2 * np.pi * (120.0 * np.exp(-tk * 24.0) + 46.0) * tk) * np.exp(-tk * 18.0) * 0.42
        else:
            slen = min(n - bi0, int(0.11 * SR))
            ts = np.linspace(0, slen / SR, slen, endpoint=False)
            out[bi0:bi0 + slen] += moving_avg(rng.standard_normal(slen), 3) * np.exp(-ts * 26.0) * (0.18 if mode == 'night' else 0.32)

    return make_loop(out * 0.80, 0.18)


def gen_radio_stations(out_dir: Path, rng: np.random.Generator) -> None:
    write_wav(out_dir / 'radio_campus_lofi.wav', _synth_chord_loop(
        82.0, 4, [[261.63, 329.63, 392.00, 493.88], [220.00, 261.63, 329.63, 392.00], [174.61, 220.00, 261.63, 329.63], [196.00, 246.94, 293.66, 392.00]], rng, 'lofi'))
    write_wav(out_dir / 'radio_sa_gfunk.wav', _synth_chord_loop(
        92.0, 4, [[146.83, 220.00, 261.63, 329.63], [146.83, 220.00, 261.63, 349.23], [130.81, 196.00, 233.08, 293.66], [146.83, 220.00, 261.63, 329.63]], rng, 'gfunk'))
    write_wav(out_dir / 'radio_night_study.wav', _synth_chord_loop(
        76.0, 4, [[246.94, 293.66, 369.99, 440.00], [220.00, 261.63, 329.63, 440.00], [196.00, 246.94, 293.66, 369.99], [164.81, 246.94, 293.66, 392.00]], rng, 'night'))
    write_wav(out_dir / 'radio_synthwave.wav', _synth_chord_loop(
        118.0, 4, [[164.81, 246.94, 329.63, 392.00], [130.81, 196.00, 261.63, 329.63], [146.83, 220.00, 293.66, 349.23], [123.47, 196.00, 246.94, 369.99]], rng, 'synthwave'))
    # v6.0.0 FM 1986 Vice City 80s Pop-Synthwave & FM 99.2 Veloce Dubai Night Drive
    write_wav(out_dir / 'radio_vice_80s.wav', _synth_chord_loop(
        114.0, 4, [[220.00, 261.63, 329.63, 440.00], [174.61, 220.00, 261.63, 349.23], [196.00, 246.94, 293.66, 392.00], [164.81, 207.65, 246.94, 329.63]], rng, 'synthwave'))
    write_wav(out_dir / 'radio_veloce_night.wav', _synth_chord_loop(
        124.0, 4, [[130.81, 196.00, 261.63, 392.00], [155.56, 233.08, 311.13, 466.16], [116.54, 174.61, 233.08, 349.23], [138.59, 207.65, 277.18, 415.30]], rng, 'gfunk'))


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit('Usage: python3 gen_audio.py <audio_out_dir>')
    out_dir = Path(sys.argv[1]).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261213)
    gen_footsteps(out_dir, rng)
    gen_ambience(out_dir, rng)
    gen_sfx(out_dir, rng)
    gen_radio_stations(out_dir, rng)
    total_kb = sum(f.stat().st_size for f in out_dir.glob('*.wav')) / 1024.0
    print(f'Generated {len(list(out_dir.glob("*.wav")))} campus WAV files in {out_dir} ({total_kb:.1f} KB total)')


if __name__ == '__main__':
    main()
