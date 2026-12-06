"""Woosh SFX studio: a local web page to generate sound effects from a text prompt and keep the good takes.

Run:  uv run --project <woosh clone> python tools/woosh/sfx_studio.py --woosh <woosh clone> [--port 7861]
Then open http://127.0.0.1:7861. Setup of the Woosh clone: see gen_oneshots.py.

Saved takes go to assets/_private/sfx/woosh/ (git-ignored: Woosh's weights are CC-BY-NC), and each save
appends its prompt and seed to provenance.jsonl there, so any take can be regenerated exactly.
"""
import argparse
import datetime
import json
import os
import re
import sys
import tempfile
from functools import partial

import gradio as gr
import torchaudio

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_oneshots import SR, generate, load_model  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SAVE_DIR = os.path.join(REPO, "assets", "_private", "sfx", "woosh")
MAX_TAKES = 8
EXAMPLES = [
    "two steel swords clashing, a single sharp metallic clang with ringing",
    "a sword blocked by a steel shield, a single heavy metallic impact",
    "a sword deflected off another blade, one bright metallic ring",
    "a heavy body falling on a wooden floor",
    "a large wooden door creaking open slowly",
    "a torch flame crackling",
]
CSS = """
body, .gradio-container { font-size: 18px !important; }
.gradio-container { max-width: 1200px !important; }
textarea, input { font-size: 19px !important; }
label span, .label-wrap span { font-size: 17px !important; }
#status { font-size: 18px; }
"""

ap = argparse.ArgumentParser()
ap.add_argument("--woosh", default=os.environ.get("WOOSH_DIR", os.getcwd()))
ap.add_argument("--port", type=int, default=7861)
args = ap.parse_args()

print("Loading Woosh-DFlow...", flush=True)
ldm = load_model(args.woosh)
TMP = tempfile.mkdtemp(prefix="woosh_studio_")
print("Model ready.", flush=True)


def slug(text, n=4):
    words = re.findall(r"[a-z0-9]+", text.lower())
    stop = {"a", "an", "the", "of", "on", "in", "by", "with", "and", "one", "single"}
    return "_".join([w for w in words if w not in stop][:n]) or "sfx"


def run(text, takes, seed, tail, trim):
    text = (text or "").strip()
    if not text:
        raise gr.Error("Type a prompt first.")
    takes, seed = int(takes), int(seed)
    state, cols, audios, names = [], [], [], []
    for i in range(MAX_TAKES):
        if i < takes:
            s = seed + i
            clip, events = generate(ldm, text, s, tail, trim)
            path = os.path.join(TMP, f"seed{s}_{len(os.listdir(TMP))}.wav")
            torchaudio.save(path, clip, sample_rate=SR)
            label = f"seed {s} · {clip.shape[-1] / SR:.2f} s"
            if trim and events > 1:
                label += f" · raw take had {events} hits, kept the first"
            state.append({"path": path, "prompt": text, "seed": s, "tail": tail, "trim": trim})
            cols.append(gr.update(visible=True))
            audios.append(gr.update(value=path, label=label))
            names.append(gr.update(value=f"{slug(text)}_{s}"))
        else:
            state.append(None)
            cols.append(gr.update(visible=False))
            audios.append(gr.update(value=None))
            names.append(gr.update())
    status = f"Generated {takes} takes (seeds {seed}–{seed + takes - 1}). Next press uses new seeds."
    return [state, seed + takes, status, *cols, *audios, *names]


def save(i, name, state):
    take = state[i] if state and i < len(state) else None
    if not take:
        raise gr.Error("Nothing to save in this slot.")
    name = re.sub(r"[^a-zA-Z0-9_-]+", "_", (name or "").strip()).strip("_") or f"sfx_{take['seed']}"
    os.makedirs(SAVE_DIR, exist_ok=True)
    dst, n = os.path.join(SAVE_DIR, name + ".wav"), 2
    while os.path.exists(dst):
        dst, n = os.path.join(SAVE_DIR, f"{name}_{n}.wav"), n + 1
    wav, sr = torchaudio.load(take["path"])
    torchaudio.save(dst, wav, sample_rate=sr)
    with open(os.path.join(SAVE_DIR, "provenance.jsonl"), "a") as f:
        f.write(json.dumps({"file": os.path.basename(dst), "model": "Woosh-DFlow v1.0.0", "prompt": take["prompt"],
                            "seed": take["seed"], "tail": take["tail"], "trim": take["trim"],
                            "date": datetime.date.today().isoformat()}) + "\n")
    rel = os.path.relpath(dst, REPO)
    gr.Info(f"Saved {rel}")
    return f"Saved **{rel}**"


with gr.Blocks(title="Woosh SFX studio") as demo:
    gr.Markdown("# Woosh SFX studio\nDescribe one sound. Each take uses a different seed; "
                "save the ones you like (they go to `assets/_private/sfx/woosh/`).")
    with gr.Row():
        text = gr.Textbox(label="Prompt", lines=2, scale=4,
                          placeholder="e.g. two steel swords clashing, a single sharp metallic clang")
        go = gr.Button("Generate", variant="primary", scale=1, size="lg")
    with gr.Row():
        takes = gr.Slider(1, MAX_TAKES, value=6, step=1, label="Takes")
        seed = gr.Number(value=1001, precision=0, label="First seed")
        tail = gr.Slider(0.05, 1.5, value=0.4, step=0.05, label="Tail kept after the hit (s)")
        trim = gr.Checkbox(value=True, label="Trim to the first hit")
    gr.Examples(EXAMPLES, inputs=[text], label="Example prompts")
    status = gr.Markdown(elem_id="status")
    state = gr.State([])
    cols, audios, names = [], [], []
    with gr.Row(equal_height=False):
        for i in range(MAX_TAKES):
            with gr.Column(visible=False, min_width=360) as col:
                audio = gr.Audio(type="filepath", interactive=False, label=f"take {i + 1}")
                with gr.Row():
                    name = gr.Textbox(show_label=False, placeholder="file name", scale=3)
                    btn = gr.Button("Save", scale=1)
                btn.click(partial(save, i), inputs=[name, state], outputs=[status])
            cols.append(col)
            audios.append(audio)
            names.append(name)
    outs = [state, seed, status, *cols, *audios, *names]
    go.click(run, inputs=[text, takes, seed, tail, trim], outputs=outs, concurrency_limit=1)
    text.submit(run, inputs=[text, takes, seed, tail, trim], outputs=outs, concurrency_limit=1)

demo.launch(server_name="127.0.0.1", server_port=args.port, css=CSS, show_error=True)
