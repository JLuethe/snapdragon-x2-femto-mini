"""Check the X2 repack with femto's gguf-py and NumPy."""
import os
import sys
from pathlib import Path
root = Path(os.getenv("R", Path.home() / "local-ai/femto-x2"))
sys.path.insert(0, str(root / "src/gguf-py"))
import gguf
import numpy as np

def verify():
    src, dst = [gguf.GGUFReader(root / f) for f in ("femto.gguf", "x2-head.gguf")]
    if len(src.tensors) != 704 or len(dst.tensors) != 704:
        raise ValueError("unexpected tensor count")
    for key, field in src.fields.items():
        if key in ("GGUF.kv_count",):
            continue
        if field.contents() != dst.fields[key].contents():
            raise ValueError(key)
    changed = []
    for a, b in zip(src.tensors, dst.tensors, strict=True):
        if a.name != b.name or not np.array_equal(a.shape, b.shape):
            raise ValueError(a.name)
        if a.tensor_type != b.tensor_type or not np.array_equal(a.data.view('u1'), b.data.view('u1')):
            changed.append((a.name, a.tensor_type.name, b.tensor_type.name))
    if changed != [('output.weight', 'Q3_K', 'Q8_0')]:
        raise ValueError(changed)
    # Compare against the dequantized source, not the unavailable training weights.
    heads = [next(t for t in reader.tensors if t.name == "output.weight") for reader in (src, dst)]
    error = power = 0.0
    for i in range(0, heads[0].data.shape[0], 1024):
        x, y = [gguf.quants.dequantize(t.data[i:i+1024], t.tensor_type) for t in heads]
        if not np.isfinite(y).all():
            raise ValueError("nonfinite output weights")
        error += np.square(x - y).sum(dtype=np.float64)
        power += np.square(x).sum(dtype=np.float64)
    print(f"Relative output weight L2 error: {np.sqrt(error / power):.6%}")
    print("Verified source metadata and 703 unchanged tensors. Only output.weight changed.")
if __name__ == "__main__":
    verify()
