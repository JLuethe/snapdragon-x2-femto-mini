"""Compare short raw completions on the X2. No server or network required."""
import csv
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys

profiles = [('cpu',560), ('cpu',800), ('fast',800)]
prompts = ["The capital of France is", "def fibonacci(n):\n    ", "The three primary colors of light are"]
writer = csv.writer(sys.stdout,lineterminator='\n')
writer.writerow(['prompt','mode','cap','prompt_tps','decode_tps','completion_sha256'])
for i,prompt in enumerate(prompts):
    for mode,cap in profiles[i:] + profiles[:i]:
        temps = [int(f.read_text()) for f in Path('/sys/class/thermal').glob('thermal_zone*/temp')]
        if temps and max(temps)>=78000:
            raise SystemExit('Cool down before continuing')
        env = dict(os.environ, CAP=str(cap),TOKENS='32')
        proc = subprocess.run(['./run',mode,'--no-display-prompt','-p',prompt],env=env,
                              capture_output=True,timeout=90)
        log = proc.stderr.decode(errors='replace')
        speeds = re.findall(r'eval time = .*?([0-9.]+) tokens per second',log)
        if proc.returncode or len(speeds)!=2 or not proc.stdout.strip():
            raise RuntimeError(log[-1500:])
        writer.writerow([i+1,mode,cap,*speeds,hashlib.sha256(proc.stdout.strip()).hexdigest()])
        sys.stdout.flush()
