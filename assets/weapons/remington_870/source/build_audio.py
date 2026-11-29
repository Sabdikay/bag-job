"""Synthesize the original game cues for the Remington 870 viewmodel."""

from array import array
from math import exp, pi, sin
from pathlib import Path
from random import Random
import sys
import wave


RATE = 44100
OUTPUT = Path(__file__).resolve().parents[3] / "audio" / "remington_870"


def render(name, duration, layers, seed):
    rng = Random(seed)
    samples = [0.0] * round(duration * RATE)
    for start, decay, strength, noise, tone, sweep in layers:
        low = 0.0
        high = 0.0
        offset = round(start * RATE)
        for i in range(offset, len(samples)):
            t = (i - offset) / RATE
            if t > decay * 9:
                break
            raw = rng.uniform(-1, 1)
            low += (raw - low) * noise
            high += (low - high) * min(0.008, noise * 0.55)
            resonances = sin(2 * pi * tone * (t + t * t * sweep))
            attack = min(t * 3500, 1.0)
            samples[i] += strength * attack * exp(-t / decay) * (low - high + 0.36 * resonances)
    peak = max(0.99, max(abs(sample) for sample in samples))
    pcm = array("h", (round(sample * 32000 / peak) for sample in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(OUTPUT / (name + ".wav")), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", ""))
        wav.writeframes(pcm.tobytes())


OUTPUT.mkdir(parents=True, exist_ok=True)
render("shot", 0.58, [
    (0.000, 0.018, 1.40, 0.86, 170, -6), (0.001, 0.065, 1.05, 0.10, 59, -1.2),
    (0.002, 0.112, 0.29, 0.33, 105, -0.6), (0.047, 0.088, 0.16, 0.26, 206, -0.3),
    (0.104, 0.082, 0.10, 0.15, 143, -0.4)], 870)
render("pump_back", 0.16, [
    (0.000, 0.018, 0.24, 0.50, 265, -1.5), (0.022, 0.024, 0.20, 0.32, 510, -1),
    (0.069, 0.012, 0.48, 0.75, 380, -2), (0.077, 0.013, 0.17, 0.34, 680, -1)], 871)
render("pump_forward", 0.16, [
    (0.000, 0.020, 0.24, 0.52, 335, 1), (0.031, 0.014, 0.13, 0.42, 535, 1),
    (0.079, 0.017, 0.46, 0.59, 174, -2), (0.083, 0.014, 0.27, 0.68, 784, -0.5)], 872)
render("eject", 0.15, [
    (0.000, 0.010, 0.24, 0.92, 1530, -1.0), (0.016, 0.017, 0.12, 0.75, 1120, -0.7)], 873)
render("insert", 0.17, [
    (0.000, 0.019, 0.19, 0.55, 421, -1), (0.036, 0.014, 0.28, 0.73, 755, -1.3),
    (0.052, 0.011, 0.22, 0.51, 322, -0.8)], 874)
render("equip", 0.28, [
    (0.000, 0.045, 0.14, 0.28, 110, -0.4), (0.059, 0.056, 0.13, 0.32, 76, 0.3),
    (0.131, 0.025, 0.25, 0.58, 193, -0.98)], 875)
render("dry", 0.10, [
    (0.000, 0.009, 0.32, 0.81, 980, -1.8), (0.008, 0.015, 0.19, 0.62, 585, -2)], 876)
