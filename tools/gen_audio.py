#!/usr/bin/env python3
"""UFU procedural audio studio.

Generates the complete bundled audio pack (stadium ambience, crowd reactions,
chants, referee whistles, ball impacts, weather loop and the menu theme) from
scratch using only the Python standard library, so every sound is original,
license-free and reproducible. Output: 16-bit stereo WAV at 44.1 kHz placed in
godot/assets/audio/.
"""

import array
import math
import os
import random
import sys
import wave

SR = 44100
TAU = math.pi * 2.0
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "audio"))


# ----------------------------------------------------------------- helpers

def new_buf(seconds):
    return array.array("f", [0.0]) * int(seconds * SR)


def new_list(n):
    return array.array("f", [0.0]) * n


def write_wav(name, left, right=None, peak=0.9):
    os.makedirs(OUT, exist_ok=True)
    if right is None:
        right = left
    n = min(len(left), len(right))
    m = 0.0001
    for i in range(n):
        a = abs(left[i])
        b = abs(right[i])
        if a > m:
            m = a
        if b > m:
            m = b
    scale = peak / m
    path = os.path.join(OUT, name)
    data = array.array("h", [0]) * (n * 2)
    j = 0
    for i in range(n):
        l = left[i] * scale
        r = right[i] * scale
        # Gentle soft limiter keeps transients punchy without clipping.
        if l > 0.95:
            l = 0.95 + (l - 0.95) * 0.25
        elif l < -0.95:
            l = -0.95 + (l + 0.95) * 0.25
        if r > 0.95:
            r = 0.95 + (r - 0.95) * 0.25
        elif r < -0.95:
            r = -0.95 + (r + 0.95) * 0.25
        data[j] = int(max(-1.0, min(1.0, l)) * 32767)
        data[j + 1] = int(max(-1.0, min(1.0, r)) * 32767)
        j += 2
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    size_mb = os.path.getsize(path) / (1024.0 * 1024.0)
    print("  wrote %-26s %6.2f s  %5.1f MB" % (name, n / SR, size_mb), flush=True)


def biquad(x, kind, freq, q=0.707, gain_db=0.0):
    n = len(x)
    y = array.array("f", [0.0]) * n
    w0 = TAU * min(freq, SR * 0.45) / SR
    cw = math.cos(w0)
    sw = math.sin(w0)
    alpha = sw / (2.0 * q)
    a0 = 1.0 + alpha
    if kind == "lp":
        b0 = (1.0 - cw) * 0.5
        b1 = 1.0 - cw
        b2 = (1.0 - cw) * 0.5
    elif kind == "hp":
        b0 = (1.0 + cw) * 0.5
        b1 = -(1.0 + cw)
        b2 = (1.0 + cw) * 0.5
    elif kind == "bp":
        b0 = alpha
        b1 = 0.0
        b2 = -alpha
    else:  # notch
        b0 = 1.0
        b1 = -2.0 * cw
        b2 = 1.0
    b0 /= a0
    b1 /= a0
    b2 /= a0
    a1 = (-2.0 * cw) / a0
    a2 = (1.0 - alpha) / a0
    x1 = x2 = y1 = y2 = 0.0
    for i in range(n):
        xi = x[i]
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = xi
        y2 = y1
        y1 = yi
        y[i] = yi
    return y


def white(n, rng):
    return array.array("f", (rng.uniform(-1.0, 1.0) for _ in range(n)))


def brown(n, rng, leak=0.996):
    out = new_list(n)
    v = 0.0
    for i in range(n):
        v = v * leak + rng.uniform(-1.0, 1.0) * 0.08
        out[i] = v
    return out


def mix_into(dst, src, start, gain=1.0, pan=0.0):
    """Mix mono `src` into stereo buffers `dst` = [left, right]."""
    n = len(dst[0])
    gl = gain * math.sqrt(max(0.0, 0.5 * (1.0 - pan)))
    gr = gain * math.sqrt(max(0.0, 0.5 * (1.0 + pan)))
    s = int(start)
    j = 0
    end = len(src)
    if s < 0:
        j = -s
        s = 0
    while j < end and s < n:
        v = src[j]
        dst[0][s] += v * gl
        dst[1][s] += v * gr
        j += 1
        s += 1


def crossfade_loop(left, right, xf_sec):
    """Fold the tail of a longer render into its head for a seamless loop."""
    x = int(xf_sec * SR)
    total = len(left)
    length = total - x
    for i in range(x):
        t = i / float(x)
        fi = math.sin(t * math.pi * 0.5)
        fo = math.cos(t * math.pi * 0.5)
        left[i] = left[i] * fi + left[length + i] * fo
        right[i] = right[i] * fi + right[length + i] * fo
    del left[length:]
    del right[length:]


def add_clap(dst, at, amp, rng, pan=0.0, width=0.05, bright=2400.0):
    n = int(width * 4 * SR)
    env = new_list(n)
    burst = white(n, rng)
    burst = biquad(burst, "bp", bright * rng.uniform(0.85, 1.15), 1.1)
    for i in range(n):
        t = i / float(SR)
        env[i] = burst[i] * math.exp(-t * (5.5 / max(width, 0.01))) * amp
    mix_into(dst, env, at * SR, 1.0, pan)


# ----------------------------------------------------------------- stadium ambience

def gen_crowd_ambience(seconds=90.0, seed=101):
    xf = 2.0
    total = int((seconds + xf) * SR)
    rng = random.Random(seed)
    dst = [new_list(total), new_list(total)]
    for ch in range(2):
        wh = white(total, rng)
        low = biquad(biquad(wh, "lp", 190, 0.6), "lp", 420, 0.6)
        mid = biquad(wh, "bp", 620, 0.45)
        high = biquad(wh, "bp", 1750, 0.7)
        # Babble envelope: smoothed random syllables around 4-7 Hz.
        env = new_list(total)
        v = 0.5
        step = int(SR / 6.0)
        e = 0.5
        ph1, ph2, ph3 = rng.uniform(0, TAU), rng.uniform(0, TAU), rng.uniform(0, TAU)
        for i in range(total):
            if i % step == 0:
                target = rng.uniform(0.25, 1.0)
                e += (target - e) * 0.55
            # smooth interpolation between random targets (low cost noise)
            env[i] = e
        out = dst[ch]
        for i in range(total):
            t = i / float(SR)
            slow = 0.74 + 0.13 * math.sin(TAU * 0.029 * t + ph1 + ch * 0.7) + 0.07 * math.sin(TAU * 0.071 * t + ph2) + 0.04 * math.sin(TAU * 0.16 * t + ph3 + ch * 1.3)
            bab = env[i]
            out[i] = low[i] * 1.15 * slow + mid[i] * 1.55 * slow * (0.72 + 0.28 * bab) + high[i] * 1.35 * slow * bab
    # Scatter distant applause / clap clusters.
    t = 0.5
    while t < seconds + xf - 0.4:
        clusters = rng.randint(1, 4)
        base = t
        for c in range(clusters):
            for k in range(rng.randint(2, 7)):
                add_clap(dst, base + rng.uniform(0.0, 0.55), rng.uniform(0.025, 0.08), rng, rng.uniform(-0.8, 0.8), rng.uniform(0.018, 0.045), rng.uniform(1500, 2600))
        t += rng.uniform(1.6, 5.5)
    crossfade_loop(dst[0], dst[1], xf)
    write_wav("stadium_ambience.wav", dst[0], dst[1], 0.55)


# ----------------------------------------------------------------- crowd reactions

def gen_crowd_goal(seconds=16.0, seed=202):
    total = int(seconds * SR)
    rng = random.Random(seed)
    dst = [new_list(total), new_list(total)]
    for ch in range(2):
        wh = white(total, rng)
        roar = biquad(wh, "bp", 780, 0.4)
        top = biquad(wh, "bp", 2100, 0.6)
        rum = biquad(brown(total, rng), "lp", 150, 0.7)
        env = new_list(total)
        for i in range(total):
            t = i / float(SR)
            if t < 1.1:
                e = (t / 1.1) ** 2.2
            elif t < 5.0:
                e = 1.0 - 0.25 * (t - 1.1) / 3.9
            else:
                e = 0.75 * math.exp(-(t - 5.0) * 0.42)
            env[i] = e
        out = dst[ch]
        for i in range(total):
            t = i / float(SR)
            wob = 0.82 + 0.18 * math.sin(TAU * (3.1 + ch * 0.2) * t + rng.uniform(-0.02, 0.02))
            out[i] = (roar[i] * 2.6 + top[i] * 1.15) * env[i] * wob + rum[i] * 5.0 * env[i]
    # Dense celebratory clapping, fading with the roar.
    t = 1.0
    while t < 13.0:
        amp = 0.11 * max(0.0, 1.0 - (t - 1.0) / 13.0)
        add_clap(dst, t, amp * rng.uniform(0.5, 1.2), rng, rng.uniform(-0.9, 0.9), rng.uniform(0.015, 0.04), rng.uniform(1800, 3200))
        t += rng.uniform(0.018, 0.06)
    # Stadium horn swell.
    horn = new_list(int(6.0 * SR))
    rng2 = random.Random(seed + 9)
    for i in range(len(horn)):
        tt = i / float(SR)
        ph = TAU * (116.54 * tt + 0.6 * math.sin(TAU * 5.1 * tt) * 0.02)
        v = math.sin(ph) * 0.6 + math.sin(ph * 2.0) * 0.25 + math.sin(ph * 3.0) * 0.12
        envh = min(1.0, tt / 0.6) * min(1.0, (6.0 - tt) / 1.5)
        horn[i] = v * envh
    horn = biquad(horn, "lp", 700, 0.8)
    mix_into(dst, horn, int(1.2 * SR), 0.5, -0.25)
    mix_into(dst, horn, int(1.35 * SR), 0.35, 0.35)
    write_wav("crowd_goal.wav", dst[0], dst[1], 0.92)


def gen_crowd_boo(seconds=9.0, seed=303):
    total = int(seconds * SR)
    rng = random.Random(seed)
    dst = [new_list(total), new_list(total)]
    for ch in range(2):
        wh = white(total, rng)
        low = biquad(wh, "bp", 240, 0.5)
        band = biquad(wh, "bp", 520, 0.7)
        out = dst[ch]
        ph0 = rng.uniform(0, TAU)
        for i in range(total):
            t = i / float(SR)
            env = min(1.0, t / 0.7) * min(1.0, max(0.0, (seconds - t) / 2.4))
            bend = 1.0 - 0.16 * min(1.0, t / seconds)
            vibr = 1.0 + 0.015 * math.sin(TAU * (4.2 + ch * 0.15) * t + ph0)
            voice = math.sin(TAU * 118.0 * t * bend * vibr) * 0.5 + math.sin(TAU * 236.0 * t * bend * vibr) * 0.2
            out[i] = (low[i] * 2.4 + band[i] * 1.5) * env + voice * env * 0.5
    # A few whistles of dissent.
    mix_into(dst, make_whistle_blip(0.35, 14), int(2.3 * SR), 0.12, 0.4)
    mix_into(dst, make_whistle_blip(0.28, 15), int(3.4 * SR), 0.09, -0.5)
    write_wav("crowd_boo.wav", dst[0], dst[1], 0.7)


def gen_crowd_chant(seconds=37.2, seed=404):
    # 16 bars at 104 BPM in 4/4 -> 36.92 s.
    bpm = 104.0
    beat = 60.0 / bpm
    bars = 16
    loop_len = bars * 4 * beat
    xf = 0.6
    total = int((loop_len + xf) * SR)
    rng = random.Random(seed)
    dst = [new_list(total), new_list(total)]
    # Crowd bed.
    for ch in range(2):
        wh = white(total, rng)
        bed = biquad(wh, "bp", 600, 0.5)
        out = dst[ch]
        for i in range(total):
            t = i / float(SR)
            sw = 0.8 + 0.2 * math.sin(TAU * 0.11 * t + ch)
            out[i] += bed[i] * 0.9 * sw
    # Rhythmic claps on every beat, accents on 1 and 3.
    for b in range(bars * 4):
        at = b * beat
        accent = 1.0 if b % 4 == 0 else (0.75 if b % 2 == 0 else 0.5)
        for k in range(3):
            add_clap(dst, at + rng.uniform(-0.01, 0.02) + (0.0 if k == 0 else rng.uniform(0.004, 0.025)), 0.11 * accent, rng, rng.uniform(-0.8, 0.8), rng.uniform(0.03, 0.06), rng.uniform(1200, 2200))
    # Low terrace "oh" voices on beats 1 and 3, with a dip on 2 and 4.
    for b in range(bars * 4):
        if b % 2 == 1:
            continue
        dur = beat * 1.25
        n = int(dur * SR)
        v = new_list(n)
        for i in range(n):
            t = i / float(SR)
            env = min(1.0, t / 0.05) * min(1.0, (dur - t) / 0.22)
            f0 = 147.0 if (b // 4) % 2 == 0 else 164.8
            s = math.sin(TAU * f0 * t) * 0.5 + math.sin(TAU * f0 * 2.0 * t) * 0.22 + math.sin(TAU * f0 * 3.0 * t) * 0.08
            v[i] = s * env
        v = biquad(v, "lp", 900, 0.8)
        at = b * beat
        mix_into(dst, v, int(at * SR), 0.42, -0.2)
        mix_into(dst, v, int((at + 0.03) * SR), 0.36, 0.25)
    crossfade_loop(dst[0], dst[1], xf)
    write_wav("crowd_chant.wav", dst[0], dst[1], 0.62)


# ----------------------------------------------------------------- whistle / impacts

def make_whistle_blip(dur, seed=1, f=2980.0):
    n = int(dur * SR)
    rng = random.Random(seed)
    out = new_list(n)
    wh = white(n, rng)
    for i in range(n):
        t = i / float(SR)
        env = min(1.0, t / 0.012) * min(1.0, max(0.0, (dur - t) / 0.045))
        trill = 1.0 + 0.9 * math.sin(TAU * 47.0 * t)
        s = math.sin(TAU * (f + 55.0 * math.sin(TAU * 47.0 * t)) * t) * 0.55
        s += math.sin(TAU * (f * 1.19 + 70.0 * math.sin(TAU * 47.0 * t)) * t) * 0.25
        out[i] = (s * trill + wh[i] * 0.12) * env
    return out


def gen_whistle_short():
    dur = 1.25
    total = int(dur * SR)
    dst = [new_list(total), new_list(total)]
    mix_into(dst, make_whistle_blip(0.42, 1), 0.0, 0.85, 0.0)
    mix_into(dst, make_whistle_blip(0.62, 2), int(0.5 * SR), 0.9, 0.0)
    write_wav("whistle_short.wav", dst[0], dst[1], 0.72)


def gen_whistle_long():
    dur = 2.6
    total = int(dur * SR)
    dst = [new_list(total), new_list(total)]
    mix_into(dst, make_whistle_blip(2.15, 5), 0.02, 0.9, 0.0)
    write_wav("whistle_long.wav", dst[0], dst[1], 0.72)


def gen_kick():
    dur = 0.28
    total = int(dur * SR)
    rng = random.Random(7)
    out = new_list(total)
    wh = biquad(white(total, rng), "bp", 1800, 0.8)
    for i in range(total):
        t = i / float(SR)
        f = 150.0 * math.exp(-t * 30.0) + 52.0
        env = math.exp(-t * 26.0)
        out[i] = (math.sin(TAU * f * t) * 0.9 + wh[i] * 0.35 * math.exp(-t * 90.0)) * env
    write_wav("ball_kick.wav", out, out, 0.75)


def gen_net():
    dur = 0.5
    total = int(dur * SR)
    rng = random.Random(8)
    out = new_list(total)
    wh = white(total, rng)
    hi = biquad(wh, "bp", 3600, 1.2)
    lo = biquad(wh, "bp", 900, 0.9)
    for i in range(total):
        t = i / float(SR)
        grain = 0.55 + 0.45 * math.sin(TAU * 38.0 * t)
        env = math.exp(-t * 11.0)
        out[i] = (hi[i] * 0.9 + lo[i] * 0.35) * grain * env
    write_wav("net_swish.wav", out, out, 0.55)


def gen_post():
    dur = 1.1
    total = int(dur * SR)
    out = new_list(total)
    partials = [(520.0, 1.0, 3.2), (1175.0, 0.55, 5.5), (1830.0, 0.35, 7.5), (2630.0, 0.22, 10.0)]
    for i in range(total):
        t = i / float(SR)
        v = 0.0
        for f, a, d in partials:
            v += math.sin(TAU * f * t) * a * math.exp(-t * d)
        out[i] = v * min(1.0, t / 0.002)
    write_wav("post_hit.wav", out, out, 0.6)


def gen_ui():
    total = int(0.09 * SR)
    out = new_list(total)
    for i in range(total):
        t = i / float(SR)
        f = 1050.0 + 420.0 * min(1.0, t / 0.03)
        out[i] = (math.sin(TAU * f * t) * 0.7 + math.sin(TAU * f * 2.0 * t) * 0.18) * math.exp(-t * 55.0)
    write_wav("ui_click.wav", out, out, 0.35)
    total2 = int(0.05 * SR)
    out2 = new_list(total2)
    for i in range(total2):
        t = i / float(SR)
        out2[i] = math.sin(TAU * 1720.0 * t) * math.exp(-t * 80.0)
    write_wav("ui_hover.wav", out2, out2, 0.16)


def gen_victory():
    dur = 5.2
    total = int(dur * SR)
    dst = [new_list(total), new_list(total)]
    notes = [(293.66, 0.0), (440.0, 0.0), (587.33, 0.0), (698.46, 0.0), (880.0, 0.18)]
    for freq, delay in notes:
        n = int((dur - delay) * SR)
        v = new_list(n)
        for i in range(n):
            t = i / float(SR)
            env = min(1.0, t / 0.5) * min(1.0, max(0.0, (dur - delay - t) / 1.6))
            s = math.sin(TAU * freq * t) * 0.5 + math.sin(TAU * freq * 2.0 * t) * 0.2 + math.sin(TAU * freq * 3.0 * t) * 0.09
            v[i] = s * env
        v = biquad(v, "lp", 2200, 0.8)
        pan = (freq / 880.0) * 0.6 - 0.3
        mix_into(dst, v, int(delay * SR), 0.38, max(-0.6, min(0.6, pan)))
    # Timpani + cymbal swell.
    n = int(1.6 * SR)
    timp = new_list(n)
    for i in range(n):
        t = i / float(SR)
        f = 82.0 * (1.0 + 0.08 * math.exp(-t * 20.0))
        timp[i] = (math.sin(TAU * f * t) + 0.3 * math.sin(TAU * f * 1.5 * t)) * math.exp(-t * 3.0) * min(1.0, t / 0.004)
    mix_into(dst, timp, 0, 0.55, 0.0)
    rng = random.Random(77)
    n2 = int(1.4 * SR)
    cym = biquad(white(n2, rng), "hp", 4500, 0.7)
    for i in range(n2):
        t = i / float(SR)
        cym[i] *= math.exp(-t * 3.6) * min(1.0, t / 0.01)
    mix_into(dst, cym, int(0.18 * SR), 0.16, 0.1)
    write_wav("victory_sting.wav", dst[0], dst[1], 0.82)


# ----------------------------------------------------------------- weather

def gen_rain(seconds=24.0, seed=505):
    xf = 1.5
    total = int((seconds + xf) * SR)
    rng = random.Random(seed)
    dst = [new_list(total), new_list(total)]
    for ch in range(2):
        wh = white(total, rng)
        hiss = biquad(wh, "hp", 1100, 0.7)
        mid = biquad(wh, "bp", 3000, 0.6)
        rum = biquad(brown(total, rng), "lp", 400, 0.6)
        out = dst[ch]
        for i in range(total):
            t = i / float(SR)
            gust = 0.8 + 0.2 * math.sin(TAU * 0.09 * t + ch * 1.2) + 0.08 * math.sin(TAU * 0.23 * t)
            out[i] = hiss[i] * 0.65 * gust + mid[i] * 0.55 * gust + rum[i] * 1.6
    # Individual drops on roofs.
    t = 0.2
    while t < seconds + xf:
        add_clap(dst, t, rng.uniform(0.02, 0.07), rng, rng.uniform(-0.9, 0.9), rng.uniform(0.006, 0.02), rng.uniform(2800, 5200))
        t += rng.uniform(0.02, 0.12)
    crossfade_loop(dst[0], dst[1], xf)
    write_wav("rain_loop.wav", dst[0], dst[1], 0.5)


# ----------------------------------------------------------------- menu theme

def make_pad_note(freq, dur, rng, bright=1400.0):
    n = int(dur * SR)
    out = new_list(n)
    det = rng.uniform(-0.0025, 0.0025)
    p1 = TAU * freq * (1.0 + det) / SR
    p2 = TAU * freq * (1.0 - det * 0.6) / SR
    attack = 0.55
    release = 0.8
    for i in range(n):
        t = i / float(SR)
        env = min(1.0, t / attack) * min(1.0, max(0.0, (dur - t) / release))
        s = math.sin(p1 * i) + math.sin(p2 * i + 1.3)
        s += 0.32 * math.sin(p1 * 2 * i + 0.4) + 0.32 * math.sin(p2 * 2 * i)
        s += 0.14 * math.sin(p1 * 3 * i) + 0.12 * math.sin(p2 * 3 * i + 0.8)
        s += 0.06 * math.sin(p1 * 4 * i) + 0.06 * math.sin(p2 * 4 * i)
        # slow shimmer
        s *= 1.0 + 0.08 * math.sin(TAU * 0.31 * t + freq)
        out[i] = s * env * 0.16
    return out


def make_pluck_note(freq, dur=0.42, amp=0.5):
    n = int(dur * SR)
    out = new_list(n)
    w = TAU * freq / SR
    for i in range(n):
        t = i / float(SR)
        env = min(1.0, t / 0.004) * math.exp(-t * 7.5)
        s = math.sin(w * i) + 0.42 * math.sin(w * 2 * i) * math.exp(-t * 14.0) + 0.18 * math.sin(w * 3 * i) * math.exp(-t * 22.0)
        out[i] = s * env * amp
    return out


def make_bass_note(freq, dur, amp=0.5):
    n = int(dur * SR)
    out = new_list(n)
    w = TAU * freq / SR
    for i in range(n):
        t = i / float(SR)
        env = min(1.0, t / 0.008) * min(1.0, max(0.0, (dur - 0.12 - t) / 0.08)) * math.exp(-t * 1.8)
        s = math.sin(w * i) + 0.35 * math.sin(w * 2 * i) + 0.16 * math.sin(w * 3 * i) + 0.07 * math.sin(w * 4 * i)
        out[i] = s * env * amp
    return out


def make_lead_note(freq, dur, amp=0.35, vibrato=True):
    n = int(dur * SR)
    out = new_list(n)
    for i in range(n):
        t = i / float(SR)
        env = min(1.0, t / 0.11) * min(1.0, max(0.0, (dur - t) / 0.28))
        vib = 1.0 + (0.0045 * math.sin(TAU * 5.4 * t) * min(1.0, t / 0.5) if vibrato else 0.0)
        ph = TAU * freq * vib * t
        s = math.sin(ph) * 0.6 + math.sin(ph * 2.0) * 0.24 + math.sin(ph * 3.0) * 0.10 + math.sin(ph * 4.0) * 0.04
        out[i] = s * env * amp
    return out


def make_kick(amp=0.8):
    n = int(0.36 * SR)
    out = new_list(n)
    for i in range(n):
        t = i / float(SR)
        f = 46.0 + 70.0 * math.exp(-t * 28.0)
        out[i] = (math.sin(TAU * f * t) * 1.0 + 0.15 * math.sin(TAU * f * 2.0 * t)) * math.exp(-t * 11.0) * amp
    return out


def make_snare(rng, amp=0.5):
    n = int(0.28 * SR)
    wh = white(n, rng)
    body = new_list(n)
    for i in range(n):
        t = i / float(SR)
        env = math.exp(-t * 18.0) * min(1.0, t / 0.002)
        body[i] = (wh[i] * 0.7 + math.sin(TAU * 190.0 * t) * 0.5) * env * amp
    return biquad(body, "bp", 1900, 0.5)


def make_shaker(rng, amp=0.2):
    n = int(0.09 * SR)
    wh = white(n, rng)
    out = new_list(n)
    for i in range(n):
        t = i / float(SR)
        out[i] = wh[i] * math.exp(-t * 48.0) * min(1.0, t / 0.003) * amp
    return biquad(out, "hp", 5200, 0.7)


def make_timpani(freq=73.42, amp=0.7):
    n = int(1.8 * SR)
    out = new_list(n)
    for i in range(n):
        t = i / float(SR)
        v = math.sin(TAU * freq * t) + 0.4 * math.sin(TAU * freq * 1.5 * t) * math.exp(-t * 4.0) + 0.25 * math.sin(TAU * freq * 2.0 * t) * math.exp(-t * 6.0)
        out[i] = v * math.exp(-t * 3.2) * min(1.0, t / 0.004) * amp
    return out


def gen_menu_theme():
    bpm = 96.0
    beat = 60.0 / bpm
    bar = beat * 4.0
    bars = 32
    tail = 3.5
    dur = bars * bar + tail
    total = int(dur * SR)
    rng = random.Random(909)
    dst = [new_list(total), new_list(total)]
    D3, F3, G3, A3 = 146.83, 174.61, 196.00, 220.00
    Bb2, C3, C4, D4, E4, F4, G4, A4 = 116.54, 130.81, 261.63, 293.66, 329.63, 349.23, 392.00, 440.00
    C5, D5 = 523.25, 587.33
    Bb3 = 233.08
    chords = [
        # (bass root, pad notes, arp notes, melody notes (4 beats))
        (D3, [D3, F3, A3, D4], [D4, F4, A4, F4], [A4, F4, E4, D4]),
        (Bb2, [Bb2, D3, F3, Bb3], [D4, F4, Bb3, F4], [F4, D4, C4, D4]),
        (C3, [C3, F3, A3, C4], [C4, F4, A4, F4], [A4, C5, A4, F4]),
        (C3, [C3, E4 - 164.81 + 164.81, G3, C4], [C4, E4, G4, E4], [G4, E4, D4, E4]),
    ]
    # Fix chord 3 pad notes (C major): C3, E3, G3, C4
    E3 = 164.81
    chords[3] = (C3, [C3, E3, G3, C4], [C4, E4, G4, E4], [G4, E4, D4, E4])

    for b in range(bars):
        chord = chords[b % 4]
        t0 = b * bar
        section = b // 8  # 0..3
        # Pad on every bar.
        for k, freq in enumerate(chord[1]):
            v = make_pad_note(freq, bar + 0.5, rng)
            mix_into(dst, v, int(t0 * SR), 1.0, -0.45 + k * 0.3)
            if k == 0:
                v2 = make_pad_note(freq * 2.0, bar + 0.4, rng)
                mix_into(dst, v2, int(t0 * SR), 0.28, 0.15)
        # Bass pulse: eighth notes from section 1 onward.
        if section >= 1:
            root = chord[0]
            if root < 120.0:
                root *= 2.0
            for e in range(8):
                vel = 1.0 if e % 2 == 0 else 0.62
                if e in (0, 3, 6):
                    vel = 1.05
                nb = make_bass_note(root, beat * 0.5, 0.55 * vel)
                mix_into(dst, nb, int((t0 + e * beat * 0.5) * SR), 0.55, 0.0)
                if e == 0:
                    nb_hi = make_bass_note(root * 2.0, beat * 0.5, 0.25)
                    mix_into(dst, nb_hi, int(t0 * SR), 0.4, 0.0)
        # Arpeggio: sparse in intro, 16ths in full sections.
        arp = chord[2]
        if section == 0:
            pattern = [(0.0, 0), (1.5, 1), (2.5, 2), (3.0, 1)]
        elif section == 1:
            pattern = [(i * 0.5, (i * 2) % 4) for i in range(8)]
        else:
            pattern = [(i * 0.25, [0, 1, 2, 1, 3, 1, 2, 1][i % 8] % 4) for i in range(16)]
        for off, idx in pattern:
            freq = arp[idx % len(arp)] * 2.0
            vel = 0.42 if section < 2 else 0.52
            if section == 0 and idx == 0:
                vel = 0.5
            note = make_pluck_note(freq, 0.5, vel)
            at = int((t0 + off * beat) * SR)
            pan = -0.35 if idx % 2 == 0 else 0.35
            mix_into(dst, note, at, 0.55, pan)
            # Ping-pong echo at dotted eighth.
            mix_into(dst, note, at + int(0.75 * beat * SR), 0.22, -pan)
            mix_into(dst, note, at + int(1.5 * beat * SR), 0.10, pan)
        # Melody from section 2 onward.
        if section >= 2:
            mel = chord[3]
            for i, freq in enumerate(mel):
                if section == 2 and b % 8 == 0 and i == 0:
                    continue  # leave space at the start of the phrase
                durm = beat * 0.98
                v = make_lead_note(freq, durm + 0.15, 0.32)
                mix_into(dst, v, int((t0 + i * beat) * SR), 0.62, -0.1)
                v2 = make_lead_note(freq * 0.5, durm + 0.15, 0.22)
                mix_into(dst, v2, int((t0 + i * beat) * SR), 0.35, 0.15)
        # Drums.
        if section >= 1:
            kick_beats = [0, 2] if section == 1 else ([0, 1.5, 2, 3.5] if section == 2 else [0, 1, 2, 3])
            for kb in kick_beats:
                k = make_kick(0.75 if kb in (0, 2) else 0.5)
                mix_into(dst, k, int((t0 + kb * beat) * SR), 0.62 if section == 1 else 0.78, 0.0)
            if section >= 2:
                for sb in [1, 3]:
                    sn = make_snare(rng, 0.42 if section == 2 else 0.5)
                    mix_into(dst, sn, int((t0 + sb * beat) * SR), 0.55, 0.12)
            for e in range(8):
                sh = make_shaker(rng, 0.14 if section == 1 else (0.2 if section == 2 else 0.24))
                mix_into(dst, sh, int((t0 + e * 0.5 * beat) * SR), 0.5, -0.35 if e % 2 == 0 else 0.35)
            if section >= 2:
                for e in range(16):
                    if e % 2 == 1:
                        sh = make_shaker(rng, 0.09)
                        mix_into(dst, sh, int((t0 + e * 0.25 * beat) * SR), 0.35, 0.5 if e % 4 == 1 else -0.5)
        # Timpani accents on section changes.
        if b % 8 == 0 and section >= 1:
            tp = make_timpani(73.42, 0.55)
            mix_into(dst, tp, int(t0 * SR), 0.6, 0.0)
        if b == bars - 1:
            # Final downbeat / resolving timpani roll into the loop end.
            tp = make_timpani(73.42, 0.6)
            mix_into(dst, tp, int((t0 + 3.0 * beat) * SR), 0.6, 0.0)
    # Soft stadium crowd bed underneath the music.
    wh = white(total, rng)
    bed = biquad(biquad(wh, "bp", 700, 0.4), "lp", 2500, 0.5)
    for i in range(total):
        dst[0][i] += bed[i] * 0.16
        dst[1][i] += bed[(i + 313) % total] * 0.16
    # Fade in and final fade-out.
    fin = int(0.8 * SR)
    fout = int(3.0 * SR)
    for i in range(fin):
        v = i / float(fin)
        dst[0][i] *= v
        dst[1][i] *= v
    for i in range(fout):
        v = i / float(fout)
        j = total - 1 - i
        dst[0][j] *= v
        dst[1][j] *= v
    write_wav("menu_theme.wav", dst[0], dst[1], 0.86)


def main(only=None):
    print("UFU procedural audio studio ->", OUT, flush=True)
    jobs = [
        ("ambience", lambda: gen_crowd_ambience()),
        ("goal", lambda: gen_crowd_goal()),
        ("boo", lambda: gen_crowd_boo()),
        ("chant", lambda: gen_crowd_chant()),
        ("whistles", lambda: (gen_whistle_short(), gen_whistle_long())),
        ("sfx", lambda: (gen_kick(), gen_net(), gen_post(), gen_ui(), gen_victory())),
        ("rain", lambda: gen_rain()),
        ("theme", lambda: gen_menu_theme()),
    ]
    for name, fn in jobs:
        if only and only != name:
            continue
        print("[%s]" % name, flush=True)
        fn()
    print("done.", flush=True)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
