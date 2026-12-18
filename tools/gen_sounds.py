#!/usr/bin/env python3
"""Synthesise Sigil's own swap sounds as WAV files the game can play.

Usage: python3 tools/gen_sounds.py   (plain Python, nothing to install)

The game's sounds differ a lot in loudness and an addon cannot turn one up
or down. These are made here instead, all brought to the same level, and
written three times: quiet, normal and loud. The "Sound volume" option picks
which file is played.
"""
import math, os, random, struct, sys, wave

OUT = os.path.join(os.path.dirname(__file__), "..", "Sigil", "Media", "Sounds")
RATE = 44100                     # 16-bit mono at this rate is what other addons ship on this client
# Level of the loudest tenth of a second, as a fraction of full scale.
LEVELS = {"_quiet": 0.045, "": 0.11, "_loud": 0.27}
PEAK = 0.97


def tone(freq, seconds, decay, partials=((1, 1.0),), attack=0.004):
    """Partials of one note, each (ratio, strength), dying away together."""
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(env * sum(a * math.sin(2 * math.pi * freq * r * t) for r, a in partials))
    return out


def mix(*parts):
    """Each part is (start in seconds, samples)."""
    n = max(int(at * RATE) + len(s) for at, s in parts)
    out = [0.0] * n
    for at, s in parts:
        o = int(at * RATE)
        for i, v in enumerate(s):
            out[o + i] += v
    return out


def pluck(freq, seconds, damping=0.996):
    """A plucked string (Karplus-Strong)."""
    rng = random.Random(7)
    period = int(RATE / freq)
    ring = [rng.uniform(-1, 1) for _ in range(period)]
    out = []
    for i in range(int(seconds * RATE)):
        v = ring[i % period]
        ring[i % period] = damping * 0.5 * (v + ring[(i + 1) % period])
        out.append(v)
    return out


def knock(freq, seconds):
    rng = random.Random(3)
    body = tone(freq, seconds, 0.03, ((1, 1.0), (2.4, 0.35)), attack=0.001)
    return [v + 0.5 * rng.uniform(-1, 1) * math.exp(-i / RATE / 0.004) for i, v in enumerate(body)]


def beep(freq, seconds):
    out = []
    n = int(seconds * RATE)
    for i in range(n):
        t = i / RATE
        edge = min(1.0, t / 0.005, (seconds - t) / 0.005)
        out.append(edge * (math.sin(2 * math.pi * freq * t) + 0.3 * math.sin(2 * math.pi * freq * 3 * t)))
    return out


def sounds():
    bell = ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12))
    soft = ((1, 1.0), (2, 0.25), (3, 0.08))
    return {
        "bell": tone(880, 0.9, 0.22, bell),
        "chime": tone(1318.5, 0.7, 0.16, soft),
        "double": mix((0, tone(1318.5, 0.5, 0.12, soft)), (0.14, tone(1760, 0.6, 0.14, soft))),
        "glass": tone(2093, 0.4, 0.07, ((1, 1.0), (2.01, 0.3))),
        "harp": pluck(523.25, 0.8),
        "wood": knock(820, 0.15),
        "gong": tone(220, 1.2, 0.35, ((1, 1.0), (1.48, 0.6), (2.01, 0.45), (2.74, 0.3)), attack=0.02),
        "rise": mix((0, tone(1046.5, 0.3, 0.08, soft)), (0.1, tone(1318.5, 0.3, 0.08, soft)),
                    (0.2, tone(1568, 0.6, 0.14, soft))),
        "beeps": mix((0, beep(1000, 0.08)), (0.14, beep(1000, 0.08))),
    }


def loudest_window(samples, seconds=0.1):
    """RMS of the loudest stretch of that length."""
    n = min(len(samples), int(seconds * RATE))
    squares = [v * v for v in samples]
    total = sum(squares[:n])
    best = total
    for i in range(n, len(squares)):
        total += squares[i] - squares[i - n]
        best = max(best, total)
    return math.sqrt(best / n)


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in samples))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, samples in sounds().items():
        level = loudest_window(samples)
        # A very short sound (the wood block) has peaks too high for its
        # level: it is held at full scale and ends up a little softer.
        peak = max(abs(v) for v in samples)
        held = min(1.0, PEAK * level / (peak * LEVELS["_loud"]))
        for suffix, target in LEVELS.items():
            gain = held * target / level
            write_wav(os.path.join(OUT, name + suffix + ".wav"), [v * gain for v in samples])
        print(f"{name}: {len(samples) / RATE:.2f}s, loud peak {peak * held * LEVELS['_loud'] / level:.2f}"
              + ("" if held == 1.0 else f", held to {held:.0%} of the level"))


if __name__ == "__main__":
    sys.exit(main())
