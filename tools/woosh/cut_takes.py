"""Cut picked Woosh takes into game-ready ones: the loudest moment moved to a fixed time (so a whoosh
peaks on the blade's fastest frame and a hit on the hit), high-passed, faded, and all takes of an event
at the same loudness ("level": RMS of the loudest 50 ms, dB), transients soft-clipped to -1 dBFS.

  cd ~/woosh && uv run python <repo>/tools/woosh/gen_oneshots.py <repo>/tools/woosh/prompts_combat.json takes 10
  cd ~/woosh && uv run python <repo>/tools/woosh/cut_takes.py <repo>/tools/woosh/picks_combat.json takes out_dir

picks.json: {event: {"takes": [...], "peak_at": s, "len": s, "fade": s, "hp": Hz, "level": dB}} -> <event>_1.wav ...;
"mix": [[[take, at s, gain dB], ...], ...] instead of "takes" layers several takes into each output.
Takes are seeded, so the same prompts file gives the same takes again.
"""
import json
import os
import sys

import torch
import torchaudio

SR = 48000


def load(folder, name):
    x, sr = torchaudio.load(os.path.join(folder, name + ".wav"))
    assert sr == SR
    return x.mean(0)


def peak_time(x):
    """Middle of the loudest 10 ms (samples)."""
    e = x.abs().unfold(0, 480, 120).mean(1)
    return int(e.argmax()) * 120 + 240


def loudness(x):
    """RMS of the loudest 50 ms (dB)."""
    if len(x) < 2400:
        x = torch.nn.functional.pad(x, (0, 2400 - len(x)))
    return float(10 * torch.log10(x.unfold(0, 2400, 240).pow(2).mean(1).max() + 1e-12))


def place(x, at, n):
    """x shifted to start at the sample `at` (negative: cut) in a buffer of n."""
    out = torch.zeros(n)
    if at < 0:
        x, at = x[-at:].clone(), 0
        k = min(96, len(x))
        x[:k] *= torch.linspace(0, 1, k)
    m = min(len(x), n - at)
    out[at:at + m] = x[:m]
    return out


def soft_clip(x, knee=0.6, top=0.89):
    """Rounds off what is over the knee, so a spiky take can be as loud as the rest."""
    a = x.abs()
    return torch.where(a > knee, x.sign() * (knee + (top - knee) * torch.tanh((a - knee) / (top - knee))), x)


def main():
    picks, src, out = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3]
    os.makedirs(out, exist_ok=True)
    for event, p in picks.items():
        n = int(p["len"] * SR)
        made = []
        for parts in p.get("mix", p.get("takes")):
            if isinstance(parts, str):
                x = load(src, parts)
                y = place(x, int(p["peak_at"] * SR) - peak_time(x), n)
            else:
                y = torch.zeros(n)
                for name, at, gain in parts:
                    x = load(src, name)
                    x = x * 10 ** ((gain - 20 - loudness(x)) / 20)
                    y += place(x, int(at * SR), n)
            y = torchaudio.functional.highpass_biquad(y, SR, p["hp"])
            f = int(p["fade"] * SR)
            y[-f:] *= torch.cos(torch.linspace(0, torch.pi / 2, f))
            made.append(y)
        for i, y in enumerate(made):
            for _ in range(3):  # clipping takes a little off: aim again
                y = soft_clip(y * 10 ** ((p["level"] - loudness(y)) / 20))
            torchaudio.save(os.path.join(out, "%s_%d.wav" % (event, i + 1)), y[None], SR, bits_per_sample=16)
        print("CUT %-17s %d takes" % (event, len(made)))


if __name__ == "__main__":
    main()
