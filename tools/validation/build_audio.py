"""Generate short original synthetic feedback cues, mono PCM at 22.05 kHz."""
from pathlib import Path
import math
import random
import struct
import wave

OUT = Path(__file__).resolve().parents[2] / "assets/audio"
RATE = 22050
for name, duration, freq, noise, decay in (
    ("fist", .17, 128, .18, 30),
    ("fall", .30, 66, .22, 16),
    ("step", .105, 105, .52, 48),
    ("claw", .20, 630, .37, 28),
    ("toggle", .22, 910, .12, 19),
    ("pulse", .14, 410, .28, 38),
):
    rng = random.Random(70)
    samples = []
    prior = 0.0
    for i in range(round(RATE * duration)):
        t = i / RATE
        white = rng.uniform(-1, 1)
        low = prior + .22 * (white - prior)
        chirp = math.tau * freq * (t - t*t*1.2)
        harmonic = .61 * math.sin(chirp) + .21 * math.sin(chirp*1.71)
        grit = white-low if freq > 300 else low
        signal = (harmonic * (1-noise) + grit * noise) * math.exp(-t*decay) * min(1, t*900)
        samples.append(round(24000*signal))
        prior = low
    with wave.open(str(OUT / (name + ".wav")), "wb") as track:
        track.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        track.writeframes(struct.pack(f"<{len(samples)}h", *samples))
