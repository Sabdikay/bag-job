"""Synthesize original Bag Job sound effects for the AA-12."""

from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
import wave


OUTPUT = Path(__file__).resolve().parents[3] / "audio" / "aa12"
SAMPLE_RATE = 44100


def render(name, duration, sound):
    random = Random(name)
    samples = array("h")
    low = 0.0
    for frame in range(int(duration * SAMPLE_RATE)):
        time = frame / SAMPLE_RATE
        noise = random.uniform(-1.0, 1.0)
        low += 0.18 * (noise - low)
        edge = min(1.0, time * 2200, (duration - time) * 170)
        value = max(-1.0, min(1.0, sound(time, noise, low) * edge))
        samples.append(round(32000 * value))
    with wave.open(str(OUTPUT / (name + ".wav")), "wb") as stream:
        stream.setparams((1, 2, SAMPLE_RATE, 0, "NONE", "not compressed"))
        stream.writeframes(samples.tobytes())


def resonant(t, frequency, decay):
    return 0.0 if t < 0.0 else sin(tau * frequency * t) * exp(-t * decay)


def shot(t, noise, low):
    reflection = exp(-22 * (t - 0.037)) if t >= 0.037 else 0.0
    return (0.82 * noise * exp(-87 * t) + 0.54 * low * exp(-20 * t)
            + 0.46 * resonant(t, 90, 55) + 0.18 * resonant(t, 142, 119)
            + 0.15 * reflection * low)


def drum_out(t, noise, low):
    drag = exp(-43 * (t - 0.027)) if t >= 0.027 else 0.0
    return (0.35 * (noise - low) * exp(-108 * t) + 0.23 * noise * drag
            + 0.48 * resonant(t - 0.024, 167, 42) + 0.12 * resonant(t, 832, 98))


def drum_in(t, noise, low):
    latch = exp(-80 * (t - 0.016)) if t >= 0.016 else 0.0
    return (0.38 * low * exp(-42 * t) + 0.38 * (noise - low) * latch
            + 0.53 * resonant(t, 134, 38) + 0.16 * resonant(t - 0.016, 981, 50))


def handling(t, noise, low):
    flutter = 0.5 + 0.5 * sin(tau * 28 * t)
    return (0.22 * (noise - low) * flutter * t * 17 * exp(-24 * t)
            + 0.27 * resonant(t - 0.039, 185, 60) + 0.10 * resonant(t - 0.039, 530, 50))


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    render("shot", 0.29, shot)
    render("drum_out", 0.16, drum_out)
    render("drum_in", 0.18, drum_in)
    render("handling", 0.15, handling)
