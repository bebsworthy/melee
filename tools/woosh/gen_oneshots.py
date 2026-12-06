"""Generate one-shot SFX takes with Sony's Woosh-DFlow (text to sound), trimmed to the first hit.

Woosh lives outside this repo (code MIT, weights CC-BY-NC, so outputs go in assets/_private/):
  git clone https://github.com/SonyResearch/Woosh.git ~/woosh && cd ~/woosh
  uv sync --extra cpu --python 3.12          # the CPU wheels use the Apple GPU (MPS) on a Mac
  gh release download v1.0.0 -R SonyResearch/Woosh -p Woosh-AE.zip -p TextConditionerA.zip -p Woosh-DFlow.zip
  unzip -o '*.zip'                           # -> checkpoints/{Woosh-AE,TextConditionerA,Woosh-DFlow}, ~3.5 GB

Run (cwd = the Woosh clone, so its relative checkpoint paths resolve):
  cd ~/woosh && uv run python <repo>/tools/woosh/gen_oneshots.py <repo>/tools/woosh/prompts_clangs.json out_dir [takes]
Or the web page: uv run --project ~/woosh python <repo>/tools/woosh/sfx_studio.py --woosh ~/woosh
Takes are seeded (seed = 1000 + take), so the same prompt and take number reproduce the same sound.
prompts.json: {"name": {"text": "...", "tail": 0.3}, ...}; tail = seconds kept after the hit dies down.
About 0.4 s per take on an M-series GPU after a 15 s model load.
"""
import json
import os
import sys
import time

import torch
import torch.nn.functional as F
import torchaudio

from woosh.components.base import LoadConfig
from woosh.inference.flowmap_sampler import sample_euler
from woosh.model.flowmap_from_pretrained import FlowMapFromPretrained

SR = 48000
_device = "cuda" if torch.cuda.is_available() else "mps" if torch.backends.mps.is_available() else "cpu"


def load_model(woosh_dir=None):
    """Load Woosh-DFlow (with its autoencoder and text conditioner) from a Woosh clone."""
    woosh_dir = woosh_dir or os.environ.get("WOOSH_DIR", os.getcwd())
    cwd = os.getcwd()
    os.chdir(woosh_dir)  # the model config refers to its sibling checkpoints by relative path
    try:
        return FlowMapFromPretrained(LoadConfig(path="checkpoints/Woosh-DFlow")).eval().to(_device)
    finally:
        os.chdir(cwd)


def envelope(audio, win=0.01):
    """Smoothed amplitude envelope in dB re. peak, one value per 1 ms."""
    x = audio.abs().amax(dim=0)[None, None]
    hop = SR // 1000
    env = F.max_pool1d(x, hop, hop)[0, 0]
    k = max(1, int(win * 1000))
    env = F.avg_pool1d(env[None, None], k, 1, padding=k // 2, count_include_pad=False)[0, 0]
    return 20 * torch.log10(env / env.max() + 1e-9)


def first_event(audio, tail):
    """Onset of the loudest region's first event -> first sustained drop below -30 dB, plus a fade tail.

    Returns (clip, events): events = number of separate bursts above -12 dB in the raw take,
    so takes that repeat the sound (double clangs) can be flagged.
    """
    db = envelope(audio)
    loud = db > -24
    on = int(torch.nonzero(loud)[0])
    # end: first point after onset where the envelope stays under -30 dB for 120 ms
    quiet = (db < -30).float()
    run = F.avg_pool1d(quiet[None, None], 120, 1)[0, 0]  # run[i] = mean over [i, i+120)
    after = torch.nonzero(run[on:] > 0.999)
    end = on + int(after[0]) if len(after) else len(db)
    a = max(0, on - 8) * SR // 1000
    b = min(audio.shape[-1], (end * SR) // 1000 + int(tail * SR))
    clip = audio[:, a:b].clone()
    n = min(int(min(tail, 0.12) * SR), clip.shape[-1])
    clip[:, -n:] *= torch.linspace(1, 0, n) ** 2
    peaks = (db > -12).int()
    # merge bursts closer than 80 ms
    idx = torch.nonzero((peaks[1:] - peaks[:-1]) == 1).flatten()
    events = 1 + int(((idx[1:] - idx[:-1]) > 80).sum()) if len(idx) else 1
    return clip, events


def generate(ldm, text, seed, tail=0.3, trim=True, cfg=4.5):
    """One take -> (audio [ch, samples] at 48 kHz, peak -1 dBFS; hits in the raw 5 s take).

    The same text and seed give the same sound (the seed also drives the sampler's re-noising).
    """
    torch.manual_seed(seed)
    noise = torch.randn(1, 128, 501, generator=torch.Generator().manual_seed(seed)).to(_device)
    with torch.inference_mode():
        cond = ldm.get_cond({"audio": None, "description": [text]}, no_dropout=True, device=_device)
        x = sample_euler(model=ldm, noise=noise, cond=cond, num_steps=4, renoise=[0, 0.5, 0.5, 0.3], cfg=cfg)
        audio = ldm.autoencoder.inverse(x)[0].float().cpu()
    audio = audio / max(1e-6, float(audio.abs().max())) * 0.89
    clip, events = first_event(audio, tail)
    return (clip if trim else audio), events


def main():
    prompts = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    takes = int(sys.argv[3]) if len(sys.argv) > 3 else 6
    os.makedirs(out, exist_ok=True)
    ldm = load_model()
    report = {}
    t0 = time.perf_counter()
    for name, p in prompts.items():
        for take in range(1, takes + 1):
            clip, events = generate(ldm, p["text"], 1000 + take, p.get("tail", 0.3))
            torchaudio.save(os.path.join(out, f"{name}_{take}.wav"), clip, sample_rate=SR)
            report[f"{name}_{take}"] = {"len": round(clip.shape[-1] / SR, 2), "events_in_raw": events}
            print(f"GEN {name}_{take}  {clip.shape[-1] / SR:4.2f}s  events_in_raw={events}", flush=True)
    json.dump(report, open(os.path.join(out, "report.json"), "w"), indent=1)
    print(f"DONE {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
