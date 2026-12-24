"""Run a greedy completion and check scheduler placement and actual Hexagon work."""
import os
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parent
env = dict(os.environ, X2_TRACE='1', GGML_SCHED_DEBUG='2',
           GGML_HEXAGON_PROFILE='1', TOKENS='16')
p = subprocess.run([root / 'run', 'full', '--verbose', '-p',
                    'The three primary colors of light are'],
                   env=env, capture_output=True, timeout=180)
log = p.stderr.decode(errors='replace')
if p.returncode:
    raise SystemExit(log[-1800:])
nodes = re.findall(r'node # *\d+ \([^\n]*?\)\s*:\s*[^\n]*?\[\s*(\w+)', log)
splits = re.findall(r'## SPLIT #\d+: (\w+)', log)
if set(nodes) != {'HTP0'} or set(splits) != {'HTP0'}:
    raise SystemExit(f'Unexpected assignments: nodes {set(nodes)}, splits {set(splits)}')
calls = log.count('X2 strict: 1 HTP0 splits')
profiles = [line.split('HTP0 profile-op ')[1] for line in log.splitlines()
            if 'HTP0 profile-op ' in line]
experts = [line.split()[0] for line in profiles if line.startswith('MUL_MAT_ID|')]
for op in ['GET_ROWS|token_embd.weight ', 'MUL_MAT|output.weight ']:
    if sum(line.startswith(op) for line in profiles) != 16:
        raise SystemExit(f'Missing dispatches for {op}')
if calls != 16 or len(experts) != 16 * 96 or len(set(experts)) != 48:
    raise SystemExit(f'Unexpected count: {calls} strict calls, {len(experts)} expert ops')
print(p.stdout.decode().strip())
print(f'{calls} HTP0 passes, {len(nodes)} scheduled node entries, {len(experts)} routed multiplies')
