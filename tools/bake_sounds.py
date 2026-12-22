# /// script
# dependencies = ["numpy", "scipy"]
# ///
"""Builds the game's gunshots and footsteps. Run from the game folder: uv run tools/bake_sounds.py

Gunshots start from the recordings in sounds/raw/. Measured, those die away within 20 ms, hold little
under 200 Hz and are all cut to one peak, so a sniper came out quieter than a rifle. Each shot gets its
body held up, a low thump and a crack on the front. The open-air tail, the ring of
a room and the far-off boom are separate files, so the game picks them by where the shot is.

Footsteps are made here: a heel and then a toe, each a thud plus the many small knocks of the surface.
"""
import glob
import os

import numpy as np
from scipy import signal
from scipy.io import wavfile

R = 48000
OUT = "sounds"
rng = np.random.default_rng(7)

LOUD = -19.0  # every shot's RMS in dB over its first 200 ms; how loud each gun plays is `loud` in weapons.gd
# sub: the thump's start and end in Hz, its decay in seconds, its level. crack: level of the snap on the
# front. hold: how far the body is held up, 0..1, and body: the seconds it then takes to fade.
# tail: seconds the open-air tail takes to die, its level in dB, and its brightness in Hz.
GUNS = {
    "pistol": dict(sub=(190, 95, 0.028, 0.30), crack=0.45, hold=0.30, body=0.035, tail=(0.7, -30, 3000)),
    "smg": dict(sub=(170, 90, 0.024, 0.28), crack=0.35, hold=0.25, body=0.028, tail=(0.6, -32, 3000)),
    "rifle": dict(sub=(150, 70, 0.036, 0.36), crack=0.55, hold=0.35, body=0.050, tail=(1.1, -28, 2800)),
    "lmg": dict(sub=(130, 62, 0.040, 0.28), crack=0.40, hold=0.35, body=0.050, tail=(1.1, -28, 2200)),
    "shotgun": dict(sub=(115, 58, 0.050, 0.26), crack=0.45, hold=0.26, body=0.050, tail=(1.3, -26, 1900)),
    "sniper": dict(sub=(130, 58, 0.055, 0.30), crack=0.80, hold=0.42, body=0.075, tail=(2.0, -23, 2600)),
    "bot": dict(sub=(140, 70, 0.034, 0.30), crack=0.45, hold=0.32, body=0.045, tail=(1.0, -28, 2400)),
}


def band(x, low, high, order=2):
    if low:
        x = signal.sosfilt(signal.butter(order, low, "high", fs=R, output="sos"), x)
    if high:
        x = signal.sosfilt(signal.butter(order, high, "low", fs=R, output="sos"), x)
    return x


def rms_db(x, seconds):
    a = np.abs(x)
    on = np.argmax(a > a.max() * 0.1)
    x = band(x, 180, None)  # the low end left out: ears and small speakers barely count it
    return 20 * np.log10(np.sqrt(np.mean(x[on:on + int(seconds * R)] ** 2)) + 1e-12)


def limit(x, ceiling=0.93):
    """Brings peaks under the ceiling by turning the moment down, so loudness does not turn into crackle."""
    n = int(0.0015 * R)
    padded = np.pad(np.abs(x), n)
    peak = np.lib.stride_tricks.sliding_window_view(padded, 2 * n + 1).max(axis=1)
    gain = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
    smooth = np.convolve(np.pad(gain, n, mode="edge"), np.ones(2 * n + 1) / (2 * n + 1), "valid")
    return np.clip(x * np.minimum(smooth, 1.0), -ceiling, ceiling)


def to_loudness(x, target, seconds, squeeze=5.0):
    """Up to `target`, but never pushing peaks more than `squeeze` dB into the limiter: past that the
    low end flattens into a hum."""
    x = x / np.abs(x).max()
    want = target - rms_db(x, seconds)
    for _ in range(6):  # the limiter takes a little back each time
        gain = min(want, squeeze)
        y = limit(x * 10 ** (gain / 20))
        want += target - rms_db(y, seconds)
    return y


def save(name, x, fade=0.02):
    n = int(fade * R)
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    wavfile.write(f"{OUT}/{name}.wav", R, (x * 32767).astype(np.int16))


def shot(raw, g):
    a = np.abs(raw)
    on = max(0, int(np.argmax(a > a.max() * 0.1)) - int(0.001 * R))  # no dead time after the trigger
    x = raw[on:on + int(0.55 * R)]
    t = np.arange(len(x)) / R
    # Hold the body up: the quieter it has become, the more it is lifted, up to 16 dB.
    env = np.sqrt(signal.sosfiltfilt(signal.butter(1, 45, fs=R, output="sos"), x * x).clip(1e-10))
    env /= env.max()
    x = x * np.minimum(env ** -g["hold"], 10 ** (16 / 20)) * np.exp(-np.maximum(t - 0.012, 0) / g["body"] * 0.7)
    x = band(x, 110, None, 4)  # the thump below brings the low end, at a level of its own
    x /= np.abs(x).max()
    f0, f1, decay, level = g["sub"]
    freq = f1 + (f0 - f1) * np.exp(-t / (decay * 0.5))
    x = x + level * np.sin(2 * np.pi * np.cumsum(freq) / R) * np.exp(-t / decay) * np.minimum(t / 0.0015, 1)
    x = x + g["crack"] * band(rng.normal(0, 0.5, len(x)), 2500, 11000) * np.exp(-t / 0.005)
    return np.tanh(x)


def tail_of(dry, seconds, bright):
    """The shot heard back from open country: a few separate echoes, then a wash that darkens as it fades."""
    n = int((seconds + 0.25) * R)
    t = np.arange(n) / R
    wash = rng.normal(0, 1, n)
    ir = np.zeros(n)
    for k, share in enumerate([1.0, 0.45, 0.2]):
        ir += band(wash, 60, bright * share) * np.exp(-6.9 * t / (seconds * (0.45 + 0.28 * k))) * (0.6 + 0.4 * k)
    ir *= np.clip((t - 0.012) / 0.05, 0, 1)
    for _ in range(7):
        at = rng.uniform(0.07, 0.42)
        i = int(at * R)
        ir[i:i + 480] += rng.normal(0, 1, 480) * np.hanning(480) * 1.6 * np.exp(-at * 4 / seconds)
    return band(signal.fftconvolve(band(dry, 130, None, 1), ir)[:n], 70, None)


def room_of(dry):
    """The shot between four walls: dense, bright, over in a third of a second."""
    n = int(0.45 * R)
    t = np.arange(n) / R
    ir = band(rng.normal(0, 1, n), 140, 5500) * np.exp(-6.9 * t / 0.34)
    for at in [0.007, 0.011, 0.016, 0.023, 0.031]:
        ir[int(at * R)] += rng.choice([-1, 1]) * 9 * np.exp(-at * 30)
    return signal.fftconvolve(band(dry, 130, None, 1), ir)[:n]


def guns():
    for name, g in GUNS.items():
        takes = sorted(glob.glob(f"{OUT}/raw/{name}_*.wav"))
        dry = None
        seconds, level, bright = g["tail"]
        for i, path in enumerate(takes, 1):
            raw = wavfile.read(path)[1].astype(float) / 32768
            x = shot(raw, g)
            dry = x if dry is None else dry
            x = to_loudness(x, LOUD, 0.2)
            if name == "bot":  # heard from where the bot stands, so its tail comes along in one file
                back = to_loudness(tail_of(dry, seconds, bright), level, 0.4)
                x = limit(np.pad(x, (0, len(back) - len(x))) + back)
            save(f"{name}_{i}", x, 0.05)
        if name == "bot":
            continue
        save(f"{name}_tail", to_loudness(tail_of(dry, seconds, bright), level, 0.4), 0.2)
        save(f"{name}_room", to_loudness(room_of(dry), LOUD - 5.0, 0.2), 0.05)
    # From far off the crack is gone and what arrives is a soft-edged boom with its echoes.
    far = band(np.pad(dry, (0, R)), 80, 900)
    far = far + 0.5 * np.pad(tail_of(dry, 1.2, 700), (0, R))[:len(far)] / 12
    save("bot_far", to_loudness(far, -17.0, 0.3), 0.3)


def bot_guns():
    """Each gun as a bot fires it: the shot and its open-air tail in one file, since it is heard from where the bot stands."""
    read = lambda path: wavfile.read(path)[1].astype(float) / 32767
    for name in GUNS:
        if name in ("bot", "rifle"):  # a bot's rifle has recordings of its own
            continue
        tail = read(f"{OUT}/{name}_tail.wav")
        for i in range(1, len(glob.glob(f"{OUT}/raw/{name}_*.wav")) + 1):
            x = read(f"{OUT}/{name}_{i}.wav")
            save(f"bot_{name}_{i}", limit(np.pad(x, (0, max(0, len(tail) - len(x)))) + tail), 0.2)


def grains(n, count, low, high, ring, spread):
    """Many small knocks, each a short ring at its own pitch: what makes sand hiss and gravel crunch."""
    out = np.zeros(n)
    for _ in range(count):
        at = int(min(rng.gamma(2.0, spread / 2), n / R - 0.01) * R)
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        m = min(int(ring * 6 * R), n - at)
        t = np.arange(m) / R
        out[at:at + m] += rng.exponential(1) * rng.choice([-1, 1]) * np.sin(2 * np.pi * f * t) * np.exp(-t / ring)
    return out


def contact(surface, n, hard):
    """One part of the foot coming down. hard: 1 for the heel, less for the toe."""
    t = np.arange(n) / R
    noise = rng.normal(0, 1, n)

    def thud(freq, decay):
        body = band(noise, freq * 0.5, freq * 1.8) * 3 + np.sin(2 * np.pi * freq * rng.uniform(0.93, 1.07) * t) * 0.3
        return body * np.exp(-t / decay) * np.minimum(t / 0.002, 1)

    def unit(x):
        return x / (np.abs(x).max() + 1e-9)

    if surface == "sand":
        return 0.55 * hard * unit(thud(80, 0.022)) + 0.55 * unit(grains(n, 420, 900, 5200, 0.0007, 0.045))
    if surface == "grass":
        blades = band(noise, 1800, 7500) * np.clip(t / 0.015, 0, 1) * np.exp(-t / 0.032)
        return 0.6 * hard * unit(thud(88, 0.020)) + 0.32 * unit(blades) + 0.22 * unit(grains(n, 90, 1200, 5000, 0.0009, 0.05))
    if surface == "dirt":
        return 0.6 * hard * unit(thud(105, 0.018)) + 0.6 * unit(grains(n, 120, 700, 3800, 0.0015, 0.032))
    if surface == "stone":
        tap = band(noise, 900, 4200) * np.exp(-t / 0.0045)
        return hard * (0.45 * unit(thud(190, 0.012)) + 0.7 * unit(tap)) + 0.16 * unit(grains(n, 60, 2000, 7000, 0.0008, 0.03))
    # wood: a board has many pitches that do not agree, each dying at its own rate
    board = np.zeros(n)
    for f, level, decay in [(98, 0.7, 0.030), (171, 0.9, 0.028), (268, 0.8, 0.024), (415, 0.65, 0.018), (690, 0.5, 0.012), (1130, 0.35, 0.008)]:
        board += level * np.sin(2 * np.pi * f * rng.uniform(0.94, 1.06) * t + rng.uniform(0, 6)) * np.exp(-t / decay)
    tap = band(noise, 700, 3500) * np.exp(-t / 0.004)
    return hard * (0.7 * unit(board * np.minimum(t / 0.001, 1)) + 0.45 * unit(tap))


def steps():
    loud = {"sand": -24.0, "grass": -24.5, "dirt": -23.0, "stone": -22.0, "wood": -22.0}
    for surface, level in loud.items():
        for pace, gap, toe in [("walk", 0.105, 0.55), ("run", 0.048, 0.75)]:
            for i in range(1, 6):
                n = int(0.34 * R)
                x = contact(surface, n, 1.0)
                at = int(gap * rng.uniform(0.85, 1.15) * R)
                x[at:] += toe * rng.uniform(0.8, 1.1) * contact(surface, n - at, 0.7)
                save(f"step_{surface}_{pace}_{i}", to_loudness(band(x, 45, 14000), level, 0.15), 0.06)


def whizzes():
    """A round going past the ear: its snap, and the air closing behind it."""
    for i in range(1, 4):
        n = int(0.22 * R)
        t = np.arange(n) / R
        snap = band(rng.normal(0, 1, n), 2000, 9000) * np.exp(-t / 0.0025)
        air = signal.sosfilt(signal.butter(2, [700, 2600], "band", fs=R, output="sos"), rng.normal(0, 1, n))
        air *= np.minimum(t / 0.004, 1) * np.exp(-t / rng.uniform(0.035, 0.055))
        x = snap / np.abs(snap).max() + 0.5 * air / np.abs(air).max()
        save(f"whiz_{i}", to_loudness(x, -22.0, 0.1), 0.05)


def clack(n, pitches, decay, grit, at=0.0, level=1.0):
    """Metal or hard plastic meeting: short rings that do not agree, and the scrape of the contact."""
    out = np.zeros(n)
    i = int(at * R)
    t = np.arange(n - i) / R
    for k, f in enumerate(pitches):
        out[i:] += np.sin(2 * np.pi * f * rng.uniform(0.98, 1.02) * t + rng.uniform(0, 6)) * np.exp(-t / (decay / (1 + k * 0.4))) / (1 + 0.35 * k)
    hit = band(rng.normal(0, 1, n - i), 1200, 9000) * np.exp(-t / 0.0035)
    out[i:] = out[i:] * 0.5 + grit * hit
    return level * out / np.abs(out).max()


def slide(n, at, length, low, high, level):
    """Something drawn along something else: metal on metal, cloth, a strap."""
    out = np.zeros(n)
    i, m = int(at * R), int(length * R)
    m = min(m, n - i)
    x = signal.sosfilt(signal.butter(2, [low, high], "band", fs=R, output="sos"), rng.normal(0, 1, m))
    x *= np.sin(np.linspace(0, np.pi, m)) ** 0.7 * (1 + 0.5 * np.sin(2 * np.pi * 38 * np.arange(m) / R))
    out[i:i + m] = level * x / np.abs(x).max()
    return out


def handling():
    """Reloads, and what the player puts on: every one of these is several small contacts, not one tone."""
    for i in range(1, 4):
        n = int(0.32 * R)
        save(f"mag_out_{i}", to_loudness(clack(n, [1450, 2380, 3710], 0.010, 0.9) + slide(n, 0.012, 0.12, 900, 4200, 0.28), -24, 0.15))
        thump = np.sin(2 * np.pi * 165 * np.arange(n) / R) * np.exp(-np.arange(n) / R / 0.018)
        save(f"mag_in_{i}", to_loudness(slide(n, 0.0, 0.07, 800, 3600, 0.22) + clack(n, [980, 1720, 2890], 0.014, 1.0, 0.07) + 0.5 * np.roll(thump, int(0.07 * R)) * (np.arange(n) > 0.07 * R), -22, 0.15))
        save(f"rack_{i}", to_loudness(clack(n, [1250, 2140, 3380], 0.009, 0.9, 0.0, 0.7) + slide(n, 0.01, 0.085, 1300, 6000, 0.3) + clack(n, [1080, 1890, 3050, 4400], 0.016, 1.1, 0.1), -22, 0.2))
        save(f"shell_{i}", to_loudness(clack(n, [720, 1330, 2250], 0.011, 0.7) + slide(n, 0.015, 0.06, 700, 3000, 0.3) + clack(n, [1900, 3100], 0.006, 0.8, 0.08, 0.45), -24, 0.15))
        save(f"click_{i}", to_loudness(clack(n, [2600, 4100], 0.004, 1.0), -30, 0.05))
    # A plate: velcro torn open, the plate pushed in, a slap to seat it. A medkit: a zip, then cloth wound round.
    n = int(1.1 * R)
    velcro = grains(n, 700, 1800, 7500, 0.0005, 0.10)
    x = 0.6 * velcro / np.abs(velcro).max() + slide(n, 0.34, 0.26, 300, 2200, 0.4)
    save("plate_on", to_loudness(x + clack(n, [310, 640, 1180], 0.022, 0.8, 0.66), -25, 0.8))
    n = int(1.3 * R)
    x = slide(n, 0.0, 0.32, 2200, 8500, 0.5)
    for at in (0.42, 0.7, 0.96):
        x += slide(n, at, 0.22, 500, 3800, 0.4)
    save("heal", to_loudness(x, -27, 1.0))
    n = int(0.5 * R)  # the player's own armour giving way
    x = clack(n, [420, 870, 1490, 2600], 0.045, 1.0) + 0.5 * grains(n, 90, 1500, 6000, 0.002, 0.09) / 3
    save("plate_break", to_loudness(x, -19, 0.2))


def grenades():
    """A pin, the casing knocking on the ground, and the blast near by and from across the island. They have a
    generator of their own, so adding them left every other sound as it was."""
    global rng
    kept, rng = rng, np.random.default_rng(41)
    n = int(0.42 * R)
    save("pin", to_loudness(clack(n, [3150, 4700, 6900], 0.02, 0.7) + clack(n, [1500, 2600], 0.012, 1.0, 0.16, 0.8), -26, 0.25))
    for i in range(1, 4):
        n = int(0.3 * R)
        save(f"bounce_{i}", to_loudness(clack(n, [620, 1130, 1840, 2950], 0.02, 0.8) + 0.4 * np.sin(2 * np.pi * 140 * np.arange(n) / R) * np.exp(-np.arange(n) / R / 0.02), -24, 0.12))
    n = int(3.2 * R)
    t = np.arange(n) / R
    noise = rng.normal(0, 1, n)
    snap = band(noise, 900, 12000) * np.exp(-t / 0.006)
    fall = 2 * np.pi * np.cumsum(38 + 85 * np.exp(-t / 0.05)) / R  # the punch, sinking from 120 to 38 Hz
    punch = np.sin(fall) * np.exp(-t / 0.24)
    roar = band(rng.normal(0, 1, n), 60, 900) * (0.75 * np.exp(-t / 0.16) + 0.16 * np.exp(-t / 0.8))
    earth = grains(n, 240, 500, 4200, 0.003, 0.5) * np.clip((t - 0.12) / 0.2, 0, 1)  # clods coming down
    echo = np.zeros(n)
    for at, level in ((0.19, 0.22), (0.34, 0.16), (0.61, 0.1)):
        k = int(at * R)
        echo[k:] += level * band(roar + punch, 50, 700)[:n - k]
    x = 0.55 * snap / np.abs(snap).max() + 0.95 * punch + 1.1 * roar / np.abs(roar).max() + 0.12 * earth / np.abs(earth).max() + echo
    save("blast", to_loudness(np.tanh(x * 1.5), -14.0, 0.35, 7.0), 0.4)
    far = band(np.tanh(x * 1.2), 30, 260, 3)
    save("blast_far", to_loudness(far, -17.0, 0.5), 0.5)
    rng = kept


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    guns()
    steps()
    whizzes()
    handling()
    bot_guns()
    grenades()
