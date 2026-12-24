#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
c++ -std=c++17 -O3 -fopenmp -I"$R/src/ggml/include" x2-embedding.cpp -L"$R/build/bin" -Wl,-rpath,"$R/build/bin" -lggml-base -o "$R/x2-embedding"
OMP_NUM_THREADS=6 "$R/x2-embedding" "$R/x2-experts.gguf" "$R/x2-full.gguf"
