"""Procedural WAV generator for mechanical utility sounds in Zombie Mode.

Zombie vocals, player melee impacts, and bullet flesh hits use curated CC0
samples documented in assets/audio/zombie/README.md and are not overwritten here.
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "zombie"
SAMPLE_RATE = 22050


def _write_wav(filename: str, samples: list[float]) -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	peak = max(1e-6, max(abs(s) for s in samples))
	norm = min(1.0, 0.9 / peak)
	pcm = bytearray()
	for s in samples:
		val = max(-32767, min(32767, int(s * norm * 32767.0)))
		pcm.extend(struct.pack("<h", val))
	with wave.open(str(OUT / filename), "wb") as wf:
		wf.setnchannels(1)
		wf.setsampwidth(2)
		wf.setframerate(SAMPLE_RATE)
		wf.writeframes(bytes(pcm))


def _lowpass(samples: list[float], cutoff_hz: float) -> list[float]:
	rc = 1.0 / (2.0 * math.pi * cutoff_hz)
	dt = 1.0 / SAMPLE_RATE
	alpha = dt / (rc + dt)
	out: list[float] = []
	prev = 0.0
	for s in samples:
		prev = prev + alpha * (s - prev)
		out.append(prev)
	return out


def _wood_repair(seed: int) -> list[float]:
	rng = random.Random(seed)
	n = int(0.28 * SAMPLE_RATE)
	raw: list[float] = []
	for i in range(n):
		sec = float(i) / SAMPLE_RATE
		body = math.sin(sec * 220.0 * math.tau) * math.exp(-sec * 28.0)
		ping = math.sin(sec * 1120.0 * math.tau) * math.exp(-sec * 42.0) * 0.45
		crack = rng.uniform(-1.0, 1.0) * math.exp(-sec * 55.0) * 0.35
		raw.append(body + ping + crack)
	return _lowpass(raw, 2800.0)


def _click() -> list[float]:
	rng = random.Random(19)
	n = int(0.065 * SAMPLE_RATE)
	out: list[float] = []
	for i in range(n):
		sec = float(i) / SAMPLE_RATE
		snap = math.sin(sec * 1850.0 * math.tau) * math.exp(-sec * 180.0)
		tail = rng.uniform(-1.0, 1.0) * math.exp(-sec * 120.0) * 0.4
		out.append(snap + tail)
	return _lowpass(out, 4500.0)


def main() -> None:
	_write_wav("barricade_repair.wav", _wood_repair(83))
	_write_wav("flashlight_click.wav", _click())
	print("Generated Zombie Mode utility audio assets cleanly.")


if __name__ == "__main__":
	main()
