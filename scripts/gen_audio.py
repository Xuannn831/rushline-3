#!/usr/bin/env python3
"""Procedural WAV asset generator for Rushline 3.

Uses only the Python standard library to synthesize 14 crisp, velocity-friendly
automotive, crash, environmental, and UI sound effects at 44100 Hz, 16-bit mono.
"""

import math
import os
import random
import struct
import wave

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "rush", "assets")


def write_wav(name: str, samples: list[float], target_peak: float = 0.72) -> tuple[float, float, float]:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    n = len(samples)
    if n == 0:
        raise ValueError(f"Empty sample buffer for {name}")
    # Remove DC offset
    mean = sum(samples) / n
    centered = [s - mean for s in samples]
    peak = max(abs(s) for s in centered) or 1.0
    scale = target_peak / peak
    scaled = [max(-0.98, min(0.98, s * scale)) for s in centered]
    pcm = struct.pack("<" + "h" * n, *(int(round(s * 32767.0)) for s in scaled))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm)
    final_peak = max(abs(s) for s in scaled)
    rms = math.sqrt(sum(s * s for s in scaled) / n)
    return n / SR, final_peak, rms


def apply_fade(buf: list[float], fade_in_s: float = 0.004, fade_out_s: float = 0.02) -> list[float]:
    n = len(buf)
    fi = min(n // 2, max(1, int(fade_in_s * SR)))
    fo = min(n // 2, max(1, int(fade_out_s * SR)))
    for i in range(fi):
        buf[i] *= 0.5 * (1.0 - math.cos(math.pi * i / fi))
    for i in range(fo):
        buf[n - 1 - i] *= 0.5 * (1.0 - math.cos(math.pi * i / fo))
    return buf


def make_seamless_loop(buf: list[float], xfade_s: float = 0.20) -> list[float]:
    """Fold tail into head with an equal-power crossfade so loop seam is clickless."""
    xf = min(len(buf) // 4, max(64, int(xfade_s * SR)))
    loop_len = len(buf) - xf
    out = buf[:loop_len]
    for i in range(xf):
        t = i / xf
        # Equal-power crossfade
        w_head = math.sin(0.5 * math.pi * t)
        w_tail = math.cos(0.5 * math.pi * t)
        out[i] = out[i] * w_head + buf[loop_len + i] * w_tail
    return out


class OnePoleLP:
    def __init__(self, cutoff_hz: float):
        self.y = 0.0
        self.set_cutoff(cutoff_hz)

    def set_cutoff(self, cutoff_hz: float):
        c = max(10.0, min(SR * 0.45, cutoff_hz))
        self.a = 1.0 - math.exp(-2.0 * math.pi * c / SR)

    def step(self, x: float) -> float:
        self.y += self.a * (x - self.y)
        return self.y


class OnePoleHP:
    def __init__(self, cutoff_hz: float):
        self.lp = OnePoleLP(cutoff_hz)

    def set_cutoff(self, cutoff_hz: float):
        self.lp.set_cutoff(cutoff_hz)

    def step(self, x: float) -> float:
        return x - self.lp.step(x)


class BiquadBP:
    def __init__(self, freq: float, q: float = 2.0):
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0
        self.set_params(freq, q)

    def set_params(self, freq: float, q: float = 2.0):
        f = max(20.0, min(SR * 0.45, freq))
        w0 = 2.0 * math.pi * f / SR
        alpha = math.sin(w0) / (2.0 * max(0.2, q))
        a0 = 1.0 + alpha
        self.b0 = alpha / a0
        self.b1 = 0.0
        self.b2 = -alpha / a0
        self.a1 = -2.0 * math.cos(w0) / a0
        self.a2 = (1.0 - alpha) / a0

    def step(self, x: float) -> float:
        y = self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2 - self.a1 * self.y1 - self.a2 * self.y2
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def gen_crash_thud() -> list[float]:
    rng = random.Random(101)
    dur = 0.56
    n = int(dur * SR)
    lp = OnePoleLP(240.0)
    lp2 = OnePoleLP(950.0)
    buf = [0.0] * n
    phase1 = 0.0
    phase2 = 0.0
    for i in range(n):
        t = i / SR
        # Rapid pitch drop sub-body punch
        f1 = 34.0 + 110.0 * math.exp(-t * 28.0)
        f2 = 68.0 + 165.0 * math.exp(-t * 36.0)
        phase1 += 2.0 * math.pi * f1 / SR
        phase2 += 2.0 * math.pi * f2 / SR
        env_sub = math.exp(-t * 6.8) * (1.0 - math.exp(-t * 320.0))
        env_hit = math.exp(-t * 24.0)
        noise = rng.uniform(-1.0, 1.0)
        low_noise = lp.step(noise) * math.exp(-t * 9.5)
        punch_noise = lp2.step(noise) * env_hit
        sig = (
            math.sin(phase1) * env_sub * 1.15
            + math.sin(phase2) * math.exp(-t * 12.0) * 0.45
            + low_noise * 1.65
            + punch_noise * 0.55
        )
        # Soft saturation for meaty impact weight
        buf[i] = math.tanh(sig * 1.35)
    return apply_fade(buf, 0.0015, 0.06)


def gen_crash_metal() -> list[float]:
    rng = random.Random(202)
    dur = 0.78
    n = int(dur * SR)
    bp1 = BiquadBP(1180.0, 2.6)
    bp2 = BiquadBP(2650.0, 3.2)
    hp = OnePoleHP(360.0)
    # Inharmonic metallic sheet/guardrail modes
    modes = [
        (312.0, 7.5, 0.38),
        (547.0, 8.8, 0.34),
        (863.0, 10.5, 0.30),
        (1295.0, 12.0, 0.25),
        (1890.0, 14.5, 0.20),
        (2740.0, 17.0, 0.16),
        (3610.0, 21.0, 0.11),
    ]
    phases = [rng.uniform(0, math.tau) for _ in modes]
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        noise = rng.uniform(-1.0, 1.0)
        crunch_env = math.exp(-t * 6.2) * (0.7 + 0.3 * math.sin(2.0 * math.pi * 43.0 * t))
        crunch = (bp1.step(noise) * 1.1 + bp2.step(noise) * 0.9) * crunch_env
        clang = 0.0
        fm = math.sin(2.0 * math.pi * 173.0 * t) * 1.8 * math.exp(-t * 16.0)
        for idx, (freq, decay, amp) in enumerate(modes):
            # Slight downward bend as panel buckles
            f = freq * (0.96 + 0.08 * math.exp(-t * 18.0))
            phases[idx] += math.tau * f / SR
            clang += math.sin(phases[idx] + fm * (idx % 3)) * math.exp(-t * decay) * amp
        transient = hp.step(noise) * math.exp(-t * 48.0) * 0.85
        buf[i] = math.tanh((clang * 0.85 + crunch * 0.95 + transient) * 1.2)
    return apply_fade(buf, 0.001, 0.09)


def gen_crash_debris() -> list[float]:
    rng = random.Random(303)
    dur = 0.95
    n = int(dur * SR)
    buf = [0.0] * n
    # Scatter 48 crisp micro-impacts (glass/plastic/gravel shards)
    for k in range(48):
        start_t = 0.015 + (rng.random() ** 1.45) * 0.72
        start_i = int(start_t * SR)
        shard_len = int(rng.uniform(0.018, 0.075) * SR)
        f1 = rng.uniform(1800.0, 6200.0)
        f2 = f1 * rng.uniform(1.31, 1.79)
        amp = rng.uniform(0.18, 0.65) * math.exp(-start_t * 2.1)
        decay = rng.uniform(35.0, 110.0)
        for j in range(shard_len):
            idx = start_i + j
            if idx >= n:
                break
            lt = j / SR
            e = math.exp(-lt * decay)
            ping = (
                math.sin(math.tau * f1 * lt) * 0.55
                + math.sin(math.tau * f2 * lt) * 0.35
                + rng.uniform(-0.55, 0.55)
            )
            buf[idx] += ping * e * amp
    hp = OnePoleHP(950.0)
    for i in range(n):
        t = i / SR
        wash = rng.uniform(-1.0, 1.0) * math.exp(-t * 4.5) * 0.16
        buf[i] = math.tanh(hp.step(buf[i] + wash) * 1.15)
    return apply_fade(buf, 0.003, 0.10)


def gen_scrape() -> list[float]:
    rng = random.Random(404)
    xf_s = 0.25
    dur = 1.80 + xf_s
    n = int(dur * SR)
    bp_hi = BiquadBP(2650.0, 3.8)
    bp_mid = BiquadBP(1240.0, 2.8)
    bp_grit = BiquadBP(620.0, 2.2)
    hp = OnePoleHP(420.0)
    buf = [0.0] * n
    ph1 = ph2 = ph3 = 0.0
    for i in range(n):
        t = i / SR
        mod = 0.78 + 0.22 * math.sin(math.tau * 3.5 * t) + 0.12 * math.sin(math.tau * 11.2 * t)
        pitch_wobble = 1.0 + 0.045 * math.sin(math.tau * 5.2 * t)
        noise = rng.uniform(-1.0, 1.0)
        # Metallic screech + gritty friction noise
        ph1 += math.tau * 1680.0 * pitch_wobble / SR
        ph2 += math.tau * 2390.0 * (2.0 - pitch_wobble) / SR
        ph3 += math.tau * 3410.0 * pitch_wobble / SR
        screech = (
            math.sin(ph1 + 0.7 * math.sin(ph2)) * 0.26
            + math.sin(ph2) * 0.18
            + math.sin(ph3) * 0.11
        ) * (0.45 + 0.55 * abs(noise))
        grind = (
            bp_hi.step(noise) * 1.35
            + bp_mid.step(noise) * 1.15
            + bp_grit.step(noise) * 0.75
        )
        sig = hp.step(grind * 0.85 + screech * 0.75) * mod
        buf[i] = math.tanh(sig * 1.3)
    return make_seamless_loop(buf, xf_s)


def gen_backfire() -> list[float]:
    rng = random.Random(505)
    dur = 0.34
    n = int(dur * SR)
    lp = OnePoleLP(780.0)
    bp = BiquadBP(340.0, 1.8)
    buf = [0.0] * n
    # Main pop + two trailing exhaust crackles
    pops = [(0.0, 1.0, 175.0, 28.0), (0.082, 0.52, 210.0, 42.0), (0.145, 0.34, 240.0, 52.0)]
    for i in range(n):
        t = i / SR
        sig = 0.0
        noise = rng.uniform(-1.0, 1.0)
        for p_t, p_amp, p_freq, p_dec in pops:
            lt = t - p_t
            if lt < 0.0:
                continue
            env = math.exp(-lt * p_dec) * (1.0 - math.exp(-lt * 650.0))
            boom_f = 58.0 + p_freq * math.exp(-lt * 40.0)
            crack = noise * math.exp(-lt * 75.0) * 1.15
            body = math.sin(math.tau * boom_f * lt) * env * 0.85
            tail = bp.step(noise) * math.exp(-lt * 20.0) * 0.65
            sig += (crack + body + tail) * p_amp
        buf[i] = math.tanh((lp.step(sig) * 0.6 + sig * 0.55) * 1.45)
    return apply_fade(buf, 0.0008, 0.035)


def gen_turbo() -> list[float]:
    rng = random.Random(606)
    xf_s = 0.25
    dur = 1.60 + xf_s
    n = int(dur * SR)
    bp_air = BiquadBP(3400.0, 2.4)
    hp = OnePoleHP(1300.0)
    buf = [0.0] * n
    ph1 = ph2 = ph3 = 0.0
    for i in range(n):
        t = i / SR
        # Smooth impeller whine + compressor rush
        flutter = 1.0 + 0.008 * math.sin(math.tau * 4.0 * t)
        ph1 += math.tau * 2180.0 * flutter / SR
        ph2 += math.tau * 4360.0 * flutter / SR
        ph3 += math.tau * 3270.0 * flutter / SR
        whine = (
            math.sin(ph1) * 0.42
            + math.sin(ph2) * 0.16
            + math.sin(ph3) * 0.09
        )
        air = hp.step(bp_air.step(rng.uniform(-1.0, 1.0))) * 0.95
        buf[i] = whine * 0.72 + air * 0.42
    return make_seamless_loop(buf, xf_s)


def gen_bov() -> list[float]:
    rng = random.Random(707)
    dur = 0.44
    n = int(dur * SR)
    bp = BiquadBP(2800.0, 3.0)
    hp = OnePoleHP(1200.0)
    buf = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        # Classic JDM/supercar "pshh-tu-tu-tu" compressor surge flutter
        env = math.exp(-t * 6.8) * (1.0 - math.exp(-t * 220.0))
        flutter = 0.52 + 0.48 * math.cos(math.tau * (19.0 - 6.0 * t) * t)
        # Stronger flutter after initial release burst
        mod = (1.0 if t < 0.055 else flutter) * env
        whistle_f = 1350.0 + 1650.0 * math.exp(-t * 8.0)
        ph += math.tau * whistle_f / SR
        if i % 32 == 0:
            bp.set_params(1600.0 + 2400.0 * math.exp(-t * 5.5), 2.4)
        noise = rng.uniform(-1.0, 1.0)
        hiss = hp.step(bp.step(noise)) * 1.45
        whistle = math.sin(ph) * 0.24 * math.exp(-t * 10.5)
        buf[i] = math.tanh((hiss + whistle) * mod * 1.35)
    return apply_fade(buf, 0.002, 0.045)


def gen_nitro_boom() -> list[float]:
    rng = random.Random(808)
    dur = 0.68
    n = int(dur * SR)
    lp = OnePoleLP(360.0)
    bp = BiquadBP(1100.0, 1.6)
    buf = [0.0] * n
    ph_sub = 0.0
    ph_jet = 0.0
    for i in range(n):
        t = i / SR
        # Deep ignition punch -> roaring plasma whoosh
        sub_f = 42.0 + 135.0 * math.exp(-t * 22.0)
        ph_sub += math.tau * sub_f / SR
        jet_f = 280.0 + 620.0 * (1.0 - math.exp(-t * 8.0))
        ph_jet += math.tau * jet_f / SR
        if i % 32 == 0:
            bp.set_params(520.0 + 1700.0 * math.exp(-abs(t - 0.12) * 5.5), 1.4)
        noise = rng.uniform(-1.0, 1.0)
        sub = math.sin(ph_sub) * math.exp(-t * 6.5) * 1.05
        roar_env = math.exp(-t * 3.8) * (1.0 - math.exp(-t * 38.0))
        roar = (bp.step(noise) * 1.25 + lp.step(noise) * 0.95) * roar_env
        shimmer = math.sin(ph_jet) * math.exp(-t * 7.5) * 0.22
        buf[i] = math.tanh((sub + roar + shimmer) * 1.25)
    return apply_fade(buf, 0.002, 0.07)


def gen_rumble() -> list[float]:
    rng = random.Random(909)
    xf_s = 0.20
    # Exact integer number of 25 Hz corrugation cycles over loop period (1.40s = 35 cycles)
    loop_s = 1.40
    dur = loop_s + xf_s
    n = int(dur * SR)
    lp = OnePoleLP(260.0)
    bp = BiquadBP(110.0, 1.9)
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        # Corrugated shoulder strip pulses at 25 Hz + 50 Hz overtone
        strip = (
            0.55 * math.sin(math.tau * 25.0 * t)
            + 0.35 * math.sin(math.tau * 50.0 * t + 0.4)
            + 0.22 * math.sin(math.tau * 75.0 * t)
        )
        pulse = max(0.0, math.sin(math.tau * 25.0 * t)) ** 2
        noise = rng.uniform(-1.0, 1.0)
        thrum = lp.step(noise) * (0.55 + 0.85 * pulse)
        body = bp.step(noise) * 0.55
        buf[i] = math.tanh((strip * 0.55 + thrum * 1.15 + body * 0.45) * 1.2)
    return make_seamless_loop(buf, xf_s)


def gen_joint() -> list[float]:
    rng = random.Random(1010)
    dur = 0.20
    n = int(dur * SR)
    lp = OnePoleLP(340.0)
    buf = [0.0] * n
    # Front axle then rear axle double "ba-dump" spaced 58ms apart
    hits = [(0.0, 1.0, 128.0), (0.058, 0.86, 112.0)]
    for i in range(n):
        t = i / SR
        sig = 0.0
        noise = rng.uniform(-1.0, 1.0)
        for h_t, h_amp, h_f in hits:
            lt = t - h_t
            if lt < 0.0:
                continue
            env = math.exp(-lt * 46.0) * (1.0 - math.exp(-lt * 500.0))
            f = 52.0 + h_f * math.exp(-lt * 48.0)
            thump = math.sin(math.tau * f * lt) * env * 0.95
            slap = lp.step(noise) * math.exp(-lt * 65.0) * 0.85
            sig += (thump + slap) * h_amp
        buf[i] = math.tanh(sig * 1.35)
    return apply_fade(buf, 0.001, 0.025)


def gen_whoosh() -> list[float]:
    rng = random.Random(1111)
    dur = 0.48
    n = int(dur * SR)
    bp = BiquadBP(850.0, 1.8)
    lp = OnePoleLP(180.0)
    buf = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        # Asymmetric Doppler pass-by bell curve peaking at u ~ 0.42
        env = math.sin(math.pi * (u ** 0.78)) ** 1.65
        doppler_f = 960.0 * (0.28 + 0.72 * math.exp(-u * 3.2))
        if i % 24 == 0:
            bp.set_params(doppler_f, 1.7)
        ph += math.tau * (doppler_f * 0.36) / SR
        noise = rng.uniform(-1.0, 1.0)
        air = bp.step(noise) * 1.45 + lp.step(noise) * 0.75
        tone = math.sin(ph) * 0.14
        buf[i] = math.tanh((air + tone) * env * 1.3)
    return apply_fade(buf, 0.005, 0.035)


def gen_ui_bank() -> list[float]:
    dur = 0.58
    n = int(dur * SR)
    buf = [0.0] * n
    # Bright Forza-style ascending crystalline triad (C5 -> E5 -> G5 -> C6)
    notes = [
        (0.000, 523.25, 0.36, 7.5),
        (0.055, 659.25, 0.38, 7.0),
        (0.110, 783.99, 0.42, 6.2),
        (0.165, 1046.50, 0.50, 5.2),
    ]
    for i in range(n):
        t = i / SR
        sig = 0.0
        for st, freq, amp, dec in notes:
            lt = t - st
            if lt < 0.0:
                continue
            env = math.exp(-lt * dec) * (1.0 - math.exp(-lt * 420.0))
            fm = math.sin(math.tau * freq * 2.0 * lt) * 0.55 * math.exp(-lt * 14.0)
            sig += (
                math.sin(math.tau * freq * lt + fm) * 0.75
                + math.sin(math.tau * freq * 2.0 * lt) * 0.25 * math.exp(-lt * 10.0)
            ) * env * amp
        buf[i] = math.tanh(sig * 1.1)
    return apply_fade(buf, 0.002, 0.06)


def gen_ui_break() -> list[float]:
    rng = random.Random(1313)
    dur = 0.44
    n = int(dur * SR)
    lp = OnePoleLP(900.0)
    buf = [0.0] * n
    ph1 = ph2 = 0.0
    for i in range(n):
        t = i / SR
        # Clean descending power-down / break drop
        f1 = 290.0 * math.exp(-t * 3.1) + 75.0
        f2 = 415.0 * math.exp(-t * 3.6) + 92.0
        ph1 += math.tau * f1 / SR
        ph2 += math.tau * f2 / SR
        env = math.exp(-t * 6.2) * (1.0 - math.exp(-t * 280.0))
        buzz = lp.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 14.0) * 0.32
        sig = (math.sin(ph1) * 0.55 + math.sin(ph2) * 0.35 + buzz) * env
        buf[i] = math.tanh(sig * 1.25)
    return apply_fade(buf, 0.002, 0.05)


def gen_ui_buy() -> list[float]:
    rng = random.Random(1414)
    dur = 0.64
    n = int(dur * SR)
    hp = OnePoleHP(1600.0)
    buf = [0.0] * n
    # Mechanical latch click + rewarding harmonic confirmation chord (G5 -> D6)
    notes = [
        (0.032, 587.33, 0.35, 6.8),
        (0.032, 880.00, 0.30, 7.2),
        (0.115, 783.99, 0.42, 5.4),
        (0.115, 1174.66, 0.44, 5.0),
        (0.115, 1567.98, 0.24, 6.2),
    ]
    for i in range(n):
        t = i / SR
        # Crisp metallic click at t=0
        click = (
            hp.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 180.0) * 0.48
            + math.sin(math.tau * 2200.0 * t) * math.exp(-t * 140.0) * 0.28
        )
        sig = click
        for st, freq, amp, dec in notes:
            lt = t - st
            if lt < 0.0:
                continue
            env = math.exp(-lt * dec) * (1.0 - math.exp(-lt * 460.0))
            fm = math.sin(math.tau * freq * 3.0 * lt) * 0.4 * math.exp(-lt * 16.0)
            sig += math.sin(math.tau * freq * lt + fm) * env * amp
        buf[i] = math.tanh(sig * 1.1)
    return apply_fade(buf, 0.001, 0.07)


GENERATORS = [
    ("crash_thud.wav", gen_crash_thud, 0.76),
    ("crash_metal.wav", gen_crash_metal, 0.74),
    ("crash_debris.wav", gen_crash_debris, 0.70),
    ("scrape.wav", gen_scrape, 0.68),
    ("backfire.wav", gen_backfire, 0.76),
    ("turbo.wav", gen_turbo, 0.62),
    ("bov.wav", gen_bov, 0.72),
    ("nitro_boom.wav", gen_nitro_boom, 0.76),
    ("rumble.wav", gen_rumble, 0.70),
    ("joint.wav", gen_joint, 0.74),
    ("whoosh.wav", gen_whoosh, 0.72),
    ("ui_bank.wav", gen_ui_bank, 0.70),
    ("ui_break.wav", gen_ui_break, 0.70),
    ("ui_buy.wav", gen_ui_buy, 0.70),
]


def main():
    print(f"Generating {len(GENERATORS)} procedural WAV assets in {OUT_DIR}...")
    for name, fn, pk in GENERATORS:
        dur, peak, rms = write_wav(name, fn(), pk)
        print(f"  {name:<18} dur={dur:.3f}s  peak={peak:.3f}  rms={rms:.3f}")
    print("Done.")


if __name__ == "__main__":
    main()
