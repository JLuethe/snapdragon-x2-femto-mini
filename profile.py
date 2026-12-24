"""Summarize Hexagon profile output from a verbose run."""
import collections
import csv
import re
import statistics
import sys

samples = collections.defaultdict(list)
for line in sys.stdin:
    match = re.search(r'HTP0 profile-op (MUL_MAT(?:_ID)?)\|([^ ]+) .*?\|usec (\d+)', line)
    if match:
        op, name, us = match.groups()
        samples[op,name].append(int(us))
if not samples:
    raise SystemExit('No HTP0 matmul trace found')
out = csv.writer(sys.stdout,lineterminator='\n')
out.writerow(['op','tensor','calls','median_us','total_us'])
for (op,name), values in sorted(samples.items()):
    out.writerow([op,name,len(values),statistics.median(values),sum(values)])
