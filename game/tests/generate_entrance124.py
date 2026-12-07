"""Original short entrance cue; standard-library synthesis, no external samples.

Reproducible asset authoring, never called by the game. Not a historical recording.
"""
import array
import math
from pathlib import Path
import random
import sys
import wave

RATE = 22050
DURATION = 3.4


def build():
    samples = [0.0] * round(RATE * DURATION)
    rng = random.Random(124)
    # Low ceremonial drum and short plucked fifths establish a countdown pulse.
    for start, frequency, length, gain in [
        (0.0, 146.832, .8, .13), (.40, 220.0, .65, .10),
        (.80, 293.665, .75, .12), (1.20, 220.0, .65, .09),
        (1.60, 293.665, 1.5, .11), (1.60, 440.0, 1.5, .06),
    ]:
        for j in range(round(length * RATE)):
            t = j / RATE
            envelope = min(1.0, t / .008) * math.exp(-4.5*t) * min(1.0, (length-t)/.08)
            tone = sum(math.sin(math.tau*frequency*h*t) / h**1.6 for h in range(1, 6))
            samples[round(start*RATE)+j] += gain * envelope * tone
    for start, gain in [(0, .20), (.8, .16), (1.6, .23)]:
        low = 0.0
        for j in range(round(.65*RATE)):
            t = j / RATE
            low += .12 * (rng.uniform(-1, 1)-low)
            envelope = min(1.0, t/.004) * min(1.0, (.65-t)/.04)
            drum = math.sin(math.tau*(72*t+1.2*(1-math.exp(-24*t))))*math.exp(-9*t)
            samples[round(start*RATE)+j] += gain*envelope*(drum+low*math.exp(-25*t))
    # Quiet room reflections; no normalization/clipping and a clean finite tail.
    dry = samples[:]
    for delay, gain in [(.047, .12), (.093, .07), (.151, .04)]:
        offset = round(delay*RATE)
        for i in range(offset, len(samples)):
            samples[i] += dry[i-offset]*gain
    peak = max(map(abs, samples))
    assert .05 < peak < .65, peak
    pcm = array.array('h', [round(v*32767) for v in samples])
    if sys.byteorder != 'little':
        pcm.byteswap()
    path = Path(__file__).resolve().parents[1] / 'assets/audio/entrance_v124/entrance.wav'
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        out.writeframes(pcm.tobytes())
    print(f'{path}: {path.stat().st_size} bytes, peak={peak:.4f}, duration={DURATION}s')


if __name__ == '__main__':
    build()
