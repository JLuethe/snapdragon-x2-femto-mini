"""Interleave short, greedy X2 runs. Run from the repository root."""
import csv
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys

root = Path(os.getenv("R", Path.home() / "local-ai/femto-x2"))
profiles = {"experts": ("experts", "x2-experts"), "q2cpu": ("cpu", "x2-experts"), "original": ("cpu", "femto"), "x2": ("cpu", "x2-head"),
            "head": ("head", "x2-head"), "q3head": ("head", "femto")}
prompts = ["The capital of France is", "def fibonacci(n):\n    ", "The three primary colors of light are"]
out = csv.writer(sys.stdout, lineterminator="\n")
out.writerow(["prompt", "profile", "prompt_tps", "decode_tps", "completion_sha256"])
names = sys.argv[1:] or ["original", "x2"]
for i, prompt in enumerate(prompts):
    for name in names[i % len(names):] + names[:i % len(names)]:
        mode, model = profiles[name]
        env = dict(os.environ, TOKENS="32", MODEL=str(root / (model + ".gguf")))
        proc = subprocess.run(["./run", mode, "--no-display-prompt", "-p", prompt],
                              env=env, capture_output=True, timeout=90)
        log = proc.stderr.decode(errors="replace")
        speeds = re.findall(r"eval time = .*?([0-9.]+) tokens per second", log)
        if proc.returncode or len(speeds) != 2 or not proc.stdout.strip():
            raise RuntimeError(log[-1500:])
        out.writerow([i + 1, name, *speeds, hashlib.sha256(proc.stdout.strip()).hexdigest()])
        sys.stdout.flush()
