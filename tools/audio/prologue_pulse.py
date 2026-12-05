"""Generate the original seamless escape underscore used under patrols."""
from pathlib import Path
import math
import subprocess
import sys
import tempfile
import wave
import numpy as np

sample_rate = 32000
beat = 60.0 / 120.0
seconds = 16.0
count = int(sample_rate * seconds)
time = np.arange(count, dtype=np.float64) / sample_rate
rng = np.random.default_rng(763183)
out = np.zeros((count, 2), dtype=np.float64)
tau = math.tau


def add(start, sound, pan=0.0, volume=1.0):
    idx = (int(round(start * sample_rate)) + np.arange(len(sound))) % count
    out[idx, 0] += sound * volume * math.sqrt(.5 - .48 * pan)
    out[idx, 1] += sound * volume * math.sqrt(.5 + .48 * pan)


def fade(time_values, attack=.018, slope=4.0):
    return np.minimum(time_values / attack, 1) * np.exp(-time_values * slope)


def frequency_midi(note):
    return 440 * 2 ** ((note - 69) / 12)


for bar in range(8):
    tonic = [38, 38, 34, 36, 38, 38, 41, 36][bar]
    # Hollow staccato steps under the sirens, not a finished trailer mix.
    for i, step in enumerate([0, .75, 1.5, 2.5, 3.25]):
        t = np.arange(int(sample_rate * .43)) / sample_rate
        f = frequency_midi(tonic + ([0, 0, 7, 0, 12][i] if (bar % 2 == 0) else [0, 0, 12, 0, 7][i]))
        y = (np.sin(t*tau*f) + .21*np.sin(t*tau*f*2) + .065*np.sin(t*tau*f*4.01))
        add((bar*4 + step)*beat, y*fade(t,.024,8.0), -.13 if i % 2 == 0 else .19, .104)

    for i, step in enumerate([0, 1.5, 2.5]):
        t = np.arange(int(sample_rate * .30)) / sample_rate
        phase = tau*(51.0*t+9.4*(1.0-np.exp(-19.0*t))/19.0)
        drum = np.sin(phase) * np.minimum(t / .009, 1.0) * np.exp(-t*14)
        add((bar*4 + step)*beat, drum, volume=.140 if i == 0 else .087)

    for i, step in enumerate([.50, 1.0, 2.0, 2.75, 3.5]):
        t = np.arange(int(sample_rate * .133)) / sample_rate
        n = rng.uniform(-1, 1, len(t)+1)
        ring = .38*np.sin(t*tau*(631.0+25*i))+.15*np.sin(t*tau*(1612.5+17*i))
        tick = (np.diff(n)*.37 + ring) * fade(t,.003,32.0)
        add((bar*4 + step)*beat, tick, (-.55 if i%2 else .37), .045 if bar>=2 else .025)

    if bar % 2 == 0:
        t = np.arange(int(sample_rate * 3.6)) / sample_rate
        gain = np.sin(np.pi*t/3.6)**1.5
        for n, delta in enumerate([19, 26]):
            f = frequency_midi(tonic + delta)
            wave_shape = np.sin(t*tau*f+.18*np.sin(t*tau*.52))+.11*np.sin(t*tau*(f*1.999))
            add(bar*4*beat, wave_shape*gain, .28 if n else -.22, .022)

# Soft stereo reflections at fixed loop-safe delays.
for delay, gain in [(0.113, .09), (0.193, .06)]:
    out += np.roll(out[:, ::-1], int(delay*sample_rate), axis=0)*gain
out = np.tanh(out*2.7)*.78
target = Path(sys.argv[1]) if len(sys.argv)>1 else Path("assets/prologue/chase_tension.ogg")
with tempfile.TemporaryDirectory() as work:
    src = Path(work)/"pulse.wav"
    with wave.open(str(src), "wb") as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(sample_rate)
        file.writeframes(np.int16(np.clip(out, -1, 1)*32765).tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",str(src),"-c:a","libvorbis","-q:a","2",str(target)],check=True)
