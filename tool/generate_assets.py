"""Generate Ninja Egg icon PNGs and sound WAVs (binaries not in git snapshot).

Run from project root:  python tool/generate_assets.py
"""
import math
import os
import struct
import wave

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def draw_icon(size):
    img = Image.new("RGB", (size, size), (23, 21, 43))
    d = ImageDraw.Draw(img)
    s = size / 512
    # moon
    d.ellipse([360 * s, 40 * s, 460 * s, 140 * s], fill=(255, 248, 225))
    d.ellipse([335 * s, 28 * s, 435 * s, 128 * s], fill=(23, 21, 43))
    # golden egg
    d.ellipse([156 * s, 90 * s, 356 * s, 370 * s], fill=(255, 183, 3))
    d.ellipse([200 * s, 140 * s, 250 * s, 240 * s], fill=(255, 224, 130))
    # bandana stripe
    d.rectangle([156 * s, 180 * s, 356 * s, 225 * s], fill=(108, 60, 233))
    d.polygon([(356 * s, 185 * s), (450 * s, 150 * s), (430 * s, 235 * s)],
              fill=(108, 60, 233))
    # eyes
    d.ellipse([215 * s, 245 * s, 240 * s, 270 * s], fill=(23, 21, 43))
    d.ellipse([275 * s, 245 * s, 300 * s, 270 * s], fill=(23, 21, 43))
    # basket
    d.polygon([(96 * s, 380 * s), (416 * s, 380 * s), (376 * s, 480 * s),
               (136 * s, 480 * s)], fill=(176, 125, 79))
    d.rectangle([86 * s, 366 * s, 426 * s, 392 * s], fill=(141, 90, 43))
    return img


def tone(path, notes, volume=0.5):
    rate = 22050
    frames = b""
    for freq, dur in notes:
        n = int(rate * dur)
        for i in range(n):
            env = 1 - i / n
            v = int(32767 * volume * env * math.sin(2 * math.pi * freq * i / rate))
            frames += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(frames)


def main():
    densities = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144,
                 "xxxhdpi": 192}
    for name, size in densities.items():
        folder = os.path.join(ROOT, "android", "app", "src", "main", "res",
                              f"mipmap-{name}")
        os.makedirs(folder, exist_ok=True)
        draw_icon(size).save(os.path.join(folder, "ic_launcher.png"))
    audio = os.path.join(ROOT, "assets", "audio")
    os.makedirs(audio, exist_ok=True)
    tone(os.path.join(audio, "click.wav"), [(880, 0.07)])
    tone(os.path.join(audio, "catch.wav"), [(660, 0.08), (990, 0.1)])
    tone(os.path.join(audio, "golden.wav"),
         [(880, 0.09), (1175, 0.09), (1568, 0.16)])
    tone(os.path.join(audio, "rotten.wav"), [(300, 0.12), (220, 0.16)])
    tone(os.path.join(audio, "bomb.wav"), [(90, 0.35), (60, 0.3)], 0.8)
    tone(os.path.join(audio, "gameover.wav"),
         [(523, 0.18), (440, 0.18), (349, 0.18), (262, 0.34)])
    # gentle looping music: pentatonic arpeggio, ~8 seconds
    scale = [523, 587, 659, 784, 880, 784, 659, 587]
    tone(os.path.join(audio, "music.wav"),
         [(f, 0.5) for f in scale * 2], 0.22)
    print("icon + audio generated")


if __name__ == "__main__":
    main()
