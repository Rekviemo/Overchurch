#!/usr/bin/env python3
"""Генерирует короткие «голоса» для печати текста в диалогах (в духе Undertale):
assets/audio/sfx/voice_square.wav, voice_soft.wav, voice_low.wav. Высоту задаёт
DialogueBox (pitch_scale по персонажу). Запуск: python3 tools/make_voice_blips.py"""
import math, struct, wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets/audio/sfx"
BASE = 440.0


def write(name, fn, dur=0.055, vol=0.35):
    n = int(RATE * dur)
    frames = bytearray()
    for i in range(n):
        t = i / RATE
        attack = min(1.0, i / (RATE * 0.004))
        decay = (1.0 - i / n) ** 1.6
        v = fn(t) * attack * decay * vol
        frames += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(frames))


def square(t):
    return 1.0 if math.sin(2 * math.pi * BASE * t) >= 0 else -1.0


def triangle(t):
    p = (BASE * t) % 1.0
    return 4 * abs(p - 0.5) - 1


def low(t):
    # Пила октавой ниже с лёгкой второй гармоникой: глухой, «тяжёлый» голос.
    p = (BASE * 0.5 * t) % 1.0
    return 0.7 * (2 * p - 1) + 0.3 * math.sin(2 * math.pi * BASE * t)


OUT.mkdir(parents=True, exist_ok=True)
write("voice_square", square, vol=0.22)
write("voice_soft", triangle, vol=0.45)
write("voice_low", low, dur=0.06, vol=0.35)
print("ok")
