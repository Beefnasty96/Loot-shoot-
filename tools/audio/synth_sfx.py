"""Synthesizes the game's placeholder sound effects (16-bit mono WAV, 22.05 kHz).

Usage: python3 synth_sfx.py <out_dir>
Gunshot = sharp supersonic-style crack + low boom + room tail; mechanical sounds
are short filtered noise bursts with metallic resonances.
"""
import os
import sys
import wave

import numpy as np

SR = 22050
rng = np.random.default_rng(1911)
out = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(out, exist_ok=True)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, attack, decay):
    x = np.arange(n) / SR
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x / decay)


def lowpass(x, cutoff):
    # one-pole low-pass, applied twice
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(2):
        y = np.zeros_like(x)
        acc = 0.0
        for i, v in enumerate(x):
            acc = (1 - a) * v + a * acc
            y[i] = acc
        x = y
    return x


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def ring(freq, sec, decay, amp=1.0):
    tt = t(sec)
    return amp * np.sin(2 * np.pi * freq * tt) * np.exp(-tt / decay)


def pad(x, sec):
    n = int(SR * sec)
    return np.pad(x, (0, max(0, n - len(x))))[:n]


def save(name, x, gain=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name)


def mix(*xs):
    """Sum clips of different lengths (zero-padded to the longest)."""
    n = max(len(x) for x in xs)
    return sum(np.pad(x, (0, n - len(x))) for x in xs)


def burst(sec, hp, attack, decay):
    """High-passed noise burst with an envelope."""
    return highpass(noise(sec), hp) * env(int(SR * sec), attack, decay)


def noise(sec):
    return rng.uniform(-1, 1, int(SR * sec))


# --- .45 ACP gunshot: big subsonic boom, less crack than a rifle.
n = noise(0.9)
crack = highpass(n, 2500) * env(len(n), 0.0003, 0.004) * 0.8
boom = lowpass(n, 260) * env(len(n), 0.001, 0.09) * 6.0
body = lowpass(n, 1200) * env(len(n), 0.0005, 0.03) * 1.6
tail = lowpass(noise(0.9), 700) * env(len(n), 0.02, 0.28) * 0.9
thump = ring(70, 0.9, 0.06, 1.2)
save("shot_45.wav", crack + boom + body + tail + thump, 0.95)

# --- Dry fire: hammer falls on an empty chamber.
x = pad(mix(burst(0.03, 1500, 0.0002, 0.004), ring(3100, 0.08, 0.012, 0.5)), 0.12)
save("dry_fire.wav", x, 0.6)

# --- Magazine out / in, slide release.
mo = pad(mix(burst(0.05, 800, 0.0005, 0.01), ring(1800, 0.1, 0.02, 0.4)), 0.2)
save("mag_out.wav", mo, 0.6)
mi1 = mix(burst(0.04, 900, 0.0003, 0.006), ring(2200, 0.04, 0.01, 0.4))
mi = pad(np.concatenate([mi1, np.zeros(int(SR * 0.05)), mix(mi1 * 1.3, ring(1400, 0.04, 0.015, 0.6))]), 0.25)
save("mag_in.wav", mi, 0.7)
sr_ = pad(mix(burst(0.06, 600, 0.0002, 0.012), ring(950, 0.15, 0.03, 0.8), ring(2600, 0.1, 0.015, 0.4)), 0.25)
save("slide_release.wav", sr_, 0.8)

# --- Casing tinkle on the floor.
c = ring(4200, 0.25, 0.05, 0.6) + ring(6100, 0.25, 0.03, 0.4)
c = c + np.concatenate([np.zeros(int(SR * 0.09)), ring(4700, 0.16, 0.03, 0.4)])[:len(c)]
save("casing.wav", pad(c, 0.3), 0.35)

# --- Impacts.
save("impact_hard.wav", pad(lowpass(noise(0.15), 2500) * env(int(SR * 0.15), 0.0003, 0.025), 0.2), 0.6)
save("impact_metal.wav", pad(mix(burst(0.05, 2000, 0.0002, 0.006), ring(2900, 0.4, 0.08, 0.7), ring(4300, 0.3, 0.05, 0.3)), 0.45), 0.7)
save("impact_wood.wav", pad(mix(lowpass(noise(0.12), 1500) * env(int(SR * 0.12), 0.0003, 0.02), ring(420, 0.12, 0.03, 0.5)), 0.15), 0.6)
save("impact_glass.wav", pad(mix(burst(0.5, 3000, 0.0002, 0.12), ring(5200, 0.4, 0.06, 0.3)), 0.55), 0.6)
save("impact_flesh.wav", pad(mix(lowpass(noise(0.12), 600) * env(int(SR * 0.12), 0.001, 0.025), ring(110, 0.12, 0.04, 0.6)), 0.15), 0.6)

# --- Ricochet whine: falling pitch sweep.
tt = t(0.6)
f = 2400 * np.exp(-tt * 2.2) + 600
phase = 2 * np.pi * np.cumsum(f) / SR
rico = np.sin(phase) * np.exp(-tt / 0.22) * 0.6 + highpass(noise(0.6), 3000) * env(len(tt), 0.0002, 0.01)
save("ricochet.wav", rico, 0.55)


# --- Ka-Bar: swish (air past the blade), flesh stab / slash, blade on hard surface, draw from sheath.
def sweep_noise(sec, f0, f1, q=0.25):
    """Noise through a band-pass whose centre slides from f0 to f1 (a blade cutting air)."""
    n = noise(sec)
    out_ = np.zeros_like(n)
    lo, hi = 0.0, 0.0
    for i, v in enumerate(n):
        f = f0 + (f1 - f0) * i / len(n)
        a = np.exp(-2 * np.pi * f / SR)
        b = np.exp(-2 * np.pi * f * (1 + q) / SR)
        lo = (1 - a) * v + a * lo
        hi = (1 - b) * v + b * hi
        out_[i] = hi - lo
    return out_


tt = np.arange(int(SR * 0.28)) / SR
sw = sweep_noise(0.28, 700, 2600) * np.sin(np.pi * np.clip(tt / 0.28, 0, 1)) ** 2
save("knife_swish.wav", pad(sw, 0.3), 0.55)
sw2 = sweep_noise(0.18, 1200, 3200) * np.sin(np.pi * np.clip(np.arange(int(SR * 0.18)) / SR / 0.18, 0, 1)) ** 2
save("knife_thrust.wav", pad(sw2, 0.2), 0.5)

wet = lowpass(noise(0.22), 900) * env(int(SR * 0.22), 0.004, 0.05)
squelch = lowpass(noise(0.22), 2200) * env(int(SR * 0.22), 0.03, 0.04) * 0.5
save("knife_stab_flesh.wav", pad(mix(wet * 1.5, squelch, ring(85, 0.2, 0.05, 0.9)), 0.28), 0.75)

tear = highpass(noise(0.16), 1200) * env(int(SR * 0.16), 0.002, 0.035)
save("knife_slash_flesh.wav", pad(mix(tear, lowpass(noise(0.16), 700) * env(int(SR * 0.16), 0.002, 0.03) * 0.8), 0.2), 0.65)

save("knife_hit_hard.wav", pad(mix(burst(0.04, 2500, 0.0002, 0.005), ring(3600, 0.35, 0.07, 0.6), ring(5100, 0.25, 0.04, 0.35)), 0.4), 0.6)

scrape = sweep_noise(0.35, 2500, 4500, 0.15) * env(int(SR * 0.35), 0.05, 0.25)
save("knife_draw.wav", pad(mix(scrape, ring(4200, 0.3, 0.05, 0.15)), 0.4), 0.45)


# --- Suppressed .45: subsonic, so no crack: a dull "thup", the slide cycling, a little hiss.
n = noise(0.5)
thup = lowpass(n, 380) * env(len(n), 0.001, 0.035) * 3.0
hiss = highpass(noise(0.5), 3000) * env(len(n), 0.002, 0.05) * 0.25
clack = pad(mix(burst(0.03, 1800, 0.0002, 0.006), ring(2600, 0.08, 0.015, 0.4)), 0.5)
clack = np.roll(clack, int(SR * 0.012))
save("shot_45_supp.wav", thup + hiss + clack * 0.9, 0.7)

# --- 5.56 NATO from a 14.5 in carbine: a much sharper, louder supersonic crack and
#     muzzle blast, less low boom than the .45, short and harsh.
n = noise(0.8)
crack = highpass(n, 3200) * env(len(n), 0.0002, 0.006) * 2.2
blast = lowpass(n, 900) * env(len(n), 0.0004, 0.035) * 3.2
boom = lowpass(n, 200) * env(len(n), 0.001, 0.06) * 3.0
tail = lowpass(noise(0.8), 1500) * env(len(n), 0.015, 0.22) * 0.8
save("shot_556.wav", crack + blast + boom + tail + ring(95, 0.8, 0.04, 0.8), 0.95)

# --- AR mechanics: mag out (button click + slide out), mag in (seat + slap),
#     bolt catch release (carrier slams home), charging handle (pull + release),
#     selector (detent click).
mo = pad(mix(burst(0.02, 1500, 0.0002, 0.004), ring(2400, 0.06, 0.01, 0.4),
             np.concatenate([np.zeros(int(SR * 0.05)), lowpass(noise(0.12), 1800) * env(int(SR * 0.12), 0.005, 0.03) * 0.6])), 0.25)
save("mag_out_rifle.wav", mo, 0.6)
seat = mix(burst(0.03, 700, 0.0003, 0.006), ring(1300, 0.06, 0.015, 0.6))
slap = mix(burst(0.04, 500, 0.0002, 0.01) * 1.4, ring(900, 0.08, 0.02, 0.5))
save("mag_in_rifle.wav", pad(np.concatenate([seat, np.zeros(int(SR * 0.06)), slap]), 0.3), 0.75)
br = pad(mix(burst(0.02, 2000, 0.0002, 0.004), np.concatenate([np.zeros(int(SR * 0.03)),
         mix(burst(0.06, 400, 0.0002, 0.015) * 1.5, ring(700, 0.18, 0.04, 0.9), ring(2100, 0.12, 0.02, 0.4))])), 0.3)
save("bolt_release.wav", br, 0.85)
pull = lowpass(noise(0.14), 2500) * env(int(SR * 0.14), 0.01, 0.05) * 0.7
home = mix(burst(0.06, 450, 0.0002, 0.014) * 1.5, ring(720, 0.18, 0.04, 0.9), ring(2000, 0.1, 0.02, 0.4))
save("charge.wav", pad(np.concatenate([pull, np.zeros(int(SR * 0.12)), home]), 0.45), 0.8)
save("selector.wav", pad(mix(burst(0.015, 2500, 0.0001, 0.003), ring(3800, 0.05, 0.008, 0.5)), 0.08), 0.55)

# --- Window glass: the pane letting go (a sharp crack, then a cascade of
#     high bright pieces), and a single shard landing (short tinkle).
crash = mix(burst(0.25, 2500, 0.0002, 0.03) * 1.6, lowpass(noise(0.2), 900) * env(int(SR * 0.2), 0.0005, 0.02) * 0.8)
cascade = np.zeros(int(SR * 1.4))
for _ in range(38):
    at = int(SR * min(1.25, abs(rng.normal(0.18, 0.28))))
    f = rng.uniform(3200, 7800)
    piece = mix(burst(0.04, 3500, 0.0001, 0.006) * rng.uniform(0.2, 0.7), ring(f, 0.2, rng.uniform(0.02, 0.06), rng.uniform(0.1, 0.35)))
    end = min(len(cascade), at + len(piece))
    cascade[at:end] += piece[:end - at]
save("glass_shatter.wav", mix(crash, cascade), 0.85)
tink = mix(burst(0.03, 4000, 0.0001, 0.004) * 0.6, ring(5600, 0.18, 0.035, 0.5), ring(7900, 0.12, 0.02, 0.25))
save("glass_tinkle.wav", pad(tink, 0.2), 0.45)


# --- 12 gauge from an 18.5 in barrel: a huge low blast (no supersonic crack worth the
#     name), a long boom and a rolling tail.
n = noise(1.2)
crack = highpass(n, 2200) * env(len(n), 0.0003, 0.005) * 1.2
blast = lowpass(n, 700) * env(len(n), 0.0006, 0.05) * 4.2
boom = lowpass(n, 160) * env(len(n), 0.0015, 0.13) * 7.5
tail = lowpass(noise(1.2), 600) * env(len(n), 0.03, 0.38) * 1.1
save("shot_12ga.wav", crack + blast + boom + tail + ring(62, 1.2, 0.09, 1.4), 0.97)

# --- Pump: forend back (slide rattle + the bolt unlocking with a clack), forward (slam home),
#     a shell pushed into the tube (click past the shell stop), a plastic hull bouncing.
rattle = lowpass(noise(0.11), 2200) * env(int(SR * 0.11), 0.004, 0.04) * 0.8
clack = mix(burst(0.04, 900, 0.0002, 0.008) * 1.3, ring(1250, 0.1, 0.02, 0.6), ring(2900, 0.06, 0.01, 0.3))
save("pump_back.wav", pad(np.concatenate([clack, rattle]), 0.25), 0.8)
slam = mix(burst(0.05, 500, 0.0002, 0.012) * 1.5, ring(820, 0.16, 0.035, 0.9), ring(2300, 0.1, 0.018, 0.4))
save("pump_fwd.wav", pad(np.concatenate([rattle * 0.7, slam]), 0.3), 0.85)
push = lowpass(noise(0.07), 1600) * env(int(SR * 0.07), 0.01, 0.025) * 0.6
click = mix(burst(0.015, 2400, 0.0001, 0.003), ring(3300, 0.05, 0.008, 0.5))
save("shell_in.wav", pad(np.concatenate([push, click]), 0.15), 0.6)
h = mix(lowpass(noise(0.05), 1400) * env(int(SR * 0.05), 0.0005, 0.01), ring(900, 0.08, 0.02, 0.4))
h = h + np.concatenate([np.zeros(int(SR * 0.11)), h * 0.5])[:len(h)]
save("hull.wav", pad(h, 0.3), 0.4)


# --- Suppressed 5.56: the can takes the muzzle blast down to a sharp "pfft", but the
#     bullet is supersonic, so its crack stays; the AR's action clatters audibly.
n = noise(0.6)
crack = highpass(n, 3600) * env(len(n), 0.0002, 0.004) * 1.5
pfft = lowpass(n, 1400) * env(len(n), 0.0005, 0.03) * 1.6
thud = lowpass(n, 260) * env(len(n), 0.001, 0.04) * 1.2
clank = np.roll(pad(mix(burst(0.03, 1600, 0.0002, 0.006), ring(2300, 0.08, 0.015, 0.5)), 0.6), int(SR * 0.018))
save("shot_556_supp.wav", crack + pfft + thud + clank[:len(n)] * 0.8, 0.8)


# --- 9x19mm from the MP5's 8.9 in barrel: a sharp supersonic snap (124gr leaves at
#     ~1,290 fps), less boom than the .45, the roller-delayed bolt's clack behind it.
n = noise(0.7)
crack = highpass(n, 2900) * env(len(n), 0.0002, 0.005) * 1.5
blast = lowpass(n, 1100) * env(len(n), 0.0004, 0.028) * 2.4
boom = lowpass(n, 230) * env(len(n), 0.001, 0.05) * 2.6
tail = lowpass(noise(0.7), 1100) * env(len(n), 0.012, 0.18) * 0.6
clack = np.roll(pad(mix(burst(0.02, 2200, 0.0002, 0.004), ring(3100, 0.06, 0.01, 0.35)), 0.7), int(SR * 0.02))
save("shot_9mm.wav", crack + blast + boom + tail + clack[:len(n)] * 0.6 + ring(110, 0.7, 0.035, 0.6), 0.92)


# --- Suppressed MP5: the can swallows the blast. 124gr is still supersonic from the
#     8.9 in barrel, so a smaller crack stays; 147gr subsonic is just a "thup" and the
#     bolt's clack (the MP5SD-style sound).
n = noise(0.6)
pfft = lowpass(n, 900) * env(len(n), 0.0005, 0.026) * 2.0
thud = lowpass(n, 240) * env(len(n), 0.001, 0.035) * 1.3
clack = np.roll(pad(mix(burst(0.02, 2200, 0.0002, 0.004), ring(3100, 0.06, 0.01, 0.35)), 0.6), int(SR * 0.014))
crack = highpass(n, 3200) * env(len(n), 0.0002, 0.004) * 1.2
save("shot_9mm_supp.wav", crack + pfft + thud + clack[:len(n)] * 0.85, 0.75)
save("shot_9mm_supp_sub.wav", pfft * 0.8 + thud + clack[:len(n)] * 0.9, 0.6)


# --- 7.62x25 Tokarev from the PPSh-41's 10.5 in barrel: a hot little round (85gr at
#     ~1,650 fps), a hard, high crack with more blast than a 9mm, and the open bolt's
#     heavy slam forward behind it (it rattles at 1,000 rounds a minute).
n = noise(0.6)
crack = highpass(n, 3300) * env(len(n), 0.0002, 0.0045) * 1.8
blast = lowpass(n, 1300) * env(len(n), 0.0003, 0.024) * 2.6
boom = lowpass(n, 260) * env(len(n), 0.001, 0.04) * 2.2
tail = lowpass(noise(0.6), 1200) * env(len(n), 0.01, 0.14) * 0.55
slam = np.roll(pad(mix(burst(0.025, 1500, 0.0002, 0.006), ring(1900, 0.06, 0.014, 0.45)), 0.6), int(SR * 0.012))
save("shot_762t.wav", crack + blast + boom + tail + slam[:len(n)] * 0.7 + ring(140, 0.6, 0.03, 0.5), 0.92)

# --- .308 Win from a 20 in barrel: a loud, sharp supersonic crack and a big, deep blast
#     (much more powder than 5.56), a longer boom and a rolling tail outdoors.
n = noise(1.4)
crack = highpass(n, 3000) * env(len(n), 0.0002, 0.007) * 2.6
blast = lowpass(n, 800) * env(len(n), 0.0004, 0.045) * 4.0
boom = lowpass(n, 170) * env(len(n), 0.001, 0.1) * 5.5
tail = lowpass(noise(1.4), 1100) * env(len(n), 0.02, 0.4) * 1.0
save("shot_308.wav", crack + blast + boom + tail + ring(78, 1.4, 0.07, 1.1), 0.97)

# --- Turn-bolt: lift (the cocking cam: a dry snick), back (steel sliding, extractor
#     click), forward (sliding, the round chambering), down (locking lugs: a solid clack).
#     A round pressed into the internal box (a click past the feed lips).
snick = mix(burst(0.03, 1800, 0.0002, 0.006) * 1.0, ring(2600, 0.06, 0.012, 0.35))
save("bolt_up.wav", pad(snick, 0.12), 0.7)
slide = lowpass(noise(0.16), 2600) * env(int(SR * 0.16), 0.01, 0.07) * 0.7
tick = mix(burst(0.012, 2800, 0.0001, 0.003), ring(3600, 0.04, 0.008, 0.4))
save("bolt_back.wav", pad(np.concatenate([slide, tick]), 0.28), 0.75)
seat = mix(burst(0.03, 700, 0.0002, 0.008) * 1.1, ring(1500, 0.08, 0.018, 0.5))
save("bolt_fwd.wav", pad(np.concatenate([slide * 0.8, seat]), 0.3), 0.8)
lock = mix(burst(0.035, 600, 0.0002, 0.009) * 1.4, ring(980, 0.12, 0.028, 0.7), ring(2400, 0.06, 0.012, 0.3))
save("bolt_down.wav", pad(lock, 0.16), 0.8)
press = lowpass(noise(0.06), 1500) * env(int(SR * 0.06), 0.008, 0.02) * 0.6
lip = mix(burst(0.012, 2600, 0.0001, 0.003), ring(3800, 0.04, 0.007, 0.45))
save("round_in.wav", pad(np.concatenate([press, lip]), 0.13), 0.55)
# Scope power ring: a soft detent click.
save("scope_click.wav", pad(mix(burst(0.008, 3000, 0.0001, 0.002) * 0.6, ring(4200, 0.03, 0.005, 0.25)), 0.06), 0.4)

# --- A hanging AR500 steel plate struck by a rifle bullet: a sharp "ping" and a long,
#     bright ring with a couple of inharmonic partials (heard from a long way off).
hitp = burst(0.01, 2000, 0.0001, 0.003) * 1.2
bell = mix(ring(1180, 1.4, 0.35, 0.9), ring(2730, 1.0, 0.22, 0.5), ring(4410, 0.7, 0.12, 0.3), ring(640, 1.2, 0.3, 0.35))
save("steel_ring.wav", pad(hitp, 1.4) + bell, 0.85)

# --- 7.62x39 from the AKM's 16.3 in barrel: between the 5.56 and the .308 - a hard
#     crack, a heavier, rounder blast and boom than 5.56, and the AK's long-stroke piston
#     and carrier slamming home (a low steel clunk just behind the shot).
n = noise(1.0)
crack = highpass(n, 3000) * env(len(n), 0.0002, 0.006) * 2.3
blast = lowpass(n, 850) * env(len(n), 0.0004, 0.04) * 3.6
boom = lowpass(n, 180) * env(len(n), 0.001, 0.08) * 4.2
tail = lowpass(noise(1.0), 1200) * env(len(n), 0.016, 0.28) * 0.9
clunk = np.roll(pad(mix(burst(0.03, 900, 0.0003, 0.01), ring(1500, 0.1, 0.02, 0.45)), 1.0), int(SR * 0.03))
save("shot_762.wav", crack + blast + boom + tail + clunk[:len(n)] * 0.6 + ring(85, 1.0, 0.05, 0.9), 0.96)

# --- Suppressed AKM: the can takes the blast; M43 is supersonic so its crack stays, and
#     the carrier clunks loud. The "US" subsonic load is just a thump and the action.
n = noise(0.7)
crack = highpass(n, 3300) * env(len(n), 0.0002, 0.005) * 1.6
pfft = lowpass(n, 1200) * env(len(n), 0.0005, 0.032) * 1.8
thud = lowpass(n, 220) * env(len(n), 0.001, 0.045) * 1.5
clunk = np.roll(pad(mix(burst(0.03, 900, 0.0003, 0.01), ring(1500, 0.1, 0.02, 0.45)), 0.7), int(SR * 0.022))
save("shot_762_supp.wav", crack + pfft + thud + clunk[:len(n)] * 0.9, 0.8)
save("shot_762_supp_sub.wav", pfft * 0.8 + thud + clunk[:len(n)] * 1.0, 0.62)

# --- .357 Magnum from the Python's 6 in barrel: the loudest handgun here - a very sharp
#     crack, a big blast (lots of unburnt powder flashing at the cylinder gap and the
#     muzzle), a deep boom and a long ring; no action noise (a revolver has no slide).
n = noise(1.0)
crack = highpass(n, 3200) * env(len(n), 0.0002, 0.006) * 2.6
blast = lowpass(n, 1000) * env(len(n), 0.0003, 0.045) * 4.0
gap = highpass(lowpass(n, 5000), 1800) * env(len(n), 0.0003, 0.012) * 1.2
boom = lowpass(n, 160) * env(len(n), 0.001, 0.09) * 4.6
tail = lowpass(noise(1.0), 1000) * env(len(n), 0.02, 0.35) * 1.0
save("shot_357.wav", crack + blast + gap + boom + tail + ring(95, 1.0, 0.06, 1.0), 0.98)

# --- C4 breaching charge: a huge, flat crack (the detonation wave), a deep thump that
#     goes on shaking the room, a rattle of debris, and a long rumbling tail.
n = noise(3.2)
crack = highpass(n, 1500) * env(len(n), 0.0001, 0.012) * 3.0
blast = lowpass(n, 700) * env(len(n), 0.0002, 0.09) * 5.0
thump = lowpass(n, 90) * env(len(n), 0.002, 0.35) * 9.0
rumble = lowpass(noise(3.2), 260) * env(len(n), 0.05, 1.1) * 2.2
debris = np.zeros(len(n))
for k in range(26):
    at = int(SR * (0.08 + rng.uniform(0.0, 1.3)))
    bit = mix(burst(0.03, 1200, 0.0002, 0.008), ring(rng.uniform(900, 3200), 0.05, 0.01, 0.3)) * rng.uniform(0.15, 0.6)
    debris[at:at + len(bit)] += bit[:max(0, len(n) - at)]
save("c4_blast.wav", crack + blast + thump + rumble + debris + ring(45, 3.2, 0.5, 2.0), 0.99)
# The firing module's beep (a timer charge counting down) and its two-tone "armed" chirp.
save("c4_beep.wav", pad(ring(3200, 0.09, 0.05, 1.0) * np.clip(t(0.09) / 0.004, 0, 1), 0.12), 0.45)
save("c4_arm.wav", pad(np.concatenate([ring(2400, 0.07, 0.04, 1.0), ring(3600, 0.09, 0.05, 1.0)]), 0.2), 0.4)
# The clacker: the lever squeezed home - a dry plastic snap and the spring.
snap = mix(burst(0.015, 1500, 0.0001, 0.004) * 1.2, ring(1900, 0.05, 0.012, 0.4), ring(5200, 0.03, 0.006, 0.2))
save("clacker_click.wav", pad(snap, 0.1), 0.7)
# A wood door giving way: a splitting crack, the panel tearing, pieces clattering down.
n = noise(1.4)
split = highpass(n, 900) * env(len(n), 0.0003, 0.03) * 2.0
tear = lowpass(n, 1800) * env(len(n), 0.01, 0.18) * 1.6
thud = lowpass(n, 160) * env(len(n), 0.003, 0.12) * 2.5
clatter = np.zeros(len(n))
for k in range(12):
    at = int(SR * (0.15 + rng.uniform(0.0, 0.9)))
    bit = mix(burst(0.02, 600, 0.0002, 0.01), ring(rng.uniform(300, 900), 0.06, 0.02, 0.4)) * rng.uniform(0.3, 0.8)
    clatter[at:at + len(bit)] += bit[:max(0, len(n) - at)]
save("door_break.wav", split + tear + thud + clatter, 0.9)
# A steel door torn off its hinges: a bang and a long metal clang as it lands.
n = noise(1.8)
bang = lowpass(n, 1200) * env(len(n), 0.0005, 0.05) * 2.5
clang = mix(ring(310, 1.8, 0.5, 0.8), ring(740, 1.4, 0.35, 0.5), ring(1530, 1.0, 0.2, 0.3))
land = np.roll(pad(mix(burst(0.04, 400, 0.0005, 0.03) * 1.5, ring(220, 0.5, 0.15, 0.7)), 1.8), int(SR * 0.55))
save("door_break_steel.wav", bang + clang + land[:len(n)], 0.9)
# Ringing ears: a pure high tone with a slight beat, for after a blast (faded in game).
tt = t(6.0)
tone = np.sin(2 * np.pi * 4100 * tt) * 0.7 + np.sin(2 * np.pi * 4113 * tt) * 0.3
save("ear_ring.wav", tone * np.clip(tt / 0.05, 0, 1), 0.35)

# --- M67: the pin dragged out of the fuze (a metallic scrape and click), the spoon's
#     ping as it flies off, a clunk off the floor, and the frag's bang: a sharper crack
#     than the C4 with fragments whining off for a moment.
scrape = highpass(noise(0.12), 3000) * env(int(SR * 0.12), 0.01, 0.06) * 0.6
save("grenade_pin.wav", pad(mix(scrape, np.roll(pad(ring(4200, 0.04, 0.01, 0.6), 0.12), int(SR * 0.09))[:len(scrape)]), 0.2), 0.6)
save("grenade_spoon.wav", pad(mix(ring(5300, 0.35, 0.12, 0.6), ring(7900, 0.25, 0.08, 0.3), burst(0.01, 2500, 0.0001, 0.003)), 0.4), 0.45)
save("grenade_bounce.wav", pad(mix(burst(0.03, 500, 0.0003, 0.012) * 1.4, ring(380, 0.12, 0.04, 0.6), ring(1150, 0.08, 0.02, 0.3)), 0.18), 0.7)
n = noise(2.6)
crack = highpass(n, 2000) * env(len(n), 0.0001, 0.008) * 3.5
blast = lowpass(n, 900) * env(len(n), 0.0002, 0.06) * 4.5
thump = lowpass(n, 110) * env(len(n), 0.002, 0.25) * 7.0
rumble = lowpass(noise(2.6), 300) * env(len(n), 0.04, 0.8) * 1.8
whine = np.zeros(len(n))
for k in range(9):
    at = int(SR * rng.uniform(0.01, 0.25))
    f0 = rng.uniform(1800, 4200)
    tt = t(0.25)
    w = np.sin(2 * np.pi * (f0 * tt - 1800 * tt * tt)) * env(len(tt), 0.01, 0.12) * rng.uniform(0.05, 0.15)
    whine[at:at + len(w)] += w[:max(0, len(n) - at)]
save("frag_blast.wav", crack + blast + thump + rumble + whine, 0.99)

# --- Doors: the latch and a short hinge creak opening; the panel meeting its frame and the
#     latch snapping shut. A supply cache's ping, and a perk bought.
latch = mix(burst(0.02, 1400, 0.0002, 0.006) * 1.0, ring(1250, 0.05, 0.015, 0.4), ring(2700, 0.04, 0.01, 0.2))
tt = t(0.55)
creak = np.zeros(len(tt))
phase = 0.0
for i in range(len(tt)):      # stick-slip: a rasp of little clicks whose pitch wanders
    f0 = 55 + 28 * np.sin(2 * np.pi * 1.3 * tt[i]) + 9 * np.sin(2 * np.pi * 5.1 * tt[i])
    phase += f0 / SR
    creak[i] = np.exp(-(phase % 1.0) * 14.0)
creak = (creak - np.mean(creak)) * np.sin(np.pi * np.clip(tt / 0.55, 0, 1)) ** 1.5
creak = mix(highpass(creak, 500), creak * np.sin(2 * np.pi * 880 * tt) * 0.5) * 0.35
swing = lowpass(noise(0.55), 350) * np.sin(np.pi * np.clip(tt / 0.55, 0, 1)) * 0.5
opening = pad(latch, 0.75)
body = creak[:len(tt)] + swing[:len(tt)]
opening[int(SR * 0.08):int(SR * 0.08) + len(body)] += body
save("door_open.wav", opening, 0.6)
shut = mix(burst(0.05, 300, 0.0004, 0.03) * 1.6, ring(140, 0.2, 0.05, 0.9), ring(310, 0.12, 0.03, 0.4))
closing = pad(np.concatenate([lowpass(noise(0.12), 400) * np.linspace(0, 0.25, int(SR * 0.12)), shut]), 0.5)
closing[int(SR * 0.15):int(SR * 0.15) + len(latch)] += latch * 0.6
save("door_close.wav", closing, 0.7)
save("cache_ping.wav", pad(mix(ring(1320, 0.5, 0.14, 0.7), ring(1980, 0.5, 0.1, 0.35)) * np.clip(t(0.5) / 0.004, 0, 1), 0.55), 0.4)
chime = np.zeros(int(SR * 0.9))
for k, f0 in enumerate([523.25, 659.25, 783.99]):
    at = int(SR * 0.09 * k)
    note = mix(ring(f0, 0.6, 0.22, 0.6), ring(f0 * 2, 0.6, 0.12, 0.2)) * np.clip(t(0.6) / 0.004, 0, 1)
    chime[at:at + len(note)] += note
save("perk_buy.wav", chime, 0.45)

# --- M1 Garand: the en-bloc clip's "ping" as the empty clip flies out after the 8th shot
#     (a sprung steel strip ringing), and the clip pushed down into the well (a clack).
ping = mix(ring(2480, 0.6, 0.16, 0.7), ring(3950, 0.45, 0.10, 0.45), ring(6100, 0.3, 0.05, 0.25), burst(0.01, 3000, 0.0001, 0.003))
save("garand_ping.wav", pad(ping, 0.65), 0.6)
save("garand_clip_in.wav", pad(mix(burst(0.03, 900, 0.0003, 0.015) * 1.2, ring(1400, 0.08, 0.025, 0.4), ring(620, 0.1, 0.03, 0.4)), 0.2), 0.7)

# --- Dynamite: a match struck (a rasp, then the flare's hiss), the fuse sizzling (a
#     spitting crackle: loops), and the blast - one hard crack and a deep, round thump,
#     no fragments whining off (paper, not steel).
rasp = highpass(noise(0.18), 1800) * env(int(SR * 0.18), 0.02, 0.09) * 0.9
flare = lowpass(highpass(noise(0.6), 900), 5000) * env(int(SR * 0.6), 0.03, 0.35) * 0.45
save("match_strike.wav", pad(mix(rasp, np.roll(pad(flare, 0.8), int(SR * 0.12))[:int(SR * 0.8)]), 0.8), 0.6)
n = noise(1.0)
hiss = lowpass(highpass(n, 2500), 7000) * 0.35
spits = np.zeros(len(n))
for k in range(60):
    at = int(SR * rng.uniform(0.0, 0.98))
    s = burst(0.012, 3000, 0.0001, 0.004) * rng.uniform(0.3, 0.9)
    spits[at:at + len(s)] += s[:max(0, len(n) - at)]
fade = np.ones(len(n))
fade[:200] = np.linspace(0, 1, 200)
fade[-200:] = np.linspace(1, 0, 200)
save("fuse_sizzle.wav", (hiss + spits) * fade, 0.5)
n = noise(2.8)
crack = highpass(n, 1800) * env(len(n), 0.0001, 0.01) * 3.5
blast = lowpass(n, 700) * env(len(n), 0.0002, 0.08) * 5.0
thump = lowpass(n, 90) * env(len(n), 0.002, 0.32) * 8.0
rumble = lowpass(noise(2.8), 260) * env(len(n), 0.05, 0.9) * 2.0
save("dynamite_blast.wav", crack + blast + thump + rumble, 0.99)

# --- .44 Magnum from the Model 29's 6.5 in barrel: the .357's crack with more behind it -
#     a heavier blast and a deeper, longer boom. A revolver: no action noise.
n = noise(1.1)
crack = highpass(n, 2900) * env(len(n), 0.0002, 0.007) * 2.5
blast = lowpass(n, 900) * env(len(n), 0.0003, 0.055) * 4.4
gap = highpass(lowpass(n, 4500), 1600) * env(len(n), 0.0003, 0.013) * 1.2
boom = lowpass(n, 140) * env(len(n), 0.001, 0.11) * 5.2
tail = lowpass(noise(1.1), 900) * env(len(n), 0.02, 0.4) * 1.05
save("shot_44.wav", crack + blast + gap + boom + tail + ring(82, 1.1, 0.07, 1.1), 0.98)

# --- .50 AE from the Desert Eagle: the biggest handgun sound here - a flat, hard crack,
#     a huge blast and boom, and the heavy slide slamming back and home behind it.
n = noise(1.2)
crack = highpass(n, 2600) * env(len(n), 0.0002, 0.008) * 2.6
blast = lowpass(n, 800) * env(len(n), 0.0003, 0.065) * 5.0
boom = lowpass(n, 120) * env(len(n), 0.001, 0.13) * 6.0
tail = lowpass(noise(1.2), 850) * env(len(n), 0.02, 0.45) * 1.1
slam = np.roll(pad(mix(burst(0.035, 800, 0.0003, 0.012), ring(1200, 0.12, 0.025, 0.5), ring(2600, 0.06, 0.012, 0.25)), 1.2), int(SR * 0.05))
save("shot_50ae.wav", crack + blast + boom + tail + slam[:len(n)] * 0.7 + ring(70, 1.2, 0.08, 1.2), 0.99)

# --- 5.7x28mm from the P90: a small, sharp, supersonic crack with not much behind it,
#     and the light bolt rattling.
n = noise(0.7)
crack = highpass(n, 3600) * env(len(n), 0.0002, 0.005) * 2.6
blast = lowpass(n, 1500) * env(len(n), 0.0004, 0.022) * 2.2
boom = lowpass(n, 260) * env(len(n), 0.001, 0.04) * 1.8
tail = lowpass(noise(0.7), 1600) * env(len(n), 0.012, 0.2) * 0.7
rattle = np.roll(pad(mix(burst(0.02, 1500, 0.0003, 0.006), ring(2400, 0.06, 0.012, 0.3)), 0.7), int(SR * 0.022))
save("shot_57.wav", crack + blast + boom + tail + rattle[:len(n)] * 0.6, 0.93)

# --- 4.6x30mm from the MP7's 7 in barrel: sharper and thinner still.
n = noise(0.65)
crack = highpass(n, 4000) * env(len(n), 0.0002, 0.0045) * 2.7
blast = lowpass(n, 1700) * env(len(n), 0.0004, 0.02) * 2.0
boom = lowpass(n, 300) * env(len(n), 0.001, 0.035) * 1.5
tail = lowpass(noise(0.65), 1800) * env(len(n), 0.012, 0.18) * 0.65
rattle = np.roll(pad(mix(burst(0.018, 1800, 0.0003, 0.005), ring(2900, 0.05, 0.01, 0.3)), 0.65), int(SR * 0.02))
save("shot_46.wav", crack + blast + boom + tail + rattle[:len(n)] * 0.6, 0.92)

# --- one of the dead (Zombies mode): a long, low, wet groan - a slack throat's buzz that
#     sags in pitch and wavers, through two mouth resonances, with breath over it.
sec = 1.7
tt = t(sec)
pitch = 92.0 * (1.0 - 0.22 * tt / sec) + 5.0 * np.sin(2 * np.pi * 5.3 * tt) + 9.0 * np.cumsum(rng.normal(0, 1, len(tt))) / np.sqrt(SR)
phase = 2 * np.pi * np.cumsum(pitch) / SR
buzz = np.zeros(len(tt))
for h in range(1, 14):
    buzz += np.sin(h * phase + rng.uniform(0, 6.28)) / h ** 1.1
rough = 1.0 + 0.35 * lowpass(noise(sec), 40) * 6.0                 # the gargle in it
throat = lowpass(buzz * rough, 620) * 1.0 + highpass(lowpass(buzz * rough, 1350), 900) * 0.8
breath = highpass(lowpass(noise(sec), 2200), 500) * 0.12
swell = np.clip(tt / 0.25, 0, 1) * np.clip((sec - tt) / 0.6, 0, 1) * (0.75 + 0.25 * np.sin(2 * np.pi * 0.9 * tt + 1.0))
save("zombie_groan.wav", (throat + breath) * swell, 0.8)
