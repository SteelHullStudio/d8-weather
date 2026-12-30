#!/usr/bin/env python3
"""snow_steps.py <out folder> <prefix> <low> <high> <recording> [more]: makes step sounds of recordings of one step each (ffmpeg needed).
Mono, silence off, soft and dull (nothing below <low> Hz, little above <high> Hz), at most 0.45 s, faded in and out so that
nothing clicks, all equally loud; written as <prefix>_1.ogg and so on."""
import array, math, os, subprocess, sys

RATE, LOUD, PEAK = 32000, 0.060, 0.5


def ff(args, data=None):
    return subprocess.run(['ffmpeg', '-v', 'error', '-nostdin' if data is None else '-y'] + args, input=data, stdout=subprocess.PIPE, check=True).stdout


def step(path, low, high):
    raw = ff(['-i', path, '-vn', '-ac', '1', '-ar', str(RATE), '-af', f'highpass=f={low},lowpass=f={high}:p=1,lowpass=f={high * 1.8:.0f}', '-f', 'f32le', '-'])
    x = array.array('f', raw[:len(raw) // 4 * 4])
    n = RATE // 100
    level = [math.sqrt(sum(v * v for v in x[i:i + n]) / n) for i in range(0, len(x) - n, n)]
    if not level or max(level) < 1e-5:
        return None
    top = max(level)
    on = [i for i, v in enumerate(level) if v > top * 0.06]
    a, b = max(0, on[0] - 1) * n, min(len(x), (on[-1] + 2) * n, (max(0, on[0] - 1)) * n + int(RATE * 0.45))
    x = x[a:b]
    fin, fout = int(RATE * 0.006), min(len(x) // 2, int(RATE * 0.12))
    for i in range(min(fin, len(x))):
        x[i] *= 0.5 - 0.5 * math.cos(math.pi * i / fin)
    for i in range(fout):
        x[-1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fout)
    # as loud as the others where it sounds, not over its silence
    loud = sorted((sum(v * v for v in x[i:i + n]) / n for i in range(0, len(x) - n, n)), reverse=True)
    loud = math.sqrt(sum(loud[:12]) / len(loud[:12]))
    k = LOUD / loud
    # a single sharp crack is bent, not left standing out
    return array.array('f', (PEAK * math.tanh(v * k / PEAK) for v in x))


def main():
    out, prefix, low, high, files = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5:]
    os.makedirs(out, exist_ok=True)
    k = 0
    for f in files:
        x = step(f, low, high)
        if x is None or len(x) < RATE * 0.08:
            print('skipped', os.path.basename(f)); continue
        k += 1
        to = os.path.join(out, f'{prefix}_{k}.ogg')
        ff(['-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '2', '-map_metadata', '-1', to], x.tobytes())
        print(f'{prefix}_{k}: {len(x) / RATE:.2f} s, peak {max(abs(v) for v in x):.2f}, {os.path.getsize(to)} bytes, from {os.path.basename(f)}')


main()
